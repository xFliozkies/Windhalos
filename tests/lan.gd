extends SceneTree

class SessionGame extends "res://main.gd":
	# Synthetic audio tests must run even if the desktop keeps another window focused.
	func voice_has_focus():
		return true

	func capture_play_mouse():
		return false

	func _notification(what):
		if what != NOTIFICATION_APPLICATION_FOCUS_OUT:super._notification(what)

const HOST_SLOT = "user://Living/valley-74.dat"
const GUEST_SLOT = "user://Living/valley-142.dat"
var game
var exchange: String
var failures = 0
var messages = []
var role = OS.get_environment("WINDHALOS_LAN_ROLE")
var test_handoff = OS.get_environment("WINDHALOS_TEST_HANDOFF") == "1"
var uses_invite = OS.get_environment("WINDHALOS_TEST_INVITE") == "1"

func _initialize():
	var profile = OS.get_environment("WINDHALOS_TEST_HOME")
	if profile.is_empty() or OS.get_environment("XDG_DATA_HOME") != profile \
			or not OS.get_user_data_dir().begins_with(profile + "/") \
			or not FileAccess.file_exists(profile.path_join(".windhalos-test")):
		quit(2)
		return
	exchange = OS.get_environment("WINDHALOS_LAN_EXCHANGE")
	run.call_deferred()

func wait_until(condition: Callable) -> bool:
	var deadline = Time.get_ticks_msec() + 45000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()

func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
		if game and game.ui:print("In-game status: ", game.ui.state, " / ", game.ui.message)
	return ok

func mark(name: String, data = ""):
	var path = exchange.path_join(name)
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	file.store_string(data)
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)

func marked(name: String) -> bool:
	return FileAccess.file_exists(exchange.path_join(name))

func check_protocol():
	# Godot assigns RPC IDs by method name. Two identical test peers can both
	# drift from the published table and still be able to talk to each other.
	var script: Script = game.lan.get_script()
	# StringName order is internal to Godot. Compare the published names alphabetically.
	var methods = script.get_rpc_config().keys().map(func(method):return str(method))
	methods.sort()
	check(game.lan.PROTOCOL == 9 and methods == [
		"admit", "confirm_departure", "deliver_chat", "deliver_voice", "open_world",
		"ping_probe", "ping_reply", "receive_pings", "receive_roster", "refuse",
		"request_departure", "request_dev_action", "rtc_world_part", "session_chat", "session_ending",
		"session_voice", "set_dev_access", "show_pose", "sync_sky_event", "sync_sky_state",
		"travel", "update_world"], "RPC methods match the protocol 9 clients")

func visible_traveler(id: int) -> bool:
	var avatar = game.lan.avatars.get(id)
	return is_instance_valid(avatar) and avatar.is_visible_in_tree() and game.lan.player_position(id).is_finite()

func run():
	game = SessionGame.new()
	game.name = "Windhalos"
	root.add_child(game)
	check_protocol()
	check(game.lan.Worlds.valid_id(game.lan.merge_session.identity)
		and game.lan.Worlds.read(game.shelf + "merge-player.dat") == game.lan.merge_session.identity,
		"first launch creates a persistent merge identity")
	game.voice.username = "Rowan" if role in ["guest2", "guest3"] else role
	game.voice.user_tag = "AB123"
	game.voice.message_received.connect(func(author, body):messages.append([author, body]))
	await wait_until(func():return game.ui.state != "loading")
	if game.ui.state == "identity":
		game.ui.identity_name.text = game.voice.username
		game.ui.identity_tag.text = game.voice.user_tag
		game.ui.confirm_identity()
	if check(game.ui.state == "title", "title loaded"):
		game.prefs.quality = 0
		if role == "host":
			await host()
		elif role == "guest":
			await visit()
		else:
			await additional_guest()
	game.shutdown()

