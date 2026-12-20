extends Control

const TimeWheel = preload("time_wheel.gd")
const WeatherWheel = preload("weather_wheel.gd")
const Camera = preload("camera.gd")
const Climate = preload("../../sky/climate.gd")
const EMBLEM = preload("icons/emblem.svg")
const FOLDER := "user://screenshots/"
const WEATHER := {
	"intensity":["Intensity",0,1,.05,1],
	"coverage":["Cloud cover",0,1,.01,.3],
	"fog":["Fog density",0,1,.01,0],
	"wind":["Wind speed",0,2,.05,.6],
	"direction":["Wind angle",-180,180,5,0],
	"rain":["Rain density",0,1,.01,0],
	"lightning":["Flashes / min",0,6,.25,0],
	"particles":["Particles",0,1,.05,1],
	"wetness":["Wet surface",0,1,.05,0],
	"automatic":["Auto weather",0,1,1,0]
}
const DEBUG := {
	"hours":["Hour",0,23.99,.25,6],
	"day":["Day",1,9999,1,1],
	"scale":["Time scale",0,1800,12,48],
	"paused":["Pause time",0,1,1,0],
	"preset":["Weather",0,7,1,0]
}
const SHORTCUTS := {"photo_time":KEY_T,"photo_weather":KEY_V,"photo_focus":KEY_F,"photo_bloom":KEY_B,
	"photo_hud":KEY_H,"photo_guides":KEY_G,"photo_orbit":KEY_O,"photo_traveler":KEY_C,
	"photo_freeze":KEY_SPACE,"photo_reset":KEY_R,"photo_capture":KEY_ENTER,"photo_exit":KEY_ESCAPE}

var game
var camera := Camera.new()
var preview
var time := TimeWheel.new()
var weather := WeatherWheel.new()
var panel := ""
var backup := {}
var overrides := {}
var guides := false
var hud := true
var busy := false
var drag_target := ""
var cursor := false
var selected_setting := ""
var buttons := {}
var tracks := {}
var hot := ""
var notice := ""
var lifetime := 0.
var last_file := ""
var ui_scale := 1.
var displayed_hour := 0.0
var transition: Tween
var debug := false
var time_preset := -1
var last_minute := -1
var last_weather := ""
var ink: Color
var gold: Color
var sea: Color
var paper: Color

func _ready():
	for action in SHORTCUTS:
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		var e := InputEventKey.new()
		e.keycode = SHORTCUTS[action]
		InputMap.action_add_event(action,e)
	ink = get_theme_color("ink","Photo")
	gold = get_theme_color("gold","Photo")
	sea = get_theme_color("accent","Photo")
	paper = get_theme_color("paper","Photo")
	add_child(time)
	add_child(weather)
	time.name = "TimeWheel"
	weather.name = "WeatherWheel"
	resized.connect(layout)

func clear_targets():
	buttons.clear()
	tracks.clear()
	drag_target = ""
	hot = ""

func layout():
	clear_targets()
	ui_scale = minf(size.x/1500.,size.y/860.)*(1. if game and game.prefs.large else .94)
	for dial in [time,weather]:
		dial.scale = Vector2.ONE*ui_scale
		dial.position = Vector2(305*ui_scale if dial==time else size.x-305*ui_scale,size.y*.5-42*ui_scale)-dial.CENTER
	queue_redraw()

func enter(owner_game, developer := false):
	game = owner_game
	debug = developer
	if debug: preview = game.climate
	else: start_preview()
	displayed_hour = preview.clock.hours()
	camera.enter(game)
	game.ui.page("photo")
	panel = ""
	hud = true
	cursor = false
	guides = false
	lifetime = 0.
	last_minute = -1
	time_preset = -1
	overrides = {}
	show()
	layout()
	open("debug" if debug else "")

func leave(force := false):
	if busy and not force: return
	busy = false
	hide()
	camera.leave()
	game.photo_preview_phase = -1.
	game.photo_preview_weather = -2
	game.storm.active = game.weather==3
	game.present_sky(game.climate)
	preview = null
	debug = false
	backup.clear()

