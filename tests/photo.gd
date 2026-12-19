extends SceneTree

var game
var studio
var failed := 0

func _initialize():
	if not "photo" in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed+=1

func frames(count: int):
	for i in count: await RenderingServer.frame_post_draw

func press(code):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	game._input(e)

func keyboard(code: Key, ctrl := false, shift := false):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func drag(start: Vector2, finish: Vector2):
	var button := InputEventMouseButton.new()
	button.position = start
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	game._input(button)
	var motion := InputEventMouseMotion.new()
	motion.position = finish
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)
	button.position = finish
	button.pressed = false
	game._input(button)

func input_conflicts():
	await keyboard(KEY_ENTER)
	await keyboard(KEY_T)
	await keyboard(KEY_V)
	check(game.ui.chat.visible and not game.voice.open_mic,"chat owns T and V")
	await keyboard(KEY_ESCAPE)
	await keyboard(KEY_T,true)
	check(not game.voice.open_mic,"Ctrl+T leaves microphone muted")
	game.voice.open_mic = false
	await keyboard(KEY_P)
	for code in [KEY_T,KEY_V]:
		await keyboard(code,true)
		check(studio.panel=="","Ctrl+"+OS.get_keycode_string(code)+" leaves wheels closed")
		if studio.panel!="": press(KEY_ESCAPE)

	await keyboard(KEY_T)
	press(KEY_SPACE)
	var before: float = studio.preview.clock.hours()
	drag(studio.size*.5,studio.size*.5+Vector2(5,0))
	check(studio.preview.clock.hours()==before,"drag outside dial ignores clock")
	await keyboard(KEY_RIGHT,false,true)
	check(is_equal_approx(studio.preview.clock.hours(),before+1.),"Shift+Right steps an hour")
	press(KEY_ESCAPE)

	press(KEY_V)
	press(KEY_RIGHT)
	press(KEY_TAB)
	press(KEY_V)
	check(studio.panel=="weather","V returns from advanced settings")
	press(KEY_ESCAPE)
	check(studio.preview.weather.id==game.climate.weather.id,"weather draft survives advanced navigation until cancel")
	press(KEY_R)
	press(KEY_V)
	for i in 4: press(KEY_RIGHT)
	press(KEY_TAB)
	await frames(2)
	press(KEY_UP)
	press(KEY_R)
	press(KEY_LEFT)
	check(not studio.preview.weather.automatic,"reset keeps Auto weather selected when storm rows disappear")
	press(KEY_ESCAPE)
	press(KEY_R)

	press(KEY_V)
	press(KEY_TAB)
	await frames(2)
	var coverage: Vector2 = studio.tracks.coverage.get_center()*studio.ui_scale
	var fog: Vector2 = studio.tracks.fog.get_center()*studio.ui_scale
	var original_fog: float = studio.value("fog")
	drag(coverage,fog)
	check(studio.value("fog")==original_fog,"slider drag stays on its original setting")
	press(KEY_ESCAPE)

	press(KEY_F)
	await frames(2)
	var old_track: Vector2 = studio.tracks.blur.get_center()*studio.ui_scale
	press(KEY_T)
	drag(old_track,old_track)
	check(studio.panel=="time" and not studio.preview.clock.paused,"panel switch discards previous pointer regions")
	press(KEY_ESCAPE)

	press(KEY_T)
	press(KEY_SPACE)
	press(KEY_ENTER)
	press(KEY_V)
	studio.preview.weather.remaining = .001
	await frames(3)
	check(studio.preview.weather.id!="clear" and studio.weather.selected==studio.weather.PRESETS.keys().find(studio.preview.weather.id),"automatic weather updates wheel with paused clock")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(game.ui.state=="play" and not game.voice.open_mic,"shortcuts restore gameplay with voice muted")

