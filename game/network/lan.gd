extends Node3D

const Traveler = preload("../traveler/sola.gd")
const PORT = 27474
const PROTOCOL = 1
const SHARED_FIELDS = ["changes", "sites", "bells", "pins"]

var game
var hosting = false
var host_addresses = ""
var joining = false
var visiting = false
var guest = 0
var deadline = 0
var send_in = 0.0
var check_in = 0.0
var last_world = {}
var avatar: Node3D
var remote_pose = []
var snap_pose = true

func _ready():
	multiplayer.peer_disconnected.connect(peer_left)
	multiplayer.server_disconnected.connect(server_left)
	multiplayer.connection_failed.connect(connection_failed)
	multiplayer.connected_to_server.connect(request_world)

func addresses() -> String:
	var ipv4 = []
	for ip in IP.get_local_addresses():
		if not ":" in ip and not ip.begins_with("127."):ipv4.append(ip)
	return ", ".join(ipv4) if not ipv4.is_empty() else "No LAN IPv4 address found"

func host():
	if hosting or not game.can_host_lan():return
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, 1, 2)
	if error != OK:
		game.ui.say("Could not listen on UDP port %d" % PORT)
		return
	hosting = true
	host_addresses = addresses()
	last_world = {}
	multiplayer.multiplayer_peer = peer
	game.ui.say("Waiting for one friend")

func join(address: String):
	if joining or visiting or not game.title_after_load:return
	address = address.strip_edges()
	if not address.is_valid_ip_address():
		game.ui.say("Enter the host's IPv4 or IPv6 address")
		return
	var peer = ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT, 2) != OK:
		game.ui.say("Could not start the connection")
		return
	joining = true
	deadline = Time.get_ticks_msec() + 15000
	multiplayer.multiplayer_peer = peer
	game.ui.say("Connecting to %s…" % address, 15.)

func active() -> bool:
	return hosting or visiting

func ping_ms() -> int:
	if not visiting and guest == 0:return -1
	var peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not peer:return -1
	var remote_id = 1 if visiting else guest
	if not multiplayer.get_peers().has(remote_id):return -1
	var remote = peer.get_peer(remote_id)
	if not remote or remote.get_state() != ENetPacketPeer.STATE_CONNECTED:return -1
	return roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func close():
	hosting = false
	joining = false
	visiting = false
	guest = 0
	last_world = {}
	clear_avatar()
	var peer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = null

func clear_avatar():
	if is_instance_valid(avatar):
		avatar.hide()
		avatar.queue_free()
	avatar = null
	remote_pose.clear()
	snap_pose = true

func peer_left(id):
	if hosting and id == guest:
		guest = 0
		clear_avatar()
		game.ui.say("Friend left the world")

func server_left():
	if visiting:
		game.leave()
		game.ui.say("Disconnected from the host", 8.)
	elif joining:
		connection_failed()

func connection_failed():
	if not joining:return
	close()
	game.ui.say("Could not reach the host. Check the address, UDP port, or whether the world is full.", 8.)

func request_world():
	if joining:admit.rpc_id(1, PROTOCOL)

func shared_world() -> Dictionary:
	var state = {}
	for key in SHARED_FIELDS:
		state[key] = game.record[key]
	return state

@rpc("any_peer", "call_remote", "reliable")
func admit(protocol: int):
	if not hosting:return
	var sender = multiplayer.get_remote_sender_id()
	if sender == guest:return
	if protocol != PROTOCOL:
		refuse.rpc_id(sender)
		return
	guest = sender
	last_world = shared_world().duplicate(true)
	var snapshot = last_world.duplicate(true)
	snapshot.merge({"version": 2, "generator": game.record.get("generator", "atlas"),
		"time": game.sky.phase, "elapsed": game.record.elapsed,
		"areas": ["Sunlake Grove"], "location": [2., 9., -.113, 0.]})
	open_world.rpc_id(guest, game.code, snapshot)
	game.ui.say("Friend joined the world")