func host():
	var invite_script = preload("res://network/invite.gd")
	var private = "candidate:1 1 UDP 123 192.168.1.4 4567 typ host"
	var shared = "candidate:1 1 UDP 123 100.64.1.4 4567 typ host"
	var relay = "candidate:1 1 UDP 123 141.101.90.1 4567 typ relay"
	check(not invite_script.public_candidate(private) and not invite_script.public_candidate(shared)
		and invite_script.public_candidate(relay), "Cloudflare TURN candidate filter keeps public relay addresses")
	game.ui.activate()
	if not check(await wait_until(func():return game.ui.state == "play"), "host world loaded"):return
	game.dev_set_time(13./24.)
	game.dev_set_weather(2)
	game.automate(KEY_TAB, true)
	await process_frame
	check(game.ui.state == "pack", "Tab still opens the solo pack")
	game.automate(KEY_TAB, false)
	game.ui.page("pause")
	game.ui.index = 6
	game.ui.activate()
	if not check(game.ui.state == "host", "Host world opens the host menu"):return
	if uses_invite:
		for index in 1000:
			game.record.changes["4800:4800:Forage:0:%d:0" % index] = INF
		game.ui.index = 2
		game.ui.activate()
		if not check(await wait_until(func():return game.lan.invite and not game.lan.invite.code.is_empty()),
				"host receives a WebRTC invite"):return
		mark("listening", game.lan.invite.code)
	else:
		if not game.lan.hosting:game.ui.activate()
		if not check(game.lan.hosting, "direct host is listening"):return
		mark("listening")
	game.ui.page("play")
	if not check(await wait_until(func():return marked("guest-ready") and not game.lan.avatars.is_empty()), "host sees visitor"):return
	if not check(game.lan.guests.keys().any(func(id):return game.ui.messages.any(func(entry):return entry.text == game.lan.player_name(id)+" joined the world.")), "host sees named join notice"):return

	check(await wait_until(func():return game.lan.ping_ms() >= 0), "host measures guest ping")
	if uses_invite:
		if not check(await wait_until(func():return game.lan.avatars.size() == 3 and marked("guest2-ready") and marked("guest3-ready")),
				"host sees all three guests"):return
		var duplicates = game.lan.guests.keys().filter(func(id):return game.lan.player_name(id) == "Rowan")
		check(duplicates.size() == 2 and game.lan.player_identity(duplicates[0]) == "Rowan#AB1231"
			and game.lan.player_identity(duplicates[1]) == "Rowan#AB1232", "duplicate identities follow join order")
	else:
		var guest_id = game.lan.guests.keys()[0]
		if not check(await wait_until(func():return visible_traveler(guest_id)), "host has a visible guest with a recent pose"):return
		var previous_x = game.lan.avatars[guest_id].position.x
		mark("move-guest")
		if not check(await wait_until(func():return visible_traveler(guest_id) and game.lan.avatars[guest_id].position.x < previous_x - 2.),
				"host sees guest movement"):return
		game.dev_set_weather(3)
		game.lan.check_in = .85
		game.dev_trigger_lightning()
		if not check(await wait_until(func():return marked("strike-seen")), "guest sees host lightning"):return
	game.dev_set_weather(1)
	if not test_handoff:
		game.voice.send_chat(game.code, "hello")
		if not check(await wait_until(func():return ["guest","reply"] in messages), "guest chat reaches host"):return
		if not check(await wait_until(func():return game.voice.hearing), "host hears nearby guest"):return
		check(await wait_until(func():return game.lan.guests.keys().any(func(id):return game.voice.speech_level(id) > .01)),
			"received PCM drives the speaker meter")
		mark("host-heard")
		if not check(await wait_until(func():return marked("voice-done")), "guest completed voice test"):return
	game.work.gather_near()
	var key = ""
	for resource in game.work.objects.values():
		if resource.kind in ["branch", "pebble", "flint"]:
			key = resource.key
			break
	if not check(not key.is_empty(), "forage near the grove"):return
	game.work.target = game.work.objects[key]
	game.work.apply("context")
	game.save()
	check(game.record.changes.has(key) and FileAccess.open(HOST_SLOT, FileAccess.READ).get_var().changes.has(key),
		"host gathered and saved a shared resource")
	mark("harvest", key)
	game.pilot.flight()
	if uses_invite:
		if not check(await wait_until(func():return marked("guest-verified") and marked("guest2-updated") and marked("guest3-updated")),
				"all three guests received the host's changes"):return
		if not check(await wait_until(func():return not game.lan.merge_session.offer.is_empty()), "host receives a partial-upload offer"):return
		game.lan.merge_session.answer_offer(true)
		mark("partial-accepted")
		if not check(await wait_until(func():return game.lan.merge_session.offer.get("bytes",PackedByteArray()).size() == 3),
				"host receives only the first chunk"):return
		check(not game.record.has("merge_receipts"), "partial upload never commits")
		mark("partial-seen")
		if not check(await wait_until(func():return marked("partial-disconnected")), "guest disconnects during incomplete upload"):return
		if not check(await wait_until(func():return not game.lan.merge_session.offer.is_empty() and not game.lan.merge_session.offer.accepted),
				"host receives the real merge offer"):return
		game.ui.page("merge")
		game.ui.index = 1
		game.ui.activate()
		game.ui.page("play")
		if not check(await wait_until(func():return marked("merge-verified")), "guest merges and claims recovery"):return
		var saved = game.lan.Worlds.read(HOST_SLOT)
		check(saved.merge_receipts.size() == 1 and saved.merge_recovery.values()[0].is_empty(),
			"host saved one receipt and claimed recovery")
		mark("cycle-slot")
		if not check(await wait_until(func():return marked("guest3-rejoined") and game.lan.guests.size() == 3),
				"a new connection reuses the freed slot"):return
		if test_handoff:
			await handoff_host()
		else:
			game.leave()
			check(await wait_until(func():return marked("guest-left")), "guest returned to title when WebRTC host left")
		return
	if not check(await wait_until(func():return marked("guest-verified") and game.lan.guests.is_empty()),
			"guest verifies world changes and disconnects"):return
	mark("reconnect")
	if not check(await wait_until(func():return marked("guest-rejoined")), "guest can rejoin the same session"):return
	game.leave()
	check(not game.lan.hosting and game.lan.avatars.is_empty(), "leaving closes the host session")
	check(await wait_until(func():return marked("guest-left")), "guest returned to title")

