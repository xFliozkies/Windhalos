extends Node

const Worlds = preload("world_merge.gd")
const PART_BYTES = 12000
const OFFER_MS = 90000

var game
var lan
var offer = {}
var waiting = []
var outgoing = {}
var world_id = ""
var identity = ""
var identities = {}
var recovery_count = 0
var recovery_preview = []

func setup(owner):
	lan = owner
	game = owner.game
	var path = game.shelf + "merge-player.dat"
	var saved = Worlds.read(path)
	identity = saved if saved is String and Worlds.valid_id(saved) else Worlds.id()
	if saved != identity and Worlds.write(path, identity) != OK:identity = ""

func source_path(seed: int) -> String:
	return game.shelf + "valley-%d.dat" % seed

func pending_path(seed: int) -> String:
	return game.shelf + "merge-pending-%d.dat" % seed

func source_seeds() -> Array:
	if not lan.visiting:return []
	var seed = int(game.code)
	return [seed] if FileAccess.file_exists(source_path(seed)) and not FileAccess.file_exists(pending_path(seed)) else []

func reset():
	offer.clear()
	waiting.clear()
	outgoing.clear()
	identities.clear()
	world_id = ""
	recovery_count = 0
	recovery_preview.clear()

func peer_left(peer: int):
	identities.erase(peer)
	if offer.get("peer") == peer:offer.clear()
	waiting = waiting.filter(func(request):return request.peer != peer)

func leave_offer():
	if not offer.is_empty():
		answer.rpc_id(offer.peer, offer.id, false, "The host cancelled the merge")
		offer.clear()

func tick():
	if not offer.is_empty() and Time.get_ticks_msec() >= offer.deadline:
		var peer = offer.peer
		var id = offer.id
		offer.clear()
		if lan.guests.has(peer):answer.rpc_id(peer, id, false, "The merge request expired")
	if offer.is_empty() and not waiting.is_empty():
		offer = waiting.pop_front()
		offer.deadline = Time.get_ticks_msec() + OFFER_MS
		game.ui.say("A guest requested a world merge. Review it in the pause menu.", 12.)

func joined():
	if not identity.is_empty():identify.rpc_id(1, identity)

@rpc("any_peer", "call_remote", "reliable")
func identify(player: String):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or not lan.guests.has(peer) or not Worlds.valid_id(player) or identities.has(peer):return
	if identities.values().has(player):return
	identities[peer] = player
	publish_profile(peer)

func publish_profile(peer: int):
	var player = identities.get(peer, "")
	if player.is_empty():return
	var recovery = game.record.get("merge_recovery", {}).get(player, [])
	var count = 0
	for stack in recovery:count += stack.n
	var bag = game.record.get("guest_bags", {}).get(player, [])
	profile.rpc_id(peer, game.record.transfer_world_id, count, recovery.slice(0,8), bag)

@rpc("authority", "call_remote", "reliable")
func profile(host_world: String, count: int, preview: Array, bag: Array):
	if not lan.visiting:return
	world_id = host_world
	recovery_count = count
	recovery_preview = preview
	if bag.size() == 36:
		var local_bag = game.work.pack.bag
		for i in bag.size():local_bag[i] = bag[i]
	var pending = Worlds.read(pending_path(game.code))
	if pending is Dictionary and pending.get("world") == world_id:
		query_receipt.rpc_id(1, pending.id)

func request(seed: int):
	if not lan.visiting or identity.is_empty() or world_id.is_empty() or not outgoing.is_empty() or seed not in source_seeds():
		game.ui.say("No compatible save is ready to merge", 8.)
		return
	var source_hash = FileAccess.get_sha256(source_path(seed))
	var source = Worlds.read(source_path(seed))
	if not source is Dictionary or not Worlds.validate(game.record, source):
		game.ui.say("That save does not match this world", 8.)
		return
	var bytes = var_to_bytes(Worlds.contribution(source))
	if bytes.size() > Worlds.MAX_BYTES:
		game.ui.say("That save is too large to merge", 8.)
		return
	if source_hash.is_empty() or FileAccess.get_sha256(source_path(seed)) != source_hash:
		game.ui.say("Could not verify the selected source save", 8.)
		return
	outgoing = {"id": Worlds.id(), "seed": seed, "world": world_id, "bytes": bytes,
		"source_hash": source_hash}
	request_offer.rpc_id(1, outgoing.id, seed, source.get("generator", "atlas"), bytes.size())
	game.ui.say("Merge request sent", 8.)

@rpc("any_peer", "call_remote", "reliable")
func request_offer(id: String, seed: int, generator: String, size: int):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or not identities.has(peer) or not Worlds.valid_id(id):return
	if seed != game.code or generator != game.record.get("generator", "atlas") or size <= 0 or size > Worlds.MAX_BYTES:
		answer.rpc_id(peer, id, false, "These worlds are incompatible")
		return
	if game.record.get("merge_receipts", {}).has(id):
		send_receipt(peer, id)
		return
	if not lan.handoff.outgoing.is_empty() or lan.handoff.finishing:
		answer.rpc_id(peer, id, false, "The world is being handed over")
		return
	if offer.get("peer") == peer or waiting.any(func(request):return request.peer == peer):
		answer.rpc_id(peer, id, false, "You already have a merge request")
		return
	waiting.append({"peer": peer, "id": id, "size": size, "accepted": false, "bytes": PackedByteArray()})
	tick()