func mouse():
	game.pointer_free = cursor
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if cursor or panel!="" or game.testing else Input.MOUSE_MODE_CAPTURED

func start_preview():
	debug = false
	preview = Climate.new(game.code)
	preview.restore(game.climate.snapshot())
	game.bind_climate(preview)
	overrides = {}

func open(next: String):
	if debug and next!="debug":
		if next=="":
			leave()
			return
		start_preview()
	if next == panel and panel!="": next = ""
	# The wheel and its detailed settings edit one cancellable draft.
	var same_draft := panel in ["weather","advanced"] and next in ["weather","advanced"]
	if next != "" and not same_draft:
		backup = {"climate":preview.snapshot(),"values":camera.values.duplicate(),"overrides":overrides.duplicate(),"frozen":preview.frozen}
		hud = true
	panel = next
	clear_targets()
	selected_setting = ""
	mouse()
	refresh()
	if transition: transition.kill()
	for dial in [time,weather]:
		dial.modulate.a = 1.
		if dial.visible and dial.motion:
			dial.modulate.a = 0.
			transition = create_tween()
			transition.tween_property(dial,"modulate:a",1.,.25).set_trans(Tween.TRANS_SINE)

func cancel():
	if panel == "":
		leave()
		return
	if panel in ["time","weather","advanced"]:
		preview.restore(backup.climate)
		preview.frozen = backup.frozen
		overrides = backup.overrides
	elif panel=="camera":
		camera.values = backup.values
	open("")

func reset():
	if debug:
		preview.restore(backup.climate)
		overrides = {}
	elif panel == "time":
		preview.clock.seconds = game.climate.clock.seconds
		preview.clock.paused = game.climate.clock.paused
	elif panel in ["weather","advanced"]:
		preview.restore_weather(game.climate.snapshot())
		overrides = {}
	elif panel == "camera":
		for key in Camera.OPTIONS: camera.values[key] = float(Camera.OPTIONS[key][4])
	elif panel == "":
		preview.restore(game.climate.snapshot())
		preview.frozen = false
		overrides = {}
		camera.reset()
		guides = false
	refresh()

func refresh():
	if last_weather != preview.weather.id:
		last_weather = preview.weather.id
		if panel=="advanced": clear_targets()
	if panel in ["advanced","camera","debug"]:
		var items := options()
		if not items.has(selected_setting): selected_setting = items.keys()[0]
	time.visible = hud and panel=="time" and not busy
	weather.visible = hud and panel=="weather" and not busy
	time.motion = not game.prefs.still
	weather.motion = time.motion
	if time.visible:
		time.original = game.climate.clock.hours()
		time.selected = preview.clock.hours()
		time.phase = preview.clock.phase()
		time.aim(time.angle(time.selected))
	if weather.visible:
		weather.selected = preview.weather.PRESETS.keys().find(preview.weather.id)
		weather.intensity = preview.weather.intensity
		weather.aim(weather.selected*weather.SLICE-PI/2.)
	queue_redraw()

func update(dt: float):
	if not debug:
		if preview.frozen: preview.weather.interpolate(dt)
		else: preview.tick(dt)
	var difference := wrapf(float(preview.clock.hours())-displayed_hour,-12.,12.)
	if game.prefs.still or absf(difference)<.04 or preview.frozen:
		displayed_hour = preview.clock.hours()
	else:
		displayed_hour = fposmod(displayed_hour+difference*(1.-exp(-dt*24.)),24.)
	camera.update(minf(dt,.05),panel=="" and not cursor and not game.ui.meadow.visible)
	$Frame.material.set_shader_parameter("vignette",camera.values.vignette)
	$Frame.material.set_shader_parameter("bars",camera.values.bars)
	$Frame.visible = camera.values.vignette>0 or camera.values.bars>0
	if lifetime>0:
		lifetime -= dt
		if lifetime<=0: queue_redraw()
	var minute: int = int(preview.clock.hours()*60)
	var weather_changed: bool = preview.weather.id!=last_weather
	if weather_changed: overrides = {}
	if minute!=last_minute or weather_changed or panel=="debug":
		last_minute = minute
		refresh()