func remap_conflicts():
	game.ui.page("pause")
	press(KEY_F2)
	press(KEY_T)
	press(KEY_V)
	press(KEY_ESCAPE)
	await keyboard(KEY_P)
	check(game.key_label(KEY_T)=="V" and game.key_label(KEY_V)=="T","wheel hints follow swapped bindings")
	await shot("swapped",2)
	await keyboard(KEY_T)
	check(studio.panel=="weather" and not game.voice.open_mic,"swapped T opens weather without voice")
	await keyboard(KEY_V)
	check(studio.panel=="time" and not game.voice.open_mic,"swapped V opens time without voice")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	game.ui.page("pause")
	press(KEY_F3)
	for code in [KEY_ENTER,KEY_KP_ENTER,KEY_F11]:
		press(KEY_F2)
		press(KEY_P)
		press(code)
		check(game.remap==KEY_P and game.prefs.bindings.is_empty(),"reserved key rejected "+OS.get_keycode_string(code))
		if game.remap>=0: press(KEY_ESCAPE)
		press(KEY_F3)
	press(KEY_F2)
	press(KEY_T)
	game.ui.page("play")
	check(game.remap==-1,"leaving pause cancels pending remap")
	await keyboard(KEY_P)
	await keyboard(KEY_T)
	check(studio.panel=="time","default T after restoring bindings")
	await keyboard(KEY_V)
	check(studio.panel=="weather","default V after restoring bindings")
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)

func shot(label: String, count := 10):
	await frames(count)
	game.get_viewport().get_texture().get_image().save_png(preload("res://output.gd").path("climate/"+label+".png"))

