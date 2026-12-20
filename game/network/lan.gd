extends Node3D

const Traveler = preload("../traveler/sola.gd")
const Invite = preload("invite.gd")
const Worlds = preload("world_merge.gd")
const MergeSession = preload("merge_session.gd")
const Handoff = preload("handoff.gd")
const PORT = 27474
const PROTOCOL = 9 # Increment whenever the multiplayer RPC table or wire data changes.
const MAX_GUESTS = 3
const WORLD_PART_BYTES = 12000
const MAX_WORLD_BYTES = 64 * 1024 * 1024
const SHARED_FIELDS = ["changes", "sites", "bells", "pins"]

var game
var invite
var merge_session
var handoff
var rtt = {}
var ping_sent = {}
var next_ping = 0
var incoming_world = PackedByteArray()
var hosting = false
var host_addresses = ""
var joining = false
var visiting = false
var leaving = false
var session_closing = false
var departure_confirmed = false
var guests = {}
var dev_grants = {}
var dev_granted = false
var roster = {}
var profiles = {}
var pending_join_notices = {}
var roster_pings = {}
var deadline = 0
var send_in = 0.0
var check_in = 0.0
var last_world = {}
var last_bolt = {}
var avatars = {}
var remote_poses = {}
var pose_at = {}

func _ready():
	# The world host forwards movement, roster and speech explicitly.
	multiplayer.server_relay = false
	merge_session = MergeSession.new()
	merge_session.name = "WorldMerge"
	add_child(merge_session)
	merge_session.setup(self)
	handoff = Handoff.new()
	handoff.name = "WorldHandoff"
	add_child(handoff)
	handoff.setup(self)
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
	var error = peer.create_server(PORT, MAX_GUESTS, 2)
	if error != OK:
		game.ui.say("Could not listen on UDP port %d" % PORT)
		return
	hosting = true
	host_addresses = addresses()
	last_world = {}
	multiplayer.multiplayer_peer = peer
	game.ui.say("Waiting for friends")

func host_invite():
	if not game.can_host_lan() or not guests.is_empty() or invite:return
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
	invite.link_removed.connect(remove_guest)
	invite.start(endpoint, code, PROTOCOL)

func install_invite_peer(peer):
	multiplayer.multiplayer_peer = peer
	if hosting:game.ui.say("Share the invite code with your friends", 8.)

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

func player_ids() -> Array:
	var ids = guests.keys() if hosting else roster.keys()
	ids.sort()
	ids.push_front(1)
	return ids

func local_profile() -> Dictionary:
	return {"name":game.voice.username,"tag":game.voice.user_tag,"suffix":0}

func player_name(id: int) -> String:
	if id == multiplayer.get_unique_id():return game.voice.username
	return profiles.get(id,{}).get("name","Traveler")

func player_identity(id: int) -> String:
	var profile = profiles.get(id, local_profile() if id == multiplayer.get_unique_id() else {})
	if profile.is_empty():return ""
	var identity: String = profile.name+"#"+profile.tag
	if profile.suffix:
		# A short tag plus a suffix must not look like a longer, unassigned tag.
		identity += ("" if profile.tag.length()==game.voice.MAX_TAG else ".")+str(profile.suffix)
	return identity

func add_profile(id: int, player: Dictionary):
	var last_suffix = 0
	for other in profiles.values():
		if other.name.nocasecmp_to(player.name) != 0 or other.tag != player.tag:continue
		if other.suffix == 0:other.suffix = 1
		last_suffix = maxi(last_suffix, other.suffix)
	if last_suffix > 0:player.suffix = last_suffix + 1
	profiles[id] = player

func partners() -> Array:
	var ids = player_ids()
	ids.erase(multiplayer.get_unique_id())
	return ids

func player_position(id: int) -> Vector3:
	if id == multiplayer.get_unique_id():return Vector3(game.mx(), game.pilot.position.y, game.mz())
	if not remote_poses.has(id) or Time.get_ticks_msec() - pose_at.get(id, -10000) > 1200:return Vector3.INF
	var pose = remote_poses[id]
	return Vector3(pose[0], pose[1], pose[2])

func partner_distance(id: int) -> float:
	return player_position(multiplayer.get_unique_id()).distance_to(player_position(id))

func send_chat(packet: PackedByteArray):
	if handoff.draining():return
	if visiting:session_chat.rpc_id(1, packet)
	elif hosting:
		for id in guests:deliver_chat.rpc_id(id, 1, packet)