func choose(index: int):
	var w = preview.weather
	var id = w.PRESETS.keys()[posmod(index,8)]
	w.automatic = false
	w.force(id,1.)
	overrides = {}
	refresh()

func set_hour(hour: float):
	preview.clock.set_time(hour)
	if not debug: preview.clock.paused = true
	refresh()

func options() -> Dictionary:
	if panel=="camera": return Camera.OPTIONS
	if panel=="debug":
		var items := DEBUG.duplicate()
		items.merge(WEATHER)
		return items
	var items := WEATHER.duplicate()
	var preset = preview.weather.PRESETS[preview.weather.id]
	if preset.rain==0: items.erase("rain")
	if preset.lightning==0: items.erase("lightning")
	return items

func value(key: String) -> float:
	if panel=="camera": return camera.values[key]
	var w = preview.weather
	match key:
		"intensity": return w.intensity
		"automatic": return float(w.automatic)
		"hours": return preview.clock.hours()
		"day": return preview.clock.day()
		"paused": return float(preview.clock.paused)
		"scale": return preview.clock.scale
		"preset": return w.PRESETS.keys().find(w.id)
	return w.target[key]

func change(key: String, n: float):
	var spec = options()[key]
	n = clampf(snappedf(n,spec[3]),spec[1],spec[2])
	var w = preview.weather
	var clock = preview.clock
	if panel=="camera":
		camera.values[key] = n
	else:
		match key:
			"hours": set_hour(n)
			"day": clock.seconds += (n-clock.day())*86400.
			"scale": clock.scale = n
			"paused": clock.paused = bool(n)
			"preset": choose(int(n))
			"automatic": w.automatic = bool(n)
			"intensity": w.adjust(n,overrides)
			_:
				overrides[key] = n
				w.adjust(w.intensity,overrides)
				if key=="wetness": w.wet = n
	refresh()

func step_by(amount: int, shift := false, wheel := false):
	match panel:
		"time": set_hour(preview.clock.hours()+amount*(1. if shift else time.step_minutes/60.))
		"weather":
			if wheel: change("intensity",preview.weather.intensity+.05*amount)
			else: choose(int(weather.selected)+amount)
		"": camera.values.fov = clampf(camera.values.fov-amount*3,15,100)
		_:
			change(selected_setting,value(selected_setting)+amount*options()[selected_setting][3]*(5 if shift else 1))