func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.ui.state=="loading": await process_frame
	await frames(10)
	studio = game.studio
	var fov = game.cam.fov
	game.save()
	var path = game.shelf+"valley-74.dat"
	var original = game.climate.snapshot()
	var saved = FileAccess.open(path,FileAccess.READ).get_var()
	check(saved.environment==original,"serialized climate")
	var env = game.sky.env
	press(KEY_P)
	check(game.ui.state=="photo","enter")
	press(KEY_T)
	press(KEY_RIGHT)
	check(studio.panel=="time" and studio.preview.clock.hours()!=game.climate.clock.hours(),"time preview")
	await shot("clock")
	var viewport_size = studio.size
	for dimensions in [Vector2(1280,720),Vector2(1366,768),Vector2(1600,900),Vector2(1920,1080),Vector2(2560,1440),Vector2(3840,2160),Vector2(3440,1440)]:
		studio.size=dimensions
		studio.layout()
		var screen = Rect2(Vector2.ZERO,dimensions)
		for wheel in [studio.time,studio.weather]:
			var bounds = wheel.get_transform()*Rect2(Vector2.ZERO,wheel.size)
			check(screen.encloses(bounds),wheel.name+" bounds "+str(dimensions))
		var noon: Vector2 = studio.time.get_transform()*(studio.time.CENTER+Vector2.UP*190)
		drag(noon,noon)
		check(studio.preview.clock.hour()==12,"noon after resize "+str(dimensions))
	studio.size=viewport_size
	studio.layout()
	var pointer := InputEventMouseButton.new()
	pointer.button_index=1
	pointer.pressed=true
	pointer.position=studio.time.position+studio.time.CENTER+Vector2.RIGHT*180*studio.ui_scale
	game._input(pointer)
	pointer.pressed=false
	game._input(pointer)
	check(studio.preview.clock.hour()==18,"click sunset")
	var baseline = game.cam.transform
	var e := InputEventMouseButton.new()
	e.button_index=4
	e.pressed=true
	game._input(e)
	await frames(2)
	check(game.cam.transform==baseline and game.cam.fov==65,"wheel isolates lens and camera")
	press(KEY_ESCAPE)
	check(studio.panel=="" and studio.preview.clock.seconds==original.time,"cancel time")
	press(KEY_V)
	press(KEY_RIGHT)
	check(studio.panel=="weather" and studio.preview.weather.id=="partly","weather preview")
	press(KEY_ESCAPE)
	check(studio.preview.weather.id==original.weather.id,"cancel weather")
	press(KEY_V)
	var pad := InputEventJoypadButton.new()
	pad.button_index=JOY_BUTTON_DPAD_RIGHT
	pad.pressed=true
	game._input(pad)
	check(studio.preview.weather.id=="partly","controller weather")
	for i in 3: press(KEY_RIGHT)
	await shot("weather",40)
	e.button_index=5
	game._input(e)
	check(is_equal_approx(studio.preview.weather.intensity,.95),"intensity wheel")
	press(KEY_TAB)
	await shot("advanced")
	press(KEY_ENTER)
	game.save()
	check(FileAccess.open(path,FileAccess.READ).get_var()==saved,"preview cannot overwrite slot")
	check(studio.panel=="" and not studio.busy and studio.preview.weather.id=="storm","confirm local")
	press(KEY_R)
	check(studio.preview.weather.id==original.weather.id,"reset")
	press(KEY_C)
	check(not game.pilot.visible,"traveler")
	press(KEY_C)
	press(KEY_F)
	press(KEY_RIGHT)
	await shot("camera")
	press(KEY_ESCAPE)
	press(KEY_G)
	check(studio.guides,"guides")
	press(KEY_ENTER)
	await frames(4)
	check(FileAccess.file_exists(studio.last_file),"capture")
	if FileAccess.file_exists(studio.last_file):
		DirAccess.copy_absolute(studio.last_file,preload("res://output.gd").path("climate/clean.png"))
	var first_file=studio.last_file
	press(KEY_ENTER)
	await frames(3)
	check(studio.last_file!=first_file and FileAccess.file_exists(studio.last_file),"unique PNG")
	press(KEY_H)
	check(not studio.hud,"hide HUD")
	await frames(61)
	game.cam.rotation.y=-1.35
	studio.camera.distance=7.
	for i in [6,12,18,0]:
		studio.set_hour(i)
		await shot("hour"+str(i),14)
	studio.camera.orbit=false
	var original_position = game.cam.position
	game.cam.position.y+=24
	game.cam.rotation.x=.28
	for hour in [6,12,18,0]:
		studio.set_hour(hour)
		var light = studio.preview.clock.sun_direction()
		if hour==0: light = -light
		game.cam.look_at(game.cam.position+light)
		await shot("sky"+str(hour),16)
	var events = game.sky.events
	for i in range(2,events.size()):
		var event = events[i].duplicate()
		var original_event = events[i]
		events[i] = event
		event.enabled=true
		event.every_days=1
		studio.set_hour(event.peak)
		await frames(14)
		check(game.sky.active_event==event.title,"optional "+event.title)
		if event.effect==5: await shot("aurora")
		events[i]=original_event
	game.cam.position=original_position
	game.cam.rotation=Vector3(-.113,-1.35,0.)
	studio.camera.orbit=true
	studio.set_hour(12)
	for i in range(1,8):
		studio.choose(i)
		if i==7: studio.set_hour(21)
		await shot(studio.preview.weather.id,57)
	check(not game.life.rain.emitting,"rain stops")
	press(KEY_SPACE)
	var elapsed = studio.preview.elapsed
	await frames(3)
	check(studio.preview.elapsed==elapsed,"freeze")
	press(KEY_ESCAPE)
	check(game.sky.env==env and game.cam.attributes==null and game.cam.fov==fov and game.ui.state=="play","restore")
	check(game.climate.snapshot()==original,"no live mutation")
	game.ui.page("pause")
	game.ui.index=2
	game.ui.activate()
	check(game.ui.state=="photo","pause entry")
	press(KEY_ESCAPE)
	var nodes = game.life.get_child_count()
	for i in 10:
		press(KEY_P)
		press(KEY_V)
		press(KEY_ESCAPE)
		press(KEY_ESCAPE)
	check(game.ui.state=="play" and game.life.get_child_count()==nodes and game.get_viewport().get_camera_3d()==game.cam,"repeated exit")
	await input_conflicts()
	await remap_conflicts()
	if OS.is_debug_build():
		press(KEY_F8)
		await shot("debug")
		press(KEY_ESCAPE)
		check(game.ui.state=="play","debug exit")
		for key in [KEY_T,KEY_V]:
			await keyboard(KEY_F8)
			await keyboard(key)
			var expected := "time" if key==KEY_T else "weather"
			check(studio.panel==expected and studio.preview!=game.climate,"F8 switches to private "+expected)
			await keyboard(KEY_ESCAPE)
			if game.ui.state=="photo": await keyboard(KEY_ESCAPE)
	print("PHOTO failures=",failed)
	game.shutdown()
