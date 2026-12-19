extends Node

const Worlds = preload("world_merge.gd")
const PART_BYTES = 12000
const TIMEOUT = 45000

var game
var lan
var outgoing = {}
var incoming = {}
var stages = PackedByteArray()
var standby
var web: HTTPRequest
var next_check = 0
var action = ""
var reroute = ""
var watch = {}
var busy_request = false
var finishing = false

func setup(owner):
	lan = owner
	game = owner.game
	web = HTTPRequest.new()
	web.timeout = 6.
	web.max_redirects = 0
	add_child(web)
	web.request_completed.connect(decision_response)

func state_path(direction: String, seed: int) -> String:
	return game.shelf + "handoff-%s-%d.dat" % [direction, seed]

func blocks_slot(seed: int) -> bool:
	return FileAccess.file_exists(state_path("out", seed))

func start(peer: int):
	if not lan.hosting or not lan.invite or not lan.invite.supports_handoff or not lan.guests.has(peer) or not lan.merge_session.offer.is_empty() or not lan.merge_session.waiting.is_empty():return
	if not outgoing.is_empty() or lan.merge_session.identity.is_empty():return
	var recipient = lan.merge_session.identities.get(peer, "")
	if recipient.is_empty():return
	outgoing = {"peer":peer, "player":recipient, "seed":game.code, "id":Worlds.id(),
		"old_code":lan.invite.code, "old_token":lan.invite.token, "url":lan.invite.endpoint,
		"deadline":Time.get_ticks_msec()+TIMEOUT}
	propose.rpc_id(peer, outgoing.id)
	game.ui.page("handoff")
	game.ui.say("Waiting for the guest to accept", 45.)

@rpc("authority", "call_remote", "reliable")
func propose(id: String):
	if not lan.visiting or not lan.invite or not Worlds.valid_id(id) or not incoming.is_empty():return
	var seed = game.code
	if FileAccess.file_exists(lan.merge_session.source_path(seed)) or FileAccess.file_exists(state_path("in", seed)):
		accepted.rpc_id(1, id, false)
		game.ui.say("Handoff needs a free local slot for this seed", 8.)
		return
	incoming = {"id":id, "seed":seed, "old_code":lan.invite.code, "url":lan.invite.endpoint,
		"deadline":Time.get_ticks_msec()+TIMEOUT}
	game.ui.page("handoff")
	game.ui.say("The host offered you the world", 45.)

func reply_proposal(accept: bool):
	if incoming.is_empty() or incoming.get("accepted", false):return
	if accept:
		incoming.accepted = true
		incoming.deadline = Time.get_ticks_msec()+TIMEOUT
		accepted.rpc_id(1, incoming.id, true)
		game.ui.page("handoff")
		game.ui.say("Waiting for the world checkpoint", 45.)
	else:
		accepted.rpc_id(1, incoming.id, false)
		incoming.clear()
		game.ui.page("pause")

@rpc("any_peer", "call_remote", "reliable")
func accepted(id: String, accept: bool):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or outgoing.get("peer") != peer or outgoing.get("id") != id or outgoing.has("code"):return
	if not accept or not game.persist_world(game.record):
		cancel("Handoff declined or the current world could not be saved")
		return
	var checkpoint = game.record.duplicate(true)
	checkpoint.merge({"guest_bags": {}})
	checkpoint.guest_bags[lan.merge_session.identity] = checkpoint.bag
	checkpoint.bag = checkpoint.guest_bags.get(outgoing.player, preload("../field/pack.gd").slots(36))
	checkpoint.guest_bags.erase(outgoing.player)
	var arrival = lan.player_position(peer)
	checkpoint.location = [arrival.x, arrival.z, -.113, 0.] if arrival.is_finite() else [0., 9., -.113, 0.]
	checkpoint.flying = false
	checkpoint.erase("altitude")
	checkpoint.erase("momentum")
	checkpoint.slot = 0
	checkpoint.track = ""
	checkpoint.pin = ""
	var bytes = var_to_bytes(checkpoint)
	if bytes.size() > Worlds.MAX_BYTES:
		cancel("The checkpoint is too large to hand over")
		return
	outgoing.deadline = Time.get_ticks_msec()+TIMEOUT
	for offset in range(0, bytes.size(), PART_BYTES):
		checkpoint_part.rpc_id(peer, id, offset, bytes.size(), bytes.slice(offset, mini(offset+PART_BYTES, bytes.size())))