func handle(e: InputEvent):
	if busy: return
	if e is InputEventMouseMotion:
		if panel=="" and not cursor and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			camera.rotate(e.relative)
		else: pointer(e.position,false)
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if e.index!=0: return
		if e is InputEventScreenTouch and not e.pressed: drag_target = ""
		else: pointer(e.position,e is InputEventScreenTouch)
		return
	if e is InputEventMouseButton:
		if e.button_index==1:
			if not e.pressed: drag_target = ""
			elif panel!="" or cursor or game.testing: pointer(e.position,true)
		elif e.pressed and e.button_index in [4,5] and (not cursor or panel!=""):
			step_by(1 if e.button_index==4 else -1,e.shift_pressed,true)
		elif e.pressed and e.button_index==2 and panel=="":
			cursor = not cursor
			mouse()
		return
	var key := 0
	var shift := false
	if e is InputEventJoypadButton and e.pressed:
		key = {JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_T,JOY_BUTTON_Y:KEY_V,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,
			JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_LEFT_SHOULDER:KEY_F,JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB}.get(e.button_index,0)
	elif e is InputEventKey and e.pressed:
		key = e.keycode
		shift = e.shift_pressed
		if e.echo and key not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: return
		for action in SHORTCUTS:
			if e.is_action(action): key = SHORTCUTS[action]
	else: return
	match key:
		KEY_ESCAPE: cancel()
		KEY_P: leave()
		KEY_F8:
			if debug: leave()
		KEY_ENTER,KEY_KP_ENTER:
			if panel!="": open("")
			else: capture()
		KEY_T:
			if panel!="time":
				open("time")
			else:
				time_preset = posmod(time_preset+1,4)
				set_hour([.259,.42,.715,.02][time_preset]*24.)
		KEY_V:
			if panel=="advanced":
				open("weather")
			else:
				if panel!="weather":
					open("weather")
				else:
					var index = game.WEATHER_PRESETS.find(preview.weather.id)
					var next = game.WEATHER_PRESETS[posmod(index+1,game.WEATHER_PRESETS.size())]
					choose(preview.weather.PRESETS.keys().find(next))
				game.photo_preview_weather = game.WEATHER_PRESETS.find(preview.weather.id)
				game.storm.active = preview.weather.id=="storm"
				var label = preview.weather.PRESETS[preview.weather.id].title
				if game.photo_preview_weather>=0: label = game.dev_weather_name(game.photo_preview_weather)
				game.ui.say("Photo: "+label)
		KEY_QUOTELEFT:
			if panel=="":
				cursor = not cursor
				mouse()
				game.ui.say("Pointer unlocked" if cursor else "Pointer locked",1.8)
		KEY_TAB:
			if panel in ["weather","advanced"]:
				open("advanced" if panel=="weather" else "weather")
			elif panel=="":
				cursor = not cursor
				mouse()
		KEY_F,KEY_B:
			if panel!="camera": open("camera")
			selected_setting = "blur" if key==KEY_F else "glow"
			queue_redraw()
		KEY_SPACE:
			if debug: preview.clock.paused = not preview.clock.paused
			elif panel=="time": preview.clock.paused = not preview.clock.paused
			else: preview.frozen = not preview.frozen
			refresh()
		KEY_R: reset()
		KEY_LEFT,KEY_RIGHT: step_by(1 if key==KEY_RIGHT else -1,shift)
		KEY_UP,KEY_DOWN:
			var amount := 1 if key==KEY_DOWN else -1
			if panel in ["advanced","camera","debug"]:
				var keys := options().keys()
				selected_setting = keys[posmod(keys.find(selected_setting)+amount,keys.size())]
				queue_redraw()
			elif panel!="": step_by(amount,shift)
		_:
			if panel!="": return
			match key:
				KEY_H:
					hud = not hud
					refresh()
				KEY_G:
					guides = not guides
					queue_redraw()
				KEY_C: game.pilot.visible = not game.pilot.visible
				KEY_O:
					camera.orbit = not camera.orbit
					camera.distance = clampf(game.cam.position.distance_to(camera.target),1.1,28.)
					queue_redraw()

func slide(key: String, x: float):
	var track: Rect2 = tracks[key]
	var spec = options()[key]
	change(key,lerpf(spec[1],spec[2],clampf((x-track.position.x)/track.size.x,0,1)))

func pointer(pos: Vector2, pressed: bool):
	if not hud: return
	var local := pos/ui_scale
	if pressed: drag_target = ""
	elif tracks.has(drag_target):
		slide(drag_target,local.x)
		return
	var old := hot
	hot = ""
	for key in buttons:
		if buttons[key].has_point(local):
			hot = key
			if pressed: activate(key)
			if hot!=old: queue_redraw()
			return
	if hot!=old: queue_redraw()
	for key in tracks:
		var track: Rect2 = tracks[key]
		if track.has_point(local):
			selected_setting = key
			if pressed:
				drag_target = key
				slide(key,local.x)
			queue_redraw()
			return
	if panel not in ["time","weather"]: return
	var dial = time if panel=="time" else weather
	var offset: Vector2 = (pos-dial.position-dial.CENTER)/ui_scale
	var inside := offset.length()>112 and offset.length()<239
	if panel=="time":
		if pressed and inside: drag_target = "time"
		if drag_target=="time" and offset.length()>32: set_hour(time.pick(offset))
	else:
		var index := weather.pick(offset) if inside else -1
		if index!=weather.hovered:
			weather.hovered = index
			weather.queue_redraw()
		if index>=0 and pressed: choose(index)