@rpc("any_peer", "call_remote", "reliable")
func session_chat(packet: PackedByteArray):
	var sender = multiplayer.get_remote_sender_id()
	if not hosting or handoff.draining() or not guests.has(sender):return
	if game.voice.receive_chat(sender, packet, game.code):
		for id in guests:
			if id != sender:deliver_chat.rpc_id(id, sender, packet)

@rpc("authority", "call_remote", "reliable")
func deliver_chat(sender: int, packet: PackedByteArray):
	if visiting and game.ui.state != "loading" and (sender == 1 or roster.has(sender)):
		game.voice.receive_chat(sender, packet, game.code)

func can_send(id: int) -> bool:
	if session_closing or handoff.draining() or not multiplayer.get_peers().has(id):return false
	var transport = multiplayer.multiplayer_peer as WebRTCMultiplayerPeer
	if not transport:return true
	if not transport.has_peer(id):return false
	var state = transport.get_peer(id)
	for channel in state.channels:
		if channel.get_ready_state() != WebRTCDataChannel.STATE_OPEN:return false
	return true

func send_voice(target: int, packet: PackedByteArray):
	if visiting and not leaving and can_send(1):session_voice.rpc_id(1, target, packet)
	elif hosting and guests.has(target) and can_send(target):deliver_voice.rpc_id(target, 1, packet)

# Guests only connect to the host. Relay discovery at any distance, but
# forward audio only when both travelers have recent, nearby positions.
@rpc("any_peer", "call_remote", "unreliable")
func session_voice(target: int, packet: PackedByteArray):
	var sender = multiplayer.get_remote_sender_id()
	if not hosting or handoff.draining() or not guests.has(sender) or target == sender:return
	if target == 1:
		game.voice.receive_audio(sender, packet, game.code)
	elif guests.has(target) and can_send(target):
		if packet.size() != 8:
			if packet.size() != game.voice.HEADER + 2 * game.voice.FRAMES:return
			var distance = player_position(sender).distance_to(player_position(target))
			if not is_finite(distance) or distance >= game.voice.RANGE_M:return
		deliver_voice.rpc_id(target, sender, packet)

@rpc("authority", "call_remote", "unreliable")
func deliver_voice(sender: int, packet: PackedByteArray):
	if visiting and (sender == 1 or roster.has(sender)):
		game.voice.receive_audio(sender, packet, game.code)

func ping_ms() -> int:
	if visiting:return peer_ping(1)
	var highest = -1
	for id in guests:highest = maxi(highest, peer_ping(id))
	return highest

func roster_ping(id: int) -> int:
	if id == 1:return 0
	if hosting:return peer_ping(id)
	if id == multiplayer.get_unique_id():return peer_ping(1)
	return roster_pings.get(id, -1)

@rpc("authority", "call_remote", "reliable")
func receive_pings(values: Dictionary):
	if visiting:roster_pings = values

func peer_ping(id: int) -> int:
	if not has_link(id):return -1
	if invite:return rtt.get(id, -1)
	var peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not peer or not multiplayer.get_peers().has(id):return -1
	var remote = peer.get_peer(id)
	if not remote or remote.get_state() != ENetPacketPeer.STATE_CONNECTED:return -1
	return roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func prepare_departure():
	leaving = true
	departure_confirmed = false
	game.voice.mute_mic()
	request_departure.rpc_id(1)
	var deadline = Time.get_ticks_msec() + 500
	while not departure_confirmed and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

@rpc("any_peer", "call_remote", "reliable")
func request_departure():
	var sender = multiplayer.get_remote_sender_id()
	if not hosting or not guests.has(sender):return
	remove_guest(sender)
	confirm_departure.rpc_id(sender)

@rpc("authority", "call_remote", "reliable")
func confirm_departure():
	departure_confirmed = true

func prepare_host_close():
	if session_closing:return
	for id in guests:
		if can_send(id):session_ending.rpc_id(id)
	session_closing = true
	await get_tree().create_timer(.25).timeout

@rpc("authority", "call_remote", "reliable")
func session_ending():
	session_closing = true
	game.voice.mute_mic()

func close():
	session_closing = false
	if merge_session:merge_session.reset()
	if handoff:handoff.watch.clear()
	leaving = false
	game.voice.end_session()
	pose_at.clear()
	hosting = false
	joining = false
	visiting = false
	if invite:
		invite.stop()
		invite.queue_free()
		invite = null
	rtt.clear()
	ping_sent.clear()
	next_ping = 0
	incoming_world.clear()
	guests.clear()
	dev_grants.clear()
	dev_granted = false
	roster.clear()
	profiles.clear()
	pending_join_notices.clear()
	roster_pings.clear()
	last_world = {}
	for id in avatars.keys():clear_avatar(id)
	last_bolt = {}
	remote_poses.clear()
	var peer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer or peer is WebRTCMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = null