@rpc("authority", "call_remote", "reliable")
func refuse():
	if not joining:return
	close()
	game.ui.say("The host is using a different multiplayer protocol", 8.)

@rpc("authority", "call_remote", "reliable")
func open_world(seed: int, snapshot: Dictionary):
	if not joining:return
	if not game.enter_visit(seed, snapshot):
		close()
		game.ui.say("The host's world version is unsupported", 8.)
		return
	joining = false
	visiting = true

@rpc("authority", "call_remote", "reliable")
func update_world(state: Dictionary, elapsed: float):
	if visiting:game.apply_lan_world(state, elapsed)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func travel(x: float, y: float, z: float, yaw: float, spread: float, air: float,
		bank: float, swim: float, speed: float, power: float, lean: float):
	var sender = multiplayer.get_remote_sender_id()
	if not ((hosting and guest != 0 and sender == guest) or (visiting and sender == 1)):return
	for value in [x, y, z, yaw, spread, air, bank, swim, speed, power, lean]:
		if not is_finite(value):return
	remote_pose = [x, y, z, wrapf(yaw, -PI, PI), clampf(spread, 0., 1.),
		clampf(air, 0., 1.), clampf(bank, -2., 2.), clampf(swim, 0., 1.), clampf(speed, 0., 100.),
		clampf(power, 0., 1.), clampf(lean, 0., 1.)]

func tick(dt: float):
	if joining and Time.get_ticks_msec() >= deadline:connection_failed()
	if not (visiting or hosting and guest != 0):return
	if game.ui.state == "loading":return
	if hosting:
		check_in -= dt
		if check_in <= 0.:
			check_in = 1.
			var state = shared_world()
			# The clock also drives regrowth and watered plants on the guest.
			if state == last_world:
				update_world.rpc_id(guest, {}, game.record.elapsed)
			else:
				update_world.rpc_id(guest, state, game.record.elapsed)
				last_world = state.duplicate(true)
	send_in -= dt
	if send_in <= 0.:
		send_in = .05
		var model = game.pilot.model
		var speed = game.pilot.velocity.length() if game.ui.state == "play" else 0.
		travel.rpc_id(guest if hosting else 1, game.mx(), game.pilot.position.y, game.mz(),
			model.rotation.y, model.spread, model.air, model.bank, model.swim, speed, model.power, model.lean)
	if not remote_pose.is_empty():draw_traveler(dt)

func draw_traveler(dt: float):
	var origin = game.world.anchor
	var x = remote_pose[0] - float(origin.x) * game.world.WIDTH
	var z = remote_pose[2] - float(origin.y) * game.world.WIDTH
	if maxf(absf(x), absf(z)) > 1200. or absf(remote_pose[1]) > 10000.:
		if is_instance_valid(avatar):avatar.hide()
		snap_pose = true
		return
	var target = Vector3(x, remote_pose[1], z)
	if not is_instance_valid(avatar):
		avatar = Traveler.new()
		add_child(avatar)
	avatar.show()
	var blend = 1. - exp(-dt * 17.)
	if snap_pose or avatar.position.distance_squared_to(target) > 900.:
		avatar.position = target
		snap_pose = false
	else:
		avatar.position = avatar.position.lerp(target, blend)
	avatar.rotation.y = lerp_angle(avatar.rotation.y, remote_pose[3], blend)
	avatar.spread = lerpf(avatar.spread, remote_pose[4], blend)
	avatar.air = lerpf(avatar.air, remote_pose[5], blend)
	avatar.bank = lerpf(avatar.bank, remote_pose[6], blend)
	avatar.swim = lerpf(avatar.swim, remote_pose[7], blend)
	avatar.power = lerpf(avatar.power, remote_pose[9], blend)
	avatar.lean = lerpf(avatar.lean, remote_pose[10], blend)
	avatar.animate(dt, remote_pose[8])
