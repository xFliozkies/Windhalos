extends SceneTree
# Seed 74. Exercise normal perspective, camera and streaming in the main scene.
var game
var phase = 0.49
var failed = false

func _initialize():
	run.call_deferred()

func frame():
	# In play the clock advances by one fixed 30 Hz step before drawing.
	game.climate.clock.set_time(phase*24. - (game.climate.clock.scale/108000. if game.ui.state=="play" else 0.))
	await RenderingServer.frame_post_draw

func capture(label, measure = false):
	var samples = []
	for i in (120 if measure else 1):
		var t = Time.get_ticks_usec()
		await frame()
		samples.append((Time.get_ticks_usec() - t) / 1000.0)
	if measure:
		samples.sort()
		print("FRAME ", label, " n=120 median_ms=", samples[60], " p95_ms=", samples[114], " max_ms=", samples[-1])
	var path = OS.get_environment("WINDHALOS_OUTPUT").path_join(label + ".png")
	var image = root.get_texture().get_image()
	if image.save_png(path) != OK:
		push_error("Could not write " + path)
		failed = true
	print("VIEW ", label, " seed=", game.code, " area=", game.area, " player=", game.pilot.position,
		" camera=", game.cam.position, " rotation=", game.cam.rotation, " fov=", game.cam.fov,
		" first=", game.pilot.first, " phase=", game.sky.phase, " weather=", game.weather,
		" quality=", game.prefs.quality, " size=", image.get_size(), " ui=", game.ui.state)

func settle():
	for i in 24:
		await frame()
	while not game.world.queue.is_empty() or not game.world.pending.is_empty():
		await frame()
	for i in 20:
		await frame()

func run():
	if not "views" in OS.get_cmdline_user_args() or OS.get_environment("WINDHALOS_OUTPUT").is_empty():
		push_error("Use ./dev capture views")
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.ui.state == "loading":
		await process_frame
	game.weather = 0
	game.sky.rain = 0
	game.sky.mist = 0
	game.ui.hide()
	for view in [
		["grove", 0, 9, -0.113, 0.0, 0.37],
		["forest", 125, -17, -0.19, -2.34, 0.49],
		["canopy", 125, -17, 0.92, -2.34, 0.49],
		["stream", 138, -21, -0.32, -1.05, 0.49],
		["spring", 142, -24, -0.38, 0.85, 0.49],
		["falls", 133, -37, -0.19, 3.0, 0.49]
	]:
		game.pose(view[1], view[2], view[3], view[4])
		phase = view[5]
		game.climate.clock.set_time(phase*24.)
		game.sky.present(game.climate,true)
		await settle()
		await capture(view[0], view[0] in ["grove", "forest", "spring"])
		if view[0] == "stream":
			game.ui.show()
			game.ui.page("journal")
			for i in 6:
				await frame()
			await capture("journal")
			game.ui.page("play")
			game.ui.hide()
	game.pose(78, -21, -0.39, -1.57)
	game.pilot.position.y = 47.0
	game.pilot.airborne = 2.0
	game.glide = true
	game.automate(KEY_F5, true)
	await frame()
	game.automate(KEY_F5, false)
	for i in 39:
		await frame()
	await capture("flight")
	if game.pilot.first or not game.glide:
		failed = true
	game.automate(KEY_F, true)
	await frame()
	game.automate(KEY_F, false)
	for i in 360:
		if game.pilot.grounded and not game.glide:
			break
		await frame()
	if not game.pilot.grounded or game.glide:
		push_error("Landing failed")
		failed = true
	else:
		print("PASS landing ", game.pilot.position)
	if not failed:
		print("VIEWS COMPLETE")
	game.shutdown()