func clear_avatar(id: int):
	if avatars.has(id):
		avatars[id].hide()
		avatars[id].queue_free()
		avatars.erase(id)
	remote_poses.erase(id)
	pending_join_notices.erase(id)
	pose_at.erase(id)
	game.voice.remove_player(id)

func peer_arrived(id):
	if invite and hosting:invite.connected(id)

func peer_left(id):
	if not hosting:return
	if invite:invite.remove_link.call_deferred(id)
	remove_guest(id)

func remove_guest(id: int):
	merge_session.peer_left(id)
	if not guests.erase(id):return
	dev_grants.erase(id)
	profiles.erase(id)
	clear_avatar(id)
	rtt.erase(id)
	ping_sent.erase(id)
	publish_roster()
	game.ui.say("Friend left the world")

func can_rpc() -> bool:
	return multiplayer != null and multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func publish_roster():
	for id in guests:
		if can_send(id):receive_roster.rpc_id(id, profiles)

@rpc("authority", "call_remote", "reliable")
func receive_roster(players: Dictionary):
	if not visiting:return
	if not profiles.is_empty():
		for id in players:
			if id != 1 and id != multiplayer.get_unique_id() and not profiles.has(id):
				pending_join_notices[id] = true
	roster.clear()
	profiles = players
	for id in pending_join_notices.keys():
		if not profiles.has(id):pending_join_notices.erase(id)
	for id in players:
		if id != 1:roster[id] = true
	for id in roster_pings.keys():
		if not roster.has(id):roster_pings.erase(id)
	for id in game.voice.session_rate.keys():
		if id != 1 and not roster.has(id):game.voice.remove_player(id)
	for id in remote_poses.keys():
		if id != 1 and not roster.has(id):clear_avatar(id)

func server_left():
	dev_granted = false
	if handoff.lost_host():return
	if leaving:
		departure_confirmed = true
		return
	if visiting:
		game.leave(false)
		game.ui.say("Disconnected from the host", 8.)
	elif joining:
		connection_failed()

func connection_failed():
	if not joining:return
	var message = "Could not connect using this invite. Check that the host is still online." if invite else "Could not reach the host. Check the address, UDP port, or whether the world is full."
	close()
	game.ui.say(message, 8.)

func request_world():
	if joining:
		if invite:invite.connected(1)
		admit.rpc_id(1, PROTOCOL, game.voice.username, game.voice.user_tag)

func shared_world() -> Dictionary:
	var state = {}
	for key in SHARED_FIELDS:
		state[key] = game.record[key]
	return state

@rpc("any_peer", "call_remote", "reliable")
func admit(protocol: int, username: String, tag: String):
	if not hosting:return
	var sender = multiplayer.get_remote_sender_id()
	if guests.has(sender):return
	var clean_tag = game.voice.clean_tag(tag.left(32))
	var clean_name = game.voice.clean_name(username.left(128))
	if protocol != PROTOCOL or guests.size() >= MAX_GUESTS or clean_tag.is_empty() or clean_name.is_empty():
		refuse.rpc_id(sender)
		return
	var snapshot = shared_world().duplicate(true)
	if guests.is_empty():last_world = snapshot.duplicate(true)
	guests[sender] = true
	if not profiles.has(1):profiles[1] = local_profile()
	add_profile(sender, {"name":clean_name,"tag":clean_tag,"suffix":0})
	snapshot.merge({"version": 2, "generator": game.record.get("generator", "atlas"),
		"generation": game.record.get("generation", 0),
		"time": game.climate.clock.hours()/24., "environment": game.climate.snapshot(), "elapsed": game.record.elapsed,
		"sky_state": game.dev_sky_state(),
		"areas": ["Sunlake Grove"], "location": [2., 9., -.113, 0.]})
	if invite:send_rtc_world([sender], {"seed": game.code, "snapshot": snapshot})
	else:open_world.rpc_id(sender, game.code, snapshot)
	if not hosting:return
	publish_roster()

@rpc("authority", "call_remote", "reliable")
func refuse():
	if not joining:return
	close()
	game.ui.say("The host is using a different multiplayer protocol", 8.)

@rpc("authority", "call_remote", "reliable")
func open_world(seed: int, snapshot: Dictionary):
	if not joining:return
	dev_granted = false
	if not game.enter_visit(seed, snapshot):
		close()
		game.ui.say("The host's world version is unsupported", 8.)
		return
	joining = false
	visiting = true
	merge_session.joined()