@rpc("authority", "call_remote", "reliable")
func checkpoint_part(id: String, offset: int, total: int, part: PackedByteArray):
	if not lan.visiting or incoming.get("id") != id or not incoming.get("accepted", false):return
	if offset != stages.size() or part.is_empty() or part.size() > PART_BYTES or total > Worlds.MAX_BYTES or offset + part.size() > total:
		abort_incoming("Invalid handoff checkpoint")
		return
	stages.append_array(part)
	if stages.size() != total:return
	var checkpoint = bytes_to_var(stages)
	stages.clear()
	if not checkpoint is Dictionary or not Worlds.validate(game.record, checkpoint):
		abort_incoming("Invalid handoff checkpoint")
		return
	incoming.checkpoint = checkpoint
	incoming.deadline = Time.get_ticks_msec()+TIMEOUT
	standby = lan.Invite.new()
	add_child(standby)
	standby.peer_ready.connect(standby_ready)
	standby.failed.connect(abort_incoming)
	standby.start(incoming.url, "", lan.PROTOCOL)

func standby_ready(_peer):
	standby.set_process(false)
	incoming.code = standby.code
	if Worlds.write(state_path("in", incoming.seed), incoming) != OK:
		abort_incoming("Could not save the handoff checkpoint")
		return
	ready.rpc_id(1, incoming.id, incoming.code)
	game.ui.say("Checkpoint saved. Waiting for ownership to transfer.", 45.)

@rpc("any_peer", "call_remote", "reliable")
func ready(id: String, code: String):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or outgoing.get("peer") != peer or outgoing.get("id") != id or not lan.Invite.is_code(code):return
	if code == outgoing.old_code:return
	outgoing.code = code
	if Worlds.write(state_path("out", outgoing.seed), outgoing) != OK:
		outgoing.erase("code")
		cancel("Could not record the ownership transfer")
		return
	for guest in lan.guests:
		if guest != peer:watch_handoff.rpc_id(guest, outgoing.id, code)
	next_check = 0
	game.ui.say("Confirming the new host with the invite service", 45.)

func cancel(message: String):
	if outgoing.is_empty() or outgoing.has("code"):return
	for guest in lan.guests:cancelled.rpc_id(guest, outgoing.id, message)
	outgoing.clear()
	game.ui.page("pause")
	game.ui.say(message, 8.)

@rpc("authority", "call_remote", "reliable")
func cancelled(id: String, message: String):
	if incoming.get("id") == id:abort_incoming(message, false)
	if watch.get("id") == id:watch.clear()

func abort_incoming(message: String, notify = true):
	if incoming.is_empty():return
	if notify and lan.visiting:accepted.rpc_id(1, incoming.id, false)
	if standby:
		standby.stop()
		standby.queue_free()
		standby = null
	var path = state_path("in", incoming.seed)
	if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	incoming.clear()
	stages.clear()
	if lan.visiting:game.ui.page("pause")
	game.ui.say(message, 8.)

func tick():
	var now = Time.get_ticks_msec()
	if not outgoing.is_empty() and not outgoing.has("code") and now >= outgoing.deadline:
		cancel("Handoff timed out. You are still hosting.")
	if not incoming.is_empty() and not incoming.has("code") and now >= incoming.deadline:
		abort_incoming("Handoff timed out")
	if now < next_check or busy_request:return
	next_check = now + 1500
	if outgoing.has("code"):
		var payload = {"token":outgoing.old_token, "id":outgoing.id, "code":outgoing.code}
		contact(outgoing, "handoff", payload)
	elif incoming.has("code"):
		contact(incoming, "decision", {"id":incoming.id})
	elif watch.get("disconnected", false):
		if now >= watch.deadline:
			watch.clear()
			game.leave(false)
		else:contact(watch, "follow", {"id":watch.id})

