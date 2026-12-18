extends SceneTree

const HOST_SLOT = "user://Living/valley-74.dat"
const GUEST_SLOT = "user://Living/valley-142.dat"
var game
var exchange: String
var failures = 0
var messages = []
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
	if not ok:failures += 1
	return ok

func mark(name: String, data = ""):
	var path = exchange.path_join(name)
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	file.store_string(data)
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)

func marked(name: String) -> bool:
	return FileAccess.file_exists(exchange.path_join(name))

func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.voice.username = OS.get_environment("WINDHALOS_LAN_ROLE")
	game.voice.message_received.connect(func(author, body):messages.append([author, body]))
	if check(await wait_until(func():return game.ui.state == "title"), "title loaded"):
		game.prefs.quality = 0
		if OS.get_environment("WINDHALOS_LAN_ROLE") == "host":
			await host()
		else:
			await visit()
	game.shutdown()

func host():
	game.ui.activate()
	if not check(await wait_until(func():return game.ui.state == "play"), "host world loaded"):return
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
	if not check(await wait_until(func():return marked("guest-ready") and is_instance_valid(game.lan.avatar)), "host sees visitor"):return
	game.voice.send_chat(game.code, "hello")
	if not check(await wait_until(func():return ["guest","reply"] in messages), "guest chat reaches host"):return
	if not check(await wait_until(func():return game.voice.peers.has(game.lan.guest) and game.lan.partner_distance()<30.), "nearby guest without LAN discovery"):return
	var samples = PackedVector2Array()
	for i in 320:samples.append(Vector2.ONE * .25 * sin(i * .2))
	var packet = game.voice.encode_audio(game.voice.header(game.code, Vector3.ZERO), samples)
	for i in 100:
		if marked("heard"):break
		game.voice.send_to(game.lan.guest, packet)
		await create_timer(.03).timeout
	check(marked("heard"), "guest played session audio")

	check(await wait_until(func():return game.lan.ping_ms() >= 0), "host measures guest ping")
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
		if not check(await wait_until(func():return marked("guest-verified")), "guest verified WebRTC play"):return
		game.leave()
		check(await wait_until(func():return marked("guest-left")), "guest returned to title when WebRTC host left")
		return
	if not check(await wait_until(func():return marked("guest-verified") and game.lan.guest == 0),
			"guest verifies world changes and disconnects"):return
	mark("reconnect")
	if not check(await wait_until(func():return marked("guest-rejoined")), "guest can rejoin the same session"):return
	game.leave()
	check(not game.lan.hosting and not is_instance_valid(game.lan.avatar), "leaving closes the host session")
	check(await wait_until(func():return marked("guest-left")), "guest returned to title")

func visit():
	game.code = 142
	var fixture = {"version": 2, "location": [3., 4., 0., 0.]}
	var file = FileAccess.open(GUEST_SLOT, FileAccess.WRITE)
	file.store_var(fixture)
	file.close()
	if not check(await wait_until(func():return marked("listening")), "host listening"):return
	join(FileAccess.get_file_as_string(exchange.path_join("listening")) if uses_invite else "127.0.0.1")
	if not check(await wait_until(func():return game.lan.visiting and game.ui.state == "play" and is_instance_valid(game.lan.avatar)),
			"join from title and see host"):return
	check(game.code == 74 and game.record.generator == game.world.Highlands.GENERATOR, "visit matches seed and generator")
	check(game.pilot.first, "guest starts in first person")
	if uses_invite:
		check(game.record.changes.size() == 1000, "received a snapshot larger than one WebRTC packet")
	check(await wait_until(func():return game.lan.ping_ms() >= 0), "guest measures host ping")
	game.automate(KEY_TAB, true)
	await process_frame
	check(game.ui.player_list_visible(), "holding Tab opens the player list")
	await RenderingServer.frame_post_draw
	var screenshot = root.get_texture().get_image()
	check(screenshot.save_png(OS.get_environment("WINDHALOS_OUTPUT").path_join("players.png")) == OK, "player list captured")
	game.automate(KEY_TAB, false)
	await process_frame
	check(not game.ui.player_list_visible() and game.ui.state == "play", "releasing Tab closes the list")
	mark("guest-ready")
	if not check(await wait_until(func():return ["host","hello"] in messages), "host chat reaches guest"):return
	check(game.voice.in_session and not game.voice.link, "session replaces LAN discovery")
	game.voice.send_chat(game.code, "reply")
	if not check(await wait_until(func():return game.voice.hearing), "nearby speech received"):return
	game.voice.toggle_speaker()
	check(not game.voice.hearing and not game.voice.peers[1].speaker.playing, "speaker mute stops playback")
	mark("heard")
	if not check(await wait_until(func():return marked("harvest")), "host harvested"):return
	var key = FileAccess.get_file_as_string(exchange.path_join("harvest"))
	if not check(await wait_until(func():return game.record.changes.has(key)), "guest received the depletion record"):return
	check(await wait_until(func():return hidden_resource(key)),
		"host harvest hides the resource in an already loaded guest chunk")
	check(await wait_until(func():return is_instance_valid(game.lan.avatar) and game.lan.avatar.spread > .4),
		"visitor sees host wings open")
	game.save()
	check(not FileAccess.file_exists(HOST_SLOT) and FileAccess.open(GUEST_SLOT, FileAccess.READ).get_var() == fixture,
		"guest's local slots are untouched")
	if uses_invite:
		mark("guest-verified")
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
	check(game.code == 142 and not game.lan.visiting and not is_instance_valid(game.lan.avatar), "guest's seed selection restored")
	mark("guest-left")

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
