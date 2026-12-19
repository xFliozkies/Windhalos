extends SceneTree

var game
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1

func frames(n := 2):
	for i in n: await process_frame

func press(code: Key):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	game._input(e)
	var up := InputEventKey.new()
	up.keycode = code
	up.pressed = false
	game._input(up)

func wheel(button: int):
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	game._input(e)

func run():
	game = preload("res://main.gd").new()
	game.name = "Windhalos"
	root.add_child(game)
	while game.ui == null or game.ui.state == "loading": await process_frame
	if game.ui.state == "title": game.enter(74)
	while game.ui.state == "loading": await process_frame
	await frames(10)

	game.dev_set_time(.37)
	game.dev_set_weather(0)
	await frames(4)
	var world_phase: float = game.sky.phase
	var world_weather: int = game.weather
	var play_fov: float = game.cam.fov
	var play_pos: Vector3 = game.pilot.position
	game.save()
	var save_path: String = game.shelf + "valley-%d.dat" % game.code
	var saved_before = FileAccess.open(save_path, FileAccess.READ).get_var() if FileAccess.file_exists(save_path) else null
	check(saved_before != null, "world saved before preview")

	press(KEY_P)
	await frames(3)
	var studio = game.studio
	check(game.ui.state == "photo", "P enters photo mode")
	check(studio.camera.orbit, "first person enters photo mode in orbit")
	check(game.pilot.position == play_pos, "photo mode freezes traveler position")

	var fov_before: float = game.cam.fov
	wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await frames(2)
	check(game.cam.fov != fov_before, "wheel zooms photo lens")

	var orbit_before: bool = studio.camera.orbit
	press(KEY_O)
	check(studio.camera.orbit != orbit_before, "O toggles orbit and free view")
	press(KEY_C)
	check(not game.pilot.visible, "C hides traveler")
	press(KEY_C)
	check(game.pilot.visible, "C restores traveler")
	press(KEY_H)
	check(not studio.hud, "H hides photo HUD")
	press(KEY_H)
	check(studio.hud, "H restores photo HUD")

	# The first press opens the dial. Further presses ease the sky to each preset.
	press(KEY_T)
	check(studio.panel == "time" and studio.preview != game.climate, "T opens a private time dial")
	var expected_times := [.259, .42, .715, .02]
	for t in expected_times:
		press(KEY_T)
		for i in 20:
			await process_frame
			if is_equal_approx(game.sky.phase, t): break
		check(is_equal_approx(game.sky.phase, t), "T local preview time %.3f" % t)
		check(absf(game.dev_sky_state().phase - world_phase) < .01, "T preview does not mutate shared world phase")

	# Local V preview cycles weather without mutating shared world weather.
	for w in [0, 1, 2, 3]:
		press(KEY_V)
		await frames(2)
		check(studio.panel == "weather" and studio.preview.weather.id == game.WEATHER_PRESETS[w]
			and game.photo_preview_weather == w, "V local preview weather %d" % w)
		check(game.weather == world_weather and game.dev_sky_state().weather == world_weather, "V preview does not mutate shared world weather")
	check(game.storm.active and game.sky.storm > 0., "Thunderstorm preview activates storm")
	press(KEY_ENTER)
	check(studio.panel == "" and game.ui.state == "photo", "Enter confirms the weather wheel")

	# Backtick pointer toggle isolates mouse wheel while unlocked.
	var locked_fov: float = game.cam.fov
	press(KEY_QUOTELEFT)
	check(game.pointer_free, "backtick unlocks pointer in photo mode")
	wheel(MOUSE_BUTTON_WHEEL_UP)
	await frames(2)
	check(game.cam.fov == locked_fov, "unlocked pointer suppresses wheel zoom")
	press(KEY_QUOTELEFT)
	check(not game.pointer_free, "backtick relocks pointer in photo mode")

	# F8 dev-tool opens from Photo Mode, updates real shared state, and returns cleanly.
	var photo_cam_before: Transform3D = game.cam.transform
	var photo_fov_before: float = game.cam.fov
	press(KEY_F8)
	await frames(2)
	check(game.ui.state == "devtool" and game.ui.previous == "photo", "F8 opens Sky & Weather from photo mode")
	check(game.dev_set_weather(1) and game.weather == 1, "F8 updates shared world weather from photo mode")
	check(game.dev_trigger_shooting_star() and game.life.meteors.size() > 0, "F8 launches shooting star from photo mode")
	check(game.dev_trigger_lightning() and game.storm.flash_left > 0., "F8 launches lightning strike from photo mode")
	check(game.dev_toggle_event("rainbow", true) and game.rainbow_enabled, "F8 toggles rainbow from photo mode")
	press(KEY_F8)
	await frames(2)
	check(game.ui.state == "photo", "F8 returns cleanly to photo mode")
	check(game.cam.transform == photo_cam_before and is_equal_approx(game.cam.fov, photo_fov_before), "F8 preserves photo camera and FOV")

	# Reset shared state back to Clear/0.37 and verify local preview does not alter saves.
	game.dev_reset_sky()
	game.dev_set_time(world_phase)
	game.dev_set_weather(world_weather)
	press(KEY_T)
	press(KEY_T)
	press(KEY_V)
	press(KEY_V)
	game.save()
	if saved_before != null:
		check(FileAccess.open(save_path, FileAccess.READ).get_var() == saved_before, "photo preview does not overwrite save slot")

	press(KEY_ESCAPE)
	check(studio.panel == "" and game.ui.state == "photo", "Esc cancels the weather draft")
	press(KEY_ESCAPE)
	await frames(4)
	check(game.ui.state == "play", "Esc exits photo mode to play")
	check(is_equal_approx(game.cam.fov, play_fov), "exiting photo mode restores FOV")
	check(absf(game.sky.phase - world_phase) < .01 and game.weather == world_weather, "exiting photo mode restores shared sky state")
	check(game.pilot.first, "exiting photo mode restores first person")

	print("PHOTO failures=%d" % failed)
	await game.shutdown()
	quit(0 if failed == 0 else 1)