func activate(key: String):
	match key:
		"Reset": reset()
		"Close": leave()
		"Cancel": cancel()
		"Confirm": open("")
		"Camera": open("camera")
		"Capture": capture()
		"Time": open("time")
		"Weather": open("weather")
		"Advanced","Wheel": open("advanced" if panel=="weather" else "weather")
		"Freeze","Resume":
			preview.clock.paused = not preview.clock.paused
			refresh()
		"Folder": OS.shell_open(ProjectSettings.globalize_path(last_file.get_base_dir()))
		"Fast": preview.clock.scale = 1800.
		"Normal": preview.clock.scale = 86400./preview.clock.profile.day_seconds
		_:
			if key.begins_with("at"): set_hour(float(key.substr(2)))
			if key.begins_with("reset_"):
				var field := key.trim_prefix("reset_")
				change(field,options()[field][4])

func capture():
	if busy or panel!="": return
	busy = true
	refresh()
	await RenderingServer.frame_post_draw
	if not busy or not visible: return
	var image := get_viewport().get_texture().get_image()
	var folders := [FOLDER]
	if not game.testing: folders.push_front(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES))
	var filename := "Windhalos_"+Time.get_datetime_string_from_system().replace("T","_").replace(":","-")
	var result := ERR_CANT_CREATE
	var path := ""
	for folder in folders:
		if not image or folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder)!=OK: continue
		var stem: String = folder.path_join(filename)
		path = stem+".png"
		var i := 1
		while FileAccess.file_exists(path):
			path = stem+"_"+str(i)+".png"
			i += 1
		result = image.save_png(path)
		if result==OK: break
	busy = false
	last_file = path if result==OK else ""
	notice = "Photograph saved" if result==OK else "Could not save • "+error_string(result)
	lifetime = 2.
	refresh()

func text_at(s: String, x: float, y: float, width: float, height: int, color: Color, title := false):
	draw_string(TimeWheel.TITLE if title else get_theme_default_font(),Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER,width,height,color)

func plate(rect: Rect2, color: Color, border: Color):
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	draw_style_box(style,rect)

func button(key: String, x: float, y: float, width: float, label := "", primary := false):
	var rect := Rect2(x,y,width,44)
	buttons[key] = rect
	plate(rect,Color("24515a") if hot==key or primary else ink,sea if hot==key or primary else Color("e8cf9280"))
	text_at(key if label=="" else label,x,y+29,width,17,sea if primary else paper)

func _draw():
	buttons.clear()
	tracks.clear()
	if not preview or busy: return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*ui_scale)
	var extent := size/ui_scale
	var mid := extent.x*.5
	var bottom := extent.y-74.
	if lifetime>0:
		plate(Rect2(mid-200,bottom-68,400,48),ink,sea)
		text_at(notice,mid-200,bottom-37,400,18,paper)
	if not hud: return
	if guides:
		for i in [1.,2.]:
			var coord: Vector2 = extent*i/3.
			draw_line(Vector2(coord.x,0),Vector2(coord.x,extent.y),Color("ffffff80"),1.5)
			draw_line(Vector2(0,coord.y),Vector2(extent.x,coord.y),Color("ffffff80"),1.5)
	plate(Rect2(32,25,300,74),ink,Color("e8cf9266"))
	draw_texture_rect(EMBLEM,Rect2(48,36,52,52),false,gold)
	text_at("LIVE CLIMATE" if debug else "PHOTO MODE",101,58,207,23,gold,true)
	text_at(game.area,101,83,207,16,paper)
	var preset = preview.weather.PRESETS[preview.weather.id]
	button("Time",mid-190,35,120,TimeWheel.display(preview.clock.hours())+("  II" if preview.frozen or preview.clock.paused else ""))
	button("Weather",mid-60,35,250,"       "+preset.title)
	draw_texture_rect(preset.icon,Rect2(mid-40,41,32,32),false,gold)
	button("Reset",extent.x-351,35,94)
	button("Camera",extent.x-246,35,106)
	button("Close",extent.x-129,35,94)
	var hint := "%s   %s     Move   WASD / QE     Lens   Wheel     Time   %s     Weather   %s     Guides   %s     HUD   %s     Cursor   %s"%[
		"Orbit" if camera.orbit else "Free",game.key_label(KEY_O),game.key_label(KEY_T),game.key_label(KEY_V),
		game.key_label(KEY_G),game.key_label(KEY_H),game.key_label(KEY_TAB)]
	hint += "     Grass   Shift+"+game.key_label(KEY_G)
	if game.can_use_devtool(): hint += "     F8   Sky"
	if panel in ["time","weather"]:
		var x := 305. if panel=="time" else extent.x-305.
		var y := extent.y*.5+215.
		plate(Rect2(x-134,y-532,268,37),ink,Color("e8cf9266"))
		text_at("CELESTIAL CLOCK" if panel=="time" else "WEATHER",x-195,y-505,390,20,gold,true)
		if panel=="time":
			button("Resume" if preview.clock.paused else "Freeze",x-95,y,190)
			hint = "Drag the dial     Arrows   15 min     Shift   1 hour     %s   Freeze time     Enter   Confirm     Esc   Cancel"%game.key_label(KEY_SPACE)
		else:
			button("Advanced",x-95,y,190,"Advanced    "+game.key_label(KEY_TAB))
			hint = "Arrows   Weather     Wheel   Intensity     %s   Adjust     %s   Reset     Enter   Confirm     Esc   Cancel"%[game.key_label(KEY_TAB),game.key_label(KEY_R)]
		button("Cancel",x-168,y+56,154)
		button("Confirm",x+8,y+56,160,"",true)
	elif panel!="":
		settings(extent)
		hint = "Up / Down   Select     Left / Right   Adjust     Shift   Fast     Enter   Confirm     Esc   Back"
		if debug: hint = "Live changes     %s   Preview time     %s   Preview weather     %s   Reset     Esc   Exit"%[game.key_label(KEY_T),game.key_label(KEY_V),game.key_label(KEY_R)]
	else:
		button("Capture",extent.x-236,bottom,201,"Capture    Enter",true)
		if last_file!="": button("Folder",34,bottom,114)
	plate(Rect2(mid-525,bottom,1050,44),ink,Color("e8cf9255"))
	text_at(hint,mid-520,bottom+29,1040,17,paper)