func visit():
	game.code = 142
	var fixture = {"version": 2, "location": [3., 4., 0., 0.]}
	var file = FileAccess.open(GUEST_SLOT, FileAccess.WRITE)
	file.store_var(fixture)
	file.close()
	if not check(await wait_until(func():return marked("listening")), "host listening"):return
	join(FileAccess.get_file_as_string(exchange.path_join("listening")) if uses_invite else "127.0.0.1")
	if not check(await wait_until(func():return game.lan.visiting and game.ui.state == "play" and not game.lan.avatars.is_empty()),
			"join from title and see host"):return
	check(game.code == 74 and game.record.generator == game.world.Geology.GEOLOGY_ID, "visit matches seed and generator")
	check(game.pilot.first, "guest starts in first person")
	check(game.weather == 2 and absf(game.sky.phase - 13. / 24.) < .02, "late join receives host climate")
	if uses_invite:
		check(game.record.changes.size() == 1000, "received a snapshot larger than one WebRTC packet")
		mark("guest-ready")
		check(await wait_until(func():return game.lan.player_ids().size() == 4 and game.lan.avatars.size() == 3),
			"guest receives the full roster and sees three other travelers")
	check(await wait_until(func():return game.lan.ping_ms() >= 0), "guest measures host ping")
	check(await wait_until(func():return game.lan.player_ids().all(func(id):return game.lan.roster_ping(id) >= 0)),
		"guest sees latency for every player including their own")
	check(game.lan.roster_ping(1) == 0 and game.lan.roster_ping(game.multiplayer.get_unique_id()) == game.lan.ping_ms(),
		"host is local and guest row matches their own ping")
	game.automate(KEY_TAB, true)
	await process_frame
	check(game.ui.player_list_visible(), "holding Tab opens the player list")
	await RenderingServer.frame_post_draw
	var screenshot = root.get_texture().get_image()
	check(screenshot.save_png(OS.get_environment("WINDHALOS_OUTPUT").path_join("players.png")) == OK, "player list captured")
	game.automate(KEY_TAB, false)
	await process_frame
	check(not game.ui.player_list_visible() and game.ui.state == "play", "releasing Tab closes the list")
	if not uses_invite:
		if not check(await wait_until(func():return visible_traveler(1)), "guest has a visible host with a recent pose"):return
		mark("guest-ready")
		if not check(await wait_until(func():return marked("move-guest")), "host received guest pose"):return
		game.pose(-2.,9.,-.113,0.)
		if not check(await wait_until(func():return game.weather == 3 and game.storm and (game.storm.active or game.storm.flash_left > 0. or game.storm.thunder_left > 0.)), "guest receives host storm and lightning"):return
		mark("strike-seen")
	if not test_handoff:
		if not check(await wait_until(func():return ["host","hello"] in messages), "host chat reaches guest"):return
		check(await wait_until(func():return game.weather == 1), "host forecast reaches visitor")
		check(game.voice.in_session and not game.voice.link, "session replaces LAN discovery")
		game.voice.send_chat(game.code, "reply")
		game.voice.prepare_input()
		var source = AudioStreamGenerator.new()
		source.mix_rate = 48000
		game.voice.mic.stream = source
		press_game_key(KEY_T)
		if not check(await wait_until(func():return game.voice.open_mic and game.voice.mic.playing), "T enabled generated mic"):return
		var output = game.voice.mic.get_stream_playback()
		var samples = PackedVector2Array()
		for i in 960:samples.append(Vector2.ONE * .25 * sin(i * .2))
		for i in 300:
			if marked("host-heard") and (not uses_invite or (marked("guest2-heard") and marked("guest3-heard"))):break
			if output.can_push_buffer(960):output.push_buffer(samples)
			await create_timer(.02).timeout
		press_game_key(KEY_T)
		check(not game.voice.open_mic and not game.voice.mic.playing, "T muted mic")
		mark("voice-done")
	if not check(await wait_until(func():return marked("harvest")), "host harvested"):return
	var key = FileAccess.get_file_as_string(exchange.path_join("harvest"))
	if not check(await wait_until(func():return game.record.changes.has(key)), "guest received the depletion record"):return
	check(await wait_until(func():return hidden_resource(key)),
		"host harvest hides the resource in an already loaded guest chunk")
	check(await wait_until(func():return not game.lan.avatars.is_empty() and game.lan.avatars[1].spread > .4),
		"visitor sees host wings open")
	game.save()
	check(not FileAccess.file_exists(HOST_SLOT) and FileAccess.open(GUEST_SLOT, FileAccess.READ).get_var() == fixture,
		"guest's local slots are untouched")
	if uses_invite:
		mark("guest-verified")
		if not await verify_merge():return
		if test_handoff:
			await follow_handoff()
			return
		check(await wait_until(func():return game.ui.state == "title"), "WebRTC host disconnect returns guest to title")
		check(game.code == 142 and not game.lan.visiting, "guest's seed selection restored")
		mark("guest-left")
		return
	game.ui.page("pause")
	game.ui.index = 4
	game.ui.activate()
	mark("guest-verified")
	if not check(await wait_until(func():return game.ui.state == "title" and marked("reconnect")),
			"guest can leave while host stays open"):return
	join("::1")
	if not check(await wait_until(func():return game.lan.visiting and game.ui.state == "play"),
			"guest rejoined using IPv6"):return
	check(game.record.changes.has(key) and hidden_resource(key), "rejoin snapshot contains prior harvest")
	mark("guest-rejoined")
	check(await wait_until(func():return game.ui.state == "title"), "host disconnect returns guest to title")
	check(game.code == 142 and not game.lan.visiting and game.lan.avatars.is_empty(), "guest's seed selection restored")
	mark("guest-left")