func answer_offer(accepted: bool):
	if offer.is_empty() or offer.accepted:return
	var peer = offer.peer
	var id = offer.id
	if not accepted or not game.persist_world(game.record):
		offer.clear()
		answer.rpc_id(peer, id, false, "The host declined or could not save")
		return
	offer.accepted = true
	offer.deadline = Time.get_ticks_msec() + OFFER_MS
	answer.rpc_id(peer, id, true, "")

@rpc("authority", "call_remote", "reliable")
func answer(id: String, accepted: bool, message: String):
	if not lan.visiting or outgoing.get("id") != id:return
	if not accepted:
		outgoing.clear()
		game.ui.say(message, 8.)
		return
	var bytes = outgoing.bytes
	for offset in range(0, bytes.size(), PART_BYTES):
		upload.rpc_id(1, id, offset, bytes.slice(offset, mini(offset + PART_BYTES, bytes.size())))
	game.ui.say("Sending the selected world", 8.)

@rpc("any_peer", "call_remote", "reliable")
func upload(id: String, offset: int, part: PackedByteArray):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or offer.get("peer") != peer or offer.get("id") != id or not offer.accepted:return
	if offset != offer.bytes.size() or part.is_empty() or part.size() > PART_BYTES or offset + part.size() > offer.size:
		leave_offer()
		return
	offer.deadline = Time.get_ticks_msec() + OFFER_MS
	offer.bytes.append_array(part)
	if offer.bytes.size() == offer.size:
		var decoded = bytes_to_var(offer.bytes)
		if not decoded is Dictionary or not Worlds.validate(game.record, decoded):
			leave_offer()
			return
		offer.source = decoded
		offer.bytes.clear()
		ready_to_commit.rpc_id(peer, id)

@rpc("authority", "call_remote", "reliable")
func ready_to_commit(id: String):
	if not lan.visiting or outgoing.get("id") != id:return
	var seed = outgoing.seed
	var metadata = {"id": id, "world": world_id, "source_hash": outgoing.source_hash}
	if FileAccess.get_sha256(source_path(seed)) != outgoing.source_hash or Worlds.write(pending_path(seed), metadata) != OK:
		cancel_offer.rpc_id(1, id)
		outgoing.clear()
		game.ui.say("Could not lock the source save. Merge cancelled.", 8.)
		return
	commit_offer.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func cancel_offer(id: String):
	var peer = multiplayer.get_remote_sender_id()
	if offer.get("peer") == peer and offer.get("id") == id:offer.clear()
	waiting = waiting.filter(func(request):return request.peer != peer or request.id != id)

@rpc("any_peer", "call_remote", "reliable")
func commit_offer(id: String):
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or not identities.has(peer):return
	if offer.get("peer") == peer and offer.get("id") == id and offer.has("source"):
		var candidate = Worlds.plan(game.record, offer.source, identities[peer], id)
		offer.clear()
		if not candidate.is_empty() and game.persist_world(candidate):
			game.apply_host_merge(candidate)
			publish_profile(peer)
			game.ui.say("Guest world merged", 8.)
	send_receipt(peer, id)

@rpc("any_peer", "call_remote", "reliable")
func query_receipt(id: String):
	var peer = multiplayer.get_remote_sender_id()
	if lan.hosting and identities.has(peer):send_receipt(peer, id)

func send_receipt(peer: int, id: String):
	var saved = game.record.get("merge_receipts", {}).get(id, {})
	if saved.get("player") != identities[peer]:saved = {}
	receipt.rpc_id(peer, id, saved)

@rpc("authority", "call_remote", "reliable")
func receipt(id: String, result: Dictionary):
	if not lan.visiting:return
	var seed = int(game.code)
	var path = pending_path(seed)
	var pending = Worlds.read(path)
	if not pending is Dictionary or pending.get("id") != id or pending.get("world") != world_id:return
	outgoing.clear()
	if result.is_empty():
		DirAccess.remove_absolute(path)
		game.ui.say("Merge did not commit. Your local save is available.", 8.)
		return
	var source = source_path(seed)
	# Keep the retired backup outside the playable slot list.
	var retired = game.shelf + "merge-retired-%s.dat" % id
	var marker = game.shelf + "retired-valley-%d.dat" % seed
	if not Worlds.retire(source, retired, path, marker, id, pending.source_hash):
		game.ui.say("Merge saved by host. Your source slot remains locked.", 8.)
		return
	game.ui.say("Merged %d placements. %d conflicts sent to recovery." % [result.added, result.conflicts], 8.)

@rpc("any_peer", "call_remote", "reliable")
func claim_recovery():
	var peer = multiplayer.get_remote_sender_id()
	if not lan.hosting or not identities.has(peer):return
	var candidate = Worlds.claim(game.record, identities[peer])
	if not candidate.is_empty() and game.persist_world(candidate):
		game.record.guest_bags = candidate.guest_bags
		game.record.merge_recovery = candidate.merge_recovery
	publish_profile(peer)

func cancel_request():
	if outgoing.is_empty() or FileAccess.file_exists(pending_path(game.code)):return
	cancel_offer.rpc_id(1, outgoing.id)
	outgoing.clear()
	game.ui.say("Merge request cancelled", 8.)

func claim_as_host():
	if not lan.hosting or identity.is_empty():return
	var candidate = Worlds.claim(game.record, identity, true)
	if candidate.is_empty() or not game.persist_world(candidate):return
	for i in candidate.bag.size():game.record.bag[i] = candidate.bag[i]
	game.record.merge_recovery = candidate.merge_recovery
