extends Node3D

const Traveler = preload("../traveler/sola.gd")
const Invite = preload("invite.gd")
const PORT = 27474
const PROTOCOL = 2
const WORLD_PART_BYTES = 12000
const MAX_WORLD_BYTES = 64 * 1024 * 1024
const SHARED_FIELDS = ["changes", "sites", "bells", "pins"]

var game
var invite
var rtt = -1
var ping_sent = 0
var next_ping = 0
var incoming_world = PackedByteArray()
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
var pose_at = -10000
var snap_pose = true

func _ready():
	multiplayer.peer_disconnected.connect(peer_left)
	multiplayer.peer_connected.connect(peer_arrived)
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

func host_invite():
	if not game.can_host_lan() or guest != 0 or invite:return
	var endpoint = Invite.service_url()
	if not check_invite_setup(endpoint):return
	close()
	hosting = true
	start_invite(endpoint, "")
	game.ui.say("Creating invite…", 8.)

func check_invite_setup(endpoint: String) -> bool:
	if endpoint.is_empty():
		game.ui.say("Invite codes are unavailable in this build", 8.)
		return false
	if not Invite.available():
		game.ui.say("Install WebRTC Native to use invite codes", 8.)
		return false
	return true

func start_invite(endpoint: String, code: String):
	invite = Invite.new()
	add_child(invite)
	invite.peer_ready.connect(install_invite_peer)
	invite.failed.connect(invite_failed)
	invite.start(endpoint, code)

func install_invite_peer(peer):
	multiplayer.multiplayer_peer = peer
	if hosting:game.ui.say("Share the invite code with your friend", 8.)

func invite_failed(message: String):
	close()
	game.ui.say(message, 8.)

func join(address: String):
	if joining or visiting or not game.title_after_load:return
	address = address.strip_edges()
	var code = address.replace("-", "").to_upper()
	if Invite.is_code(code):
		var endpoint = Invite.service_url()
		if not check_invite_setup(endpoint):return
		joining = true
		deadline = Time.get_ticks_msec() + 45000
		start_invite(endpoint, code)
		game.ui.say("Joining by invite code…", 8.)
		return
	if not address.is_valid_ip_address():
		game.ui.say("Enter an invite code or the host's IP address")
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

func partner() -> int:
	return 1 if visiting else guest

# Only the admitted player can deliver session messages. Keep chat reliable
# and avoid retransmitting stale speech or mixing it into the travel channel.
@rpc("any_peer", "call_remote", "reliable")
func session_chat(packet: PackedByteArray):
	var sender = multiplayer.get_remote_sender_id()
	if sender != 0 and sender == partner() and game.ui.state != "loading":
		game.voice.receive_chat(sender, packet, game.code)

@rpc("any_peer", "call_remote", "unreliable")
func session_voice(packet: PackedByteArray):
	var sender = multiplayer.get_remote_sender_id()
	if sender != 0 and sender == partner() and game.ui.state == "play":
		game.voice.receive_audio(sender, packet, game.code)

func partner_distance() -> float:
	if remote_pose.is_empty() or Time.get_ticks_msec() - pose_at > 1200:return INF
	var local = Vector3(game.mx(), game.pilot.position.y, game.mz())
	return local.distance_to(Vector3(remote_pose[0], remote_pose[1], remote_pose[2]))

func ping_ms() -> int:
	if not visiting and guest == 0:return -1
	if invite:return rtt
	var peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not peer:return -1
	var remote_id = 1 if visiting else guest
	if not multiplayer.get_peers().has(remote_id):return -1
	var remote = peer.get_peer(remote_id)
	if not remote or remote.get_state() != ENetPacketPeer.STATE_CONNECTED:return -1
	return roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func close():
	if invite:
		invite.stop()
		invite.queue_free()
		invite = null
	rtt = -1
	ping_sent = 0
	next_ping = 0
	incoming_world.clear()
	hosting = false
	joining = false
	visiting = false
	guest = 0
	last_world = {}
	clear_avatar()
	var peer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer or peer is WebRTCMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = null

func clear_avatar():
	game.voice.end_session()
	if is_instance_valid(avatar):
		avatar.hide()
		avatar.queue_free()
	avatar = null
	remote_pose.clear()
	snap_pose = true

func peer_arrived(id):
	if invite and hosting and id == Invite.GUEST_ID:invite.connected()

func peer_left(id):
	if invite and hosting and id == Invite.GUEST_ID:
		close()
		game.ui.say("Friend disconnected. Start a new invite to host again.", 8.)
		return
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
	if joining:
		if invite:invite.connected()
		admit.rpc_id(1, PROTOCOL)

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
	if invite:send_rtc_world({"seed": game.code, "snapshot": snapshot})
	else:open_world.rpc_id(guest, game.code, snapshot)
	if not hosting:return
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

func send_rtc_world(payload: Dictionary):
	var bytes = var_to_bytes(payload)
	if bytes.size() > MAX_WORLD_BYTES:
		invite_failed("This world is too large for an invite session")
		return
	for offset in range(0, bytes.size(), WORLD_PART_BYTES):
		var end = mini(offset + WORLD_PART_BYTES, bytes.size())
		rtc_world_part.rpc_id(guest, bytes.slice(offset, end), end == bytes.size())

@rpc("authority", "call_remote", "reliable")
func rtc_world_part(part: PackedByteArray, last: bool):
	if not invite or not (joining or visiting):return
	if part.size() > WORLD_PART_BYTES or incoming_world.size() + part.size() > MAX_WORLD_BYTES:
		invite_failed("The host sent an oversized world update")
		return
	incoming_world.append_array(part)
	if not last:return
	var payload = bytes_to_var(incoming_world)
	incoming_world.clear()
	if not payload is Dictionary:
		invite_failed("The host sent an invalid world update")
		return
	if joining:open_world(payload.seed, payload.snapshot)
	else:update_world(payload.state, payload.elapsed)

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
	pose_at = Time.get_ticks_msec()
	remote_pose = [x, y, z, wrapf(yaw, -PI, PI), clampf(spread, 0., 1.),
		clampf(air, 0., 1.), clampf(bank, -2., 2.), clampf(swim, 0., 1.), clampf(speed, 0., 100.),
		clampf(power, 0., 1.), clampf(lean, 0., 1.)]

@rpc("any_peer", "call_remote", "unreliable")
func ping_probe(stamp: int):
	var sender = multiplayer.get_remote_sender_id()
	if invite and ((visiting and sender == 1) or (hosting and guest != 0 and sender == guest)):
		ping_reply.rpc_id(sender, stamp)

@rpc("any_peer", "call_remote", "unreliable")
func ping_reply(stamp: int):
	var sender = multiplayer.get_remote_sender_id()
	if not invite or stamp != ping_sent:return
	if (visiting and sender == 1) or (hosting and guest != 0 and sender == guest):
		rtt = Time.get_ticks_msec() - ping_sent
		ping_sent = 0

func tick(dt: float):
	if joining and Time.get_ticks_msec() >= deadline:connection_failed()
	if not (visiting or hosting and guest != 0):return
	if invite and Time.get_ticks_msec() >= next_ping:
		ping_sent = Time.get_ticks_msec()
		next_ping = ping_sent + 1000
		ping_probe.rpc_id(1 if visiting else guest, ping_sent)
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
				if invite:send_rtc_world({"state": state, "elapsed": game.record.elapsed})
				else:update_world.rpc_id(guest, state, game.record.elapsed)
				if not hosting:return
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