func verify_merge() -> bool:
	var source = {
		"version": 2, "generator": game.record.generator, "bag": [{"id":"branch","n":2,"water":0}],
		"sites": {"made1":{"kind":"planter","x":200.,"y":1.,"z":200.,"rot":0.,"item":{},
			"plant":"","moist":0,"since":0.}},
	}
	if not check(game.lan.Worlds.write(HOST_SLOT, source) == OK, "guest creates matching source fixture"):return false
	if not check(await wait_until(func():return not game.lan.merge_session.world_id.is_empty()),
			"guest receives a persistent world identity"):return false
	var partial_id = game.lan.Worlds.id()
	var session = game.lan.merge_session
	session.request_offer.rpc_id(1, partial_id, game.code, game.record.generator, 30)
	if not check(await wait_until(func():return marked("partial-accepted")), "host accepts staged upload"):return false
	session.upload.rpc_id(1, partial_id, 0, PackedByteArray([1, 2, 3]))
	if not check(await wait_until(func():return marked("partial-seen")), "incomplete upload reached host staging"):return false
	var code = game.lan.invite.code
	game.leave()
	if not check(await wait_until(func():return game.ui.state == "title"), "guest disconnects during transfer"):return false
	check(FileAccess.file_exists(HOST_SLOT), "source save survives incomplete transfer")
	mark("partial-disconnected")
	join(code)
	if not check(await wait_until(func():return (game.lan.visiting and game.ui.state=="play"
			and not game.lan.merge_session.world_id.is_empty())), "guest can retry after reconnect"):return false
	game.ui.page("merge")
	game.ui.index = 2
	game.ui.activate()
	if not check(await wait_until(func():return not FileAccess.file_exists(HOST_SLOT) and game.lan.merge_session.recovery_count == 2),
			"confirmed merge retires the source slot and publishes recovery"):return false
	game.ui.page("merge")
	game.ui.index = 1
	game.ui.activate()
	if not check(await wait_until(func():return game.lan.merge_session.recovery_count == 0 and game.work.pack.count("branch") == 2),
			"claim moves recovered items into the guest pack"):return false
	game.ui.page("play")
	mark("merge-verified")
	return true