func settings(extent: Vector2):
	var left := extent.x-540.
	var top := extent.y*.5-321.
	var spec := options()
	plate(Rect2(left,top,506,646),ink,gold)
	text_at({"camera":"Camera & lens","advanced":"Atmosphere","debug":"Climate lab"}[panel],left,top+41,506,24,gold,true)
	var y := top+76.
	for key in spec:
		var item = spec[key]
		var n := value(key)
		var col := sea if selected_setting==key else paper
		if selected_setting==key: draw_rect(Rect2(left+10,y-16,486,32),Color("73e3d521"))
		draw_string(get_theme_default_font(),Vector2(left+21,y+6),item[0],HORIZONTAL_ALIGNMENT_LEFT,152,17,col)
		var track := Rect2(left+182,y-16,172,32)
		tracks[key] = track
		var start := Vector2(left+182,y)
		var end := start+Vector2.RIGHT*172
		var point := start.lerp(end,inverse_lerp(item[1],item[2],n))
		draw_line(start,end,Color("78889e"),3)
		draw_line(start,point,col,3)
		draw_circle(point,6,col)
		var label := "%.2f"%n if item[3]<1 else str(roundi(n))
		if item[2]==1 and item[3]==1: label = "On" if n else "Off"
		text_at(label,left+366,y+6,75,16,col)
		if panel=="camera":
			buttons["reset_"+key] = Rect2(left+444,y-16,46,32)
			text_at("Reset",left+444,y+5,46,13,gold)
		y+=32. if debug else 33.
	if debug:
		for i in 4: button("at"+str(i*6),left+14+78*i,y,72,"%02d h"%(i*6))
		button("Fast",left+328,y,67)
		button("Normal",left+399,y,92)
		var fps := Engine.get_frames_per_second()
		text_at("%d FPS   %.1f ms   Q%d   %d%%   %s   %d drops"%[fps,1000./maxf(1.,fps),game.sky.quality,preview.weather.progress*100,game.sky.active_event,game.life.rain.amount*game.life.rain.amount_ratio],left,y+72,506,15,sea)
	else:
		if panel=="advanced": button("Wheel",left+23,top+576,134)
		button("Cancel",left+169,top+576,142)
		button("Confirm",left+324,top+576,158,"",true)