func send_rtc_world(ids: Array, payload: Dictionary):
	var bytes = var_to_bytes(payload)
	if bytes.size() > MAX_WORLD_BYTES:
		invite_failed("This world is too large for an invite session")
		return
	for offset in range(0, bytes.size(), WORLD_PART_BYTES):
		var end = mini(offset + WORLD_PART_BYTES, bytes.size())
		var part = bytes.slice(offset, end)
		for id in ids:rtc_world_part.rpc_id(id, part, end == bytes.size())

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

func grant_dev_access(id: int, granted: bool):
	if not hosting or not guests.has(id):return
	if granted:dev_grants[id] = true
	else:dev_grants.erase(id)
	if can_rpc() and can_send(id):set_dev_access.rpc_id(id, granted)

func revoke_all_dev_access():
	if hosting and can_rpc():
		for id in dev_grants.keys():
			if guests.has(id) and can_send(id):set_dev_access.rpc_id(id, false)
	dev_grants.clear()

func guest_has_dev_access(id: int) -> bool:
	return hosting and guests.has(id) and bool(dev_grants.get(id, false))

@rpc("authority", "call_remote", "reliable")
func set_dev_access(granted: bool):
	if not visiting:return
	dev_granted = bool(granted)
	if game and game.ui:
		if not dev_granted and game.ui.state in ["devtool", "devtool_guests"]:
			game.ui.page("photo" if game.ui.previous == "photo" else "play")
		elif game.ui.state == "pause" and game.ui.has_method("refresh_pause_rows"):
			game.ui.refresh_pause_rows()
		game.ui.say("Host granted sky controls for this session" if dev_granted else "Host revoked sky controls")

func broadcast_sky_state():
	if not hosting or not game or not can_rpc():return
	var state = game.dev_sky_state()
	state.environment = game.climate.packet()
	last_bolt = game.climate.bolt
	for id in guests:
		if can_send(id):sync_sky_state.rpc_id(id, state)

func broadcast_sky_event(event_name: String, payload: Dictionary = {}):
	if not hosting or not can_rpc():return
	for id in guests:
		if can_send(id):sync_sky_event.rpc_id(id, event_name, payload)

func send_dev_action(action: String, payload: Dictionary = {}):
	if visiting and dev_granted and can_rpc() and can_send(1):
		request_dev_action.rpc_id(1, action, payload)

@rpc("authority", "call_remote", "reliable")
func sync_sky_state(state: Dictionary):
	if visiting and game and state is Dictionary:
		game.apply_lan_sky_state(state)
		if state.has("environment"):
			game.climate.receive(state.environment)

@rpc("authority", "call_remote", "reliable")
func sync_sky_event(event_name: String, payload: Dictionary = {}):
	if visiting and game and payload is Dictionary:
		game.apply_lan_sky_event(event_name, payload)

@rpc("any_peer", "call_remote", "reliable")
func request_dev_action(action: String, payload: Dictionary = {}):
	var sender = multiplayer.get_remote_sender_id()
	_handle_dev_action(sender, action, payload)

func _handle_dev_action(sender: int, action: String, payload: Dictionary) -> bool:
	if not hosting or not guests.has(sender) or not bool(dev_grants.get(sender, false)):return false
	if not game or not (payload is Dictionary):return false
	match action:
		"set_time":
			var val = payload.get("phase")
			if not (val is float or val is int) or not is_finite(float(val)):return false
			return game.dev_set_time(float(val))
		"step_time":
			var val = payload.get("delta")
			if not (val is float or val is int) or not is_finite(float(val)):return false
			return game.dev_step_time(clampf(float(val), -1., 1.))
		"set_time_speed":
			var val = payload.get("speed")
			if not (val is float or val is int) or not is_finite(float(val)):return false
			return game.dev_set_time_speed(clampf(float(val), 0., 20.))
		"set_weather":
			var val = payload.get("weather")
			if not (val is int or (val is float and is_finite(val) and float(int(val)) == val)):return false
			var w = int(val)
			if w not in [-1, 0, 1, 2, 3]:return false
			return game.dev_set_weather(w)
		"shooting_star":
			return game.dev_trigger_shooting_star()
		"lightning_strike":
			return game.dev_trigger_lightning()
		"toggle_event":
			var ev = payload.get("event")
			if not (ev is String) or ev not in ["aurora", "meteor_shower", "firefly_surge", "rainbow"]:return false
			if payload.has("enabled") and not (payload.enabled is bool):return false
			return game.dev_toggle_event(ev, payload.get("enabled", null))
		"reset_sky":
			return game.dev_reset_sky()
	return false

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func travel(pose: Array):
	var sender = multiplayer.get_remote_sender_id()
	if not hosting or handoff.draining() or not guests.has(sender) or pose.size() != 11:return
	for value in pose:
		if typeof(value) != TYPE_FLOAT or not is_finite(value):return
	if not remote_poses.has(sender):game.ui.player_joined(player_name(sender))
	pose_at[sender] = Time.get_ticks_msec()
	remote_poses[sender] = pose
	for id in guests:
		if id != sender and can_send(id):show_pose.rpc_id(id, sender, pose)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func show_pose(id: int, pose: Array):
	if visiting and (id == 1 or roster.has(id)):
		if pending_join_notices.erase(id):game.ui.player_joined(player_name(id))
		pose_at[id] = Time.get_ticks_msec()
		remote_poses[id] = pose