func additional_guest():
	if not check(await wait_until(func():return marked("listening")), "host listening"):return
	var code = FileAccess.get_file_as_string(exchange.path_join("listening"))
	join(code)
	if not check(await wait_until(func():return game.lan.visiting and game.ui.state == "play"), "additional guest joins same code"):return
	mark(role + "-ready")
	check(await wait_until(func():return game.lan.player_ids().size() == 4 and game.lan.avatars.size() == 3),
		"additional guest receives all players")
	if not test_handoff:
		if not check(await wait_until(func():return ["guest","reply"] in messages), "guest chat relayed"):return
		if not check(await wait_until(func():return game.voice.hearing), "guest speech relayed"):return
		game.automate(KEY_Y, true)
		await create_timer(.15).timeout
		game.automate(KEY_Y, false)
		check(not game.voice.listening and not game.voice.hearing, "Y muted speaker")
		await process_frame
		game.automate(KEY_Y, true)
		if not check(await wait_until(func():return game.voice.hearing), "Y restored incoming speech"):return
		game.automate(KEY_Y, false)
		mark(role + "-heard")
	if not check(await wait_until(func():return marked("harvest")), "host shared a harvest"):return
	var key = FileAccess.get_file_as_string(exchange.path_join("harvest"))
	check(await wait_until(func():return game.record.changes.has(key)), "additional guest sees shared world changes")
	mark(role + "-updated")
	if role == "guest3":
		if not check(await wait_until(func():return marked("cycle-slot")), "host requests slot reuse check"):return
		var old_id = game.multiplayer.get_unique_id()
		game.leave()
		if not check(await wait_until(func():return game.ui.state == "title"), "guest leaves freely"):return
		join(code)
		if not check(await wait_until(func():return game.lan.visiting and game.ui.state == "play"), "same code admits guest again"):return
		check(game.multiplayer.get_unique_id() != old_id and game.record.changes.has(key), "fresh peer ID and current world snapshot")
		mark("guest3-rejoined")
	if test_handoff:
		if role == "guest2":await take_handoff()
		else:await follow_handoff()
		return
	check(await wait_until(func():return game.ui.state == "title"), "additional guest returns to title")