func contact(state: Dictionary, operation: String, payload: Dictionary):
	action = operation
	var route = "decision" if operation in ["verify", "follow"] else operation
	busy_request = web.request(state.url+"/v2/rooms/%s/%s" % [state.old_code, route],
		["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload)) == OK

func decision_response(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray):
	busy_request = false
	if result != HTTPRequest.RESULT_SUCCESS:return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:return
	if action == "handoff" and not outgoing.is_empty():
		if status == 200 and data.get("redirect") == outgoing.code:finish_outgoing()
		elif status in [403, 404, 409]:
			contact(outgoing, "verify", {"id":outgoing.id})
	elif action == "verify" and not outgoing.is_empty() and status == 200:
		if data.get("redirect") == outgoing.code:finish_outgoing()
		elif data.get("redirect", "").is_empty():
			DirAccess.remove_absolute(state_path("out", outgoing.seed))
			outgoing.erase("code")
			cancel("The invite expired before the world moved")
	elif action == "decision" and incoming.has("code") and status == 200:
		if data.get("redirect") == incoming.code:promote.call_deferred()
		elif data.get("expired", false):
			var was_visiting = lan.visiting
			abort_incoming("The original host left before the handoff committed", false)
			if was_visiting and not multiplayer.get_peers().has(1):game.leave(false)
	elif action == "follow" and not watch.is_empty() and status == 200 and data.get("redirect") == watch.code:
		reroute = watch.code
		reconnect.call_deferred()

func finish_outgoing():
	var state = outgoing
	outgoing = {}
	finishing = lan.hosting and lan.invite and lan.invite.code == state.old_code
	var slot = lan.merge_session.source_path(state.seed)
	var archived = game.shelf+"handoff-retired-%s.dat"%state.id
	var retired_marker = game.shelf+"retired-valley-%d.dat"%state.seed
	Worlds.retire(slot, archived, state_path("out", state.seed), retired_marker, state.id)
	if not finishing:return
	for peer in lan.guests:
		if peer != state.peer:redirect.rpc_id(peer, state.code)
	# Leave time for the reliable redirect. The old code also redirects at the service.
	await get_tree().create_timer(.6).timeout
	lan.close()
	finishing = false
	game.enter(state.seed, false, true)
	game.ui.say("World handed over. Join the old invite as a guest.", 8.)

@rpc("authority", "call_remote", "reliable")
func watch_handoff(id: String, code: String):
	if lan.visiting and lan.invite and Worlds.valid_id(id) and lan.Invite.is_code(code):
		watch = {"id":id, "code":code, "old_code":lan.invite.code, "url":lan.invite.endpoint,
			"disconnected":false}

func draining() -> bool:
	return finishing or not watch.is_empty() or (lan.invite and (
		(lan.hosting and outgoing.has("code") and lan.invite.code == outgoing.old_code)
		or (lan.visiting and incoming.has("code") and lan.invite.code == incoming.old_code)))

@rpc("authority", "call_remote", "reliable")
func redirect(code: String):
	if lan.visiting and lan.Invite.is_code(code):
		reroute = code
		reconnect.call_deferred()

func reconnect():
	if reroute.is_empty() or not lan.visiting:return
	var code = reroute
	reroute = ""
	var seed = game.ui.lan_seed
	lan.close()
	game.enter(seed, false, true)
	while game.ui.state == "loading":await get_tree().process_frame
	game.ui.page("join")
	lan.join(code)

func promote():
	if not game.title_after_load and not (lan.visiting and lan.invite and lan.invite.code == incoming.old_code):
		return
	var seed = incoming.seed
	var slot = lan.merge_session.source_path(seed)
	if FileAccess.file_exists(slot):
		var existing = Worlds.read(slot)
		if not existing is Dictionary or existing.get("transfer_world_id") != incoming.checkpoint.get("transfer_world_id"):
			game.ui.say("Handoff saved. Free the conflicting local world slot to host it.",8.)
			return
	elif Worlds.write(slot, incoming.checkpoint) != OK:
		game.ui.say("Could not activate the saved checkpoint. Retrying.",8.)
		return
	var next = standby
	standby = null
	DirAccess.remove_absolute(state_path("in", seed))
	incoming.clear()
	lan.close()
	game.enter(seed)
	if next:
		next.reparent(lan)
		if next.failed.is_connected(abort_incoming):next.failed.disconnect(abort_incoming)
		next.failed.connect(lan.invite_failed)
		next.link_removed.connect(lan.remove_guest)
		next.set_process(true)
		lan.invite = next
		lan.hosting = true
		lan.install_invite_peer(next.peer)
	game.ui.say("You now own this world", 8.)

func lost_host() -> bool:
	if incoming.has("code") and lan.invite and lan.invite.code == incoming.old_code:
		game.ui.say("Host disconnected. Checking the handoff result.", 8.)
		return true
	if not reroute.is_empty():
		reconnect.call_deferred()
		return true
	if not watch.is_empty():
		watch.disconnected = true
		watch.deadline = Time.get_ticks_msec() + 8000
		next_check = 0
		game.ui.say("Checking whether the world moved",8.)
		return true
	if not incoming.is_empty():abort_incoming("The host left before the checkpoint was ready", false)
	return false

func restore_pending():
	for file in DirAccess.get_files_at(game.shelf):
		if file.begins_with("handoff-out-") and file.ends_with(".dat") and outgoing.is_empty():
			var saved = Worlds.read(game.shelf+file)
			if saved is Dictionary and saved.has("code"):outgoing = saved
		if file.begins_with("handoff-in-") and file.ends_with(".dat") and incoming.is_empty():
			var saved = Worlds.read(game.shelf+file)
			if saved is Dictionary and saved.has("code"):incoming = saved