func has_link(id: int) -> bool:
	return id == 1 if visiting else hosting and guests.has(id)

@rpc("any_peer", "call_remote", "unreliable")
func ping_probe(stamp: int):
	var sender = multiplayer.get_remote_sender_id()
	if invite and has_link(sender) and can_send(sender):ping_reply.rpc_id(sender, stamp)

@rpc("any_peer", "call_remote", "unreliable")
func ping_reply(stamp: int):
	var sender = multiplayer.get_remote_sender_id()
	if invite and has_link(sender) and stamp == ping_sent.get(sender, -1):
		rtt[sender] = Time.get_ticks_msec() - stamp
		ping_sent.erase(sender)

func tick(dt: float):
	handoff.tick()
	merge_session.tick()
	if leaving or session_closing or handoff.draining():return
	if joining and Time.get_ticks_msec() >= deadline:connection_failed()
	if not (visiting or hosting and not guests.is_empty()):return
	var ids = [1] if visiting else guests.keys()
	ids = ids.filter(can_send)
	if ids.is_empty():return
	if Time.get_ticks_msec() >= next_ping:
		var stamp = Time.get_ticks_msec()
		next_ping = stamp + 1000
		if invite:
			for id in ids:
				ping_sent[id] = stamp
				ping_probe.rpc_id(id, stamp)
		if hosting:
			var values = {}
			for id in ids:values[id] = peer_ping(id)
			for id in ids:receive_pings.rpc_id(id, values)
	if game.ui.state == "loading":return
	if hosting:
		check_in -= dt
		if check_in <= 0.:
			check_in = 1.
			var state = shared_world()
			var changed = state != last_world
			if changed and invite:
				send_rtc_world(ids, {"state": state, "elapsed": game.record.elapsed})
			else:
				var update = state if changed else {}
				for id in ids:update_world.rpc_id(id, update, game.record.elapsed)
			if not hosting:return
			if changed:last_world = state.duplicate(true)
			broadcast_sky_state()
		elif game.climate.flash > 0. and not is_same(game.climate.bolt, last_bolt):
			# Send the onset immediately through the reliable sky RPC.
			# Adding an RPC here would shift the numeric IDs for guest movement.
			broadcast_sky_state()
	send_in -= dt
	if send_in <= 0.:
		send_in = .05
		var model = game.pilot.model
		var speed = game.pilot.velocity.length() if game.ui.state == "play" else 0.
		var pose = [game.mx(), game.pilot.position.y, game.mz(), model.rotation.y,
			model.spread, model.air, model.bank, model.swim, speed, model.power, model.lean]
		if visiting:travel.rpc_id(1, pose)
		else:
			for id in ids:show_pose.rpc_id(id, 1, pose)
	for id in remote_poses:draw_traveler(id, remote_poses[id], dt)

func draw_traveler(id: int, remote_pose: Array, dt: float):
	var avatar = avatars.get(id)
	var origin = game.world.anchor
	var x = remote_pose[0] - float(origin.x) * game.world.WIDTH
	var z = remote_pose[2] - float(origin.y) * game.world.WIDTH
	if maxf(absf(x), absf(z)) > 1200. or absf(remote_pose[1]) > 10000.:
		if is_instance_valid(avatar):avatar.hide()
		return
	var target = Vector3(x, remote_pose[1], z)
	if not is_instance_valid(avatar):
		avatar = Traveler.new()
		add_child(avatar)
		avatars[id] = avatar
	var snap_pose = not avatar.visible
	avatar.show()
	var blend = 1. - exp(-dt * 17.)
	if snap_pose or avatar.position.distance_squared_to(target) > 900.:
		avatar.position = target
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