func handoff_host():
	var old_code = game.lan.invite.code
	if not check(await wait_until(func():return marked("handoff-target")), "replacement host is ready to volunteer"):return
	var target = int(FileAccess.get_file_as_string(exchange.path_join("handoff-target")))
	game.lan.handoff.start(target)
	if not check(await wait_until(func():return marked("handoff-declined") and game.lan.handoff.outgoing.is_empty()),
			"declined handoff returns control to the original host"):return
	check(game.lan.hosting and FileAccess.file_exists(HOST_SLOT), "declined handoff preserves the original playable save")
	game.lan.handoff.start(target)
	if not check(await wait_until(func():return game.ui.state == "title" and marked("new-host")),
			"original host leaves after confirmed handoff"):return
	check(not FileAccess.file_exists(HOST_SLOT), "original host's slot is retired")
	join(old_code)
	check(await wait_until(func():return game.lan.visiting and game.ui.state == "play"),
		"original host joins the new host using the old code")
	mark("former-host-joined")
	check(await wait_until(func():return game.ui.state == "title"), "new host can close the world")

func take_handoff():
	mark("handoff-target", str(game.multiplayer.get_unique_id()))
	if not check(await wait_until(func():return game.ui.state == "handoff" and not game.lan.handoff.incoming.is_empty()),
			"guest receives handoff offer"):return
	game.ui.index = 1
	game.ui.activate()
	mark("handoff-declined")
	if not check(await wait_until(func():return game.ui.state == "handoff" and not game.lan.handoff.incoming.is_empty()),
			"guest receives a fresh offer after declining"):return
	game.ui.activate()
	if not check(await wait_until(func():return game.lan.hosting and game.ui.state == "play"),
			"guest becomes host from the staged checkpoint"):return
	var saved = game.lan.Worlds.read(HOST_SLOT)
	check(saved is Dictionary and saved.merge_receipts.size() == 1 and saved.guest_bags.values()[0][0].id == "branch",
		"handoff preserves merge receipts and the recovered backpack")
	mark("new-host", game.lan.invite.code)
	if not check(await wait_until(func():return marked("former-host-joined") and game.lan.guests.size() == 3),
			"all three remaining players reconnect to the new host"):return
	game.leave()

func follow_handoff():
	if not check(await wait_until(func():return marked("new-host")), "new host came online"):return
	var next_code = FileAccess.get_file_as_string(exchange.path_join("new-host"))
	check(await wait_until(func():return game.lan.visiting and game.lan.invite and game.lan.invite.code == next_code and game.ui.state == "play"),
		"guest reconnects after handoff")
	check(await wait_until(func():return game.ui.state == "title"), "guest returns to title after new host leaves")

func press_game_key(key: int):
	var event = InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._input(event)

func join(address = "127.0.0.1"):
	game.ui.index = 6
	game.ui.activate()
	game.ui.lan_address.text = address
	game.ui.lan_address.text_submitted.emit(game.ui.lan_address.text)

func hidden_resource(key: String) -> bool:
	for chunk in game.world.active.values():
		var resource = chunk.resources.get(key, {})
		if not resource.is_empty():
			return resource.mm.get_instance_transform(resource.index).basis.x.length() < .001
	return false
