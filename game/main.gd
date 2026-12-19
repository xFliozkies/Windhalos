extends Node3D
const Stream=preload("world/stream.gd")
const Garden=preload("world/garden.gd")
const Studio=preload("gallery.gd")
const UI=preload("ui/folio.gd")
const Surface=preload("sky/heavens.gd")
const Life=preload("sky/life.gd")
const Score=preload("sound/music.gd")
var lan=preload("network/lan.gd").new()
var catalog=preload("catalog.gd").new()
var args=OS.get_cmdline_user_args()
var world
var sky
var life
var shelter
var ui
var music
var voice=preload("sound/voice.gd").new()
var cam=Camera3D.new()
var proof=preload("field/proof.gd").new()
var work
var remap=-1
var pilot=preload("traveler/pilot.gd").new()
var vel=Vector3.ZERO
var grounded=true
var glide=false
var testing=false
var filming=false
var benchmark=false
var code=74
var prefs={"bindings":{},"quality":2,"fov":63,"sense":9,"invert":false,"sound":70,"music":45,"still":false,"flashes":false,"large":false,"mix":{"wind":100,"rain":100,"thunder":100,"water":100,"birds":100,"insects":100}}
var record={}
var nearest=Vector3.INF
var area="Sunlake Grove"
var damp=0.
var last_saved=0.
const DEV_TIME_PRESETS={"Dawn":.255,"Morning":.37,"Noon":.50,"Golden":.68,"Dusk":.735,"Night":.02}
const DEV_TIME_SPEEDS=[0.,1.,6.,20.]
var climate_clock=0.
var weather=-1
var time_speed=1.
var lan_clock_running=true
var aurora_enabled=false
var rainbow_enabled=false
var rainbow_natural_timer=0.
var rainbow_rain_peak=0.
var rainbow_had_thunder=false
var sky_world_phase=.37
var photo_preview_phase=-1.
var photo_preview_weather=-2
const WEATHER_NAMES=["Clear","Rain","Mist","Thunderstorm"]
var storm
var lights={}
var marker_dirty=true
var photo_orbit=false
var photo_distance=4.
var photo_fov=63.
var photo_pose
var photo_time=-1
var photo_t_hold=0.
var pointer_free=false
var wind=0.
var shelf="user://Living/"
var title_after_load=true
var bob=0.
var bird_center=Vector3.ZERO
var step=Vector2.ZERO
var warm=0
var frames=0

func _ready():
	lan.game=self
	add_child(lan)
	# Standalone showroom runs return early and still need both nodes freed.
	voice.session=lan
	voice.sky_state_received.connect(_on_voice_sky_state)
	voice.sky_event_received.connect(_on_voice_sky_event)
	voice.peer_joined.connect(_on_voice_peer_joined)
	add_child(voice)
	get_tree().auto_accept_quit=false
	testing=not args.is_empty()
	if testing:shelf="user://qa-II/"
	DirAccess.make_dir_recursive_absolute(shelf)
	if not testing:
		for filename in DirAccess.get_files_at("user://"):
			if filename=="options.dat" or (filename.begins_with("valley-") and filename.ends_with(".dat")):
				if not FileAccess.file_exists(shelf+filename):
					DirAccess.copy_absolute("user://"+filename,shelf+filename)
	if "plates" in args or "gallery" in args:
		pilot.model.rig.free()
		pilot.model.hand.free()
		pilot.model.free()
		pilot.free()
		cam.free()
		showroom()
		return
	if FileAccess.file_exists(shelf+"options.dat"):
		var options=FileAccess.open(shelf+"options.dat",FileAccess.READ).get_var()
		if options is Dictionary:
			prefs.merge(options.prefs,true)
			code=options.code
	pilot.game=self
	add_child(pilot)
	add_child(cam)
	cam.far=1650.
	cam.near=.06
	sky=Surface.new()
	add_child(sky)
	storm=preload("sky/storm.gd").new()
	add_child(storm)
	life=Life.new()
	add_child(life)
	music=Score.new()
	add_child(music)
	var layer=CanvasLayer.new()
	add_child(layer)
	ui=UI.new()
	ui.game=self
	layer.add_child(ui)
	if "audit" in args:
		enter(74,false,true)
		audit()
	elif "shoot" in args or "garden" in args:
		enter(74,true)
	elif testing:
		prefs.quality=2
		if "cinema" in args:prefs.quality=4
		if "low" in args:prefs.quality=0
		if "ultra" in args:prefs.quality=3
		if "medium" in args:prefs.quality=1
		enter(142 if "alt" in args else 74,false,"menu" in args)
	else:enter(code,false,true)
	if "shoot" in args:shoot()
	if "survey" in args:survey()
	if "emerald" in args:emerald_walk()
	for test in ["soar","orchid","outing","profile","proof","rocks","journey","safety"]:
		if test in args:proof.run(self,test)
	if "flight" in args or "reload" in args or "check" in args or "movie" in args or "menu" in args or "stress" in args:run_check()

func has_save():return FileAccess.file_exists(shelf+"valley-%d.dat"%code)
func saves():
	var files=[]
	for f in DirAccess.get_files_at(shelf):
		if f.begins_with("valley-") and f.ends_with(".dat"):files.append(f.get_basename().trim_prefix("valley-"))
	files.sort()
	return files.slice(0,6)
func mx():return pilot.position.x if benchmark else world.map_x(pilot.position)
func mz():return pilot.position.z if benchmark else world.map_z(pilot.position)
func save():
	if lan.visiting or title_after_load or benchmark or not world or ui.state in ["loading","photo"]:return
	record.location=[mx(),mz(),cam.rotation.x,cam.rotation.y]
	record.time=sky_world_phase if photo_preview_phase>=0. else sky.phase
	record.altitude=pilot.position.y
	record.flying=glide
	record.momentum=pilot.velocity
	var file=FileAccess.open(shelf+"valley-%d.tmp"%code,FileAccess.WRITE)
	if not file:return
	file.store_var(record)
	file.flush()
	file.close()
	DirAccess.rename_absolute(shelf+"valley-%d.tmp"%code,shelf+"valley-%d.dat"%code)
	last_saved=0.

func apply_prefs():
	var q=prefs.quality
	sky.quality=q
	sky.env.ssao_enabled=q>=1
	sky.env.glow_enabled=q>=1
	sky.sun.directional_shadow_max_distance=[68,91,124,154,183][q]
	sky.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q<2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	get_viewport().scaling_3d_scale=[.63,.81,1.,1.,1.16][q]
	get_viewport().use_taa=true
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,4096,4096,6144][q],true)
	sky.refresh()
	cam.fov=prefs.fov
	music.volume=prefs.sound*.01
	music.theme=prefs.music*.01
	if not testing:
		var selected_seed=ui.lan_seed if lan.visiting or lan.joining else code
		FileAccess.open(shelf+"options.dat",FileAccess.WRITE).store_var({"code":selected_seed,"prefs":prefs})

func enter(s,bench=false,menu=false,visit={}):
	# Resolve the generator before dismantling the current scene. Never
	# reinterpret an unsupported slot as a fresh world.
	var saved=visit
	if visit.is_empty() and !bench and !menu and (!testing or "reload" in args):
		var path=shelf+"valley-%d.dat"%s
		if FileAccess.file_exists(path):
			var file=FileAccess.open(path,FileAccess.READ)
			var data=file.get_var() if file else null
			if !(data is Dictionary) or data.get("version") not in [1,2] or data.get("generator","atlas") not in ["atlas",Stream.Highlands.GENERATOR]:
				ui.say("Unable to open this world version")
				return
			saved=data
	voice.leave()
	if world:
		remove_child(world)
		world.free()
	for l in lights.values():l.queue_free()
	lights.clear()
	benchmark=bench
	if not bench:code=s
	title_after_load=menu
	record={"version":1,"generation":1,"time":.37,"location":[0.,9.,-.113,0.],"bells":[],"pins":[],"areas":["Sunlake Grove"]}
	if !saved.is_empty():
		record=saved
	elif !bench and !menu and !testing:
		record.generator=Stream.Highlands.GENERATOR
	var mountains=record.get("generator","atlas")==Stream.Highlands.GENERATOR
	cam.far=95000. if mountains else 1650.
	sky.mountains=mountains
	catalog.sources.Stone.stone.set_shader_parameter("snow_band",Vector2(2664,3024) if mountains else Vector2(58,72))
	record.version=2
	record.merge({"changes":{},"elapsed":0.})
	pilot.first=true
	pilot.visible=not menu and not filming
	ui.life=0.
	ui.page("loading")
	ui.show_hud=true
	sky.phase=record.time
	sky_world_phase=sky.phase
	photo_preview_phase=-1.
	photo_preview_weather=-2
	weather=-1
	time_speed=1.
	lan_clock_running=true
	aurora_enabled=false
	rainbow_enabled=false
	rainbow_natural_timer=0.
	rainbow_rain_peak=0.
	rainbow_had_thunder=false
	if storm:storm.clear(sky)
	sky.rain=0
	sky.mist=0
	sky.storm=0.
	sky.aurora=0.
	sky.rainbow=0.
	if life:
		life.meteor_shower=false
		life.firefly_surge=false
		life.clear_meteors()
	if visit.has("sky_state") and visit.sky_state is Dictionary:
		apply_lan_sky_state(visit.sky_state)
	record.erase("sky_state")
	apply_prefs()
	world=Garden.new() if bench else Stream.new()
	bird_center=Vector3.ZERO
	var start=record.location
	if not bench:
		world.field=Stream.Highlands.new(code) if mountains else Stream.Atlas.new(74 if menu else code,record.get("generation",0))
		world.anchor=Vector2i(roundi(start[0]/48.),roundi(start[1]/48.))
		world.quality=prefs.quality
		world.changes=record.changes
		world.pins=record.pins
		world.elapsed=record.elapsed
	world.lib=catalog
	catalog.sources.Stone.meadow.set_shader_parameter("origin_offset",Vector2.ZERO if bench else Vector2(world.anchor)*48.)
	add_child(world)
	shelter=preload("sky/shelter.gd").new()
	if work:work.free()
	work=preload("field/work.gd").new()
	add_child(work)
	work.setup(self,saved.is_empty() and not bench and not menu)
	pose(start[0],start[1],start[2],start[3])
	if record.has("altitude"):pilot.position.y=maxf(pilot.position.y,record.altitude)
	vel=Vector3.ZERO
	glide=record.get("flying",false)
	if glide:
		pilot.airborne=1.
		pilot.model.spread=1.
		pilot.model.air=1.
		pilot.velocity=record.momentum
		vel=pilot.velocity
	marker_dirty=true
	last_saved=0.
	frames=0
	nearest=Vector3.INF
	if menu:
		cam.rotation.y=.175
		cam.rotation.x=-.071
		cam.fov=56.
func can_host_lan():
	return world and not title_after_load and not benchmark and not lan.visiting

func is_devtool_host() -> bool:
	return world != null and not lan.visiting and not benchmark and not title_after_load

func can_use_devtool() -> bool:
	return is_devtool_host() or (world != null and lan.visiting and lan.dev_granted and not benchmark and not title_after_load)

func _world_weather_values(phase: float, w: int) -> Vector3:
	if w<0:
		var ch=sin(phase*TAU*4.+.37)+.26*sin(phase*TAU*11.)
		return Vector3(smoothstep(.61,1.,ch),smoothstep(.66,1.1,-ch),0.)
	return Vector3(float(w==1 or w==3),1. if w==2 else (.45 if w==3 else 0.),float(w==3))

func dev_sky_state() -> Dictionary:
	var real_phase=sky_world_phase if photo_preview_phase>=0. else (sky.phase if sky else .37)
	var r=sky.rain if sky else 0.
	var m=sky.mist if sky else 0.
	var st=sky.storm if sky else 0.
	if photo_preview_phase>=0. or photo_preview_weather>=-1:
		var wv=_world_weather_values(real_phase,weather)
		r=wv.x
		m=wv.y
		st=wv.z
	return {
		"phase": real_phase,
		"time_speed": time_speed,
		"clock_running": ui != null and ui.state in ["play", "devtool", "devtool_guests"],
		"weather": weather,
		"rain": r,
		"mist": m,
		"storm": st,
		"aurora": aurora_enabled,
		"rainbow": rainbow_enabled or rainbow_natural_timer>0.,
		"meteor_shower": life.meteor_shower if life else false,
		"firefly_surge": life.firefly_surge if life else false
	}

func apply_lan_sky_state(state: Dictionary):
	if not sky:return
	if state.has("clock_running") and state.clock_running is bool:
		lan_clock_running=state.clock_running
	var in_photo=ui != null and ui.state=="photo"
	var p=state.get("phase")
	if (p is float or p is int) and is_finite(float(p)):
		sky_world_phase=fposmod(float(p),1.)
		if not in_photo:sky.phase=sky_world_phase
	var sp=state.get("time_speed")
	if (sp is float or sp is int) and is_finite(float(sp)):time_speed=clampf(float(sp),0.,20.)
	var old_weather=weather
	var w=state.get("weather")
	if (w is int or (w is float and is_finite(w))) and int(w) in [-1,0,1,2,3]:weather=int(w)
	if weather!=old_weather and photo_preview_weather>=-1:
		photo_preview_weather=-2
	if not (in_photo and photo_preview_weather>=-1):
		var r=state.get("rain")
		if (r is float or r is int) and is_finite(float(r)):sky.rain=clampf(float(r),0.,1.)
		var m=state.get("mist")
		if (m is float or m is int) and is_finite(float(m)):sky.mist=clampf(float(m),0.,1.)
		var st=state.get("storm")
		if (st is float or st is int) and is_finite(float(st)):sky.storm=clampf(float(st),0.,1.)
		if storm:
			if weather==3:storm.active=true
			elif weather>=0 and storm.active:storm.clear(sky)
	if state.has("aurora") and state.aurora is bool:
		aurora_enabled=state.aurora
		sky.aurora=1. if aurora_enabled else 0.
	if state.has("rainbow") and state.rainbow is bool:
		rainbow_enabled=state.rainbow
		rainbow_natural_timer=0.
		if not rainbow_enabled:sky.rainbow=0.
	if life:
		if state.has("meteor_shower") and state.meteor_shower is bool:life.meteor_shower=state.meteor_shower
		if state.has("firefly_surge") and state.firefly_surge is bool:life.firefly_surge=state.firefly_surge
	sky.refresh()

func apply_lan_sky_event(event_name: String, payload: Dictionary = {}):
	if event_name=="shooting_star" and life:
		var seed_val=int(payload.get("seed",0))
		life.trigger_shooting_star(cam.position,seed_val)
	elif event_name=="lightning_strike" and storm:
		var seed_val=int(payload.get("seed",0))
		storm.trigger_strike(self,seed_val)

func has_active_dev_sky_overrides() -> bool:
	return weather!=-1 or not is_equal_approx(time_speed,1.) or aurora_enabled or rainbow_enabled or rainbow_natural_timer>0. or (life!=null and (life.meteor_shower or life.firefly_surge))

func try_spawn_natural_rainbow(was_thunder: bool, roll: float = -1.0) -> bool:
	var sun_a=(sky_world_phase-.24)*TAU
	var sun_elev=sin(sun_a)
	var sun_day=smoothstep(-.12,.2,sun_elev)
	if sun_elev<=.02 or sun_day<=.25 or rainbow_enabled or rainbow_natural_timer>0.:return false
	var r=randf() if roll<0. else roll
	if r<(0.60 if was_thunder else 0.45):
		rainbow_natural_timer=randf_range(55.,90.)
		_broadcast_sky_state()
		return true
	return false

func _broadcast_sky_state():
	if lan.hosting:lan.broadcast_sky_state()
	elif not lan.active() and voice and voice.has_method("send_sky_state"):
		voice.send_sky_state(code,dev_sky_state())

func _broadcast_sky_event(event_name: String, payload: Dictionary = {}):
	if lan.hosting:lan.broadcast_sky_event(event_name,payload)
	elif not lan.active() and voice and voice.has_method("send_sky_event"):
		voice.send_sky_event(code,event_name,payload)

func _on_voice_sky_state(state: Dictionary):
	if lan.active() or title_after_load or benchmark:return
	apply_lan_sky_state(state)

func _on_voice_sky_event(event_name: String, payload: Dictionary):
	if lan.active() or title_after_load or benchmark:return
	apply_lan_sky_event(event_name,payload)

func _on_voice_peer_joined(ip: String):
	if lan.active() or title_after_load or benchmark:return
	if has_active_dev_sky_overrides() and voice and voice.has_method("send_sky_state"):
		voice.send_sky_state(code,dev_sky_state(),ip)

func dev_set_time(phase: float) -> bool:
	if not can_use_devtool() or not is_finite(phase):return false
	var p=fposmod(phase,1.)
	photo_preview_phase=-1.
	if lan.visiting:
		lan.send_dev_action("set_time",{"phase":p})
		return true
	sky_world_phase=p
	sky.phase=p
	sky.refresh()
	_broadcast_sky_state()
	return true

func dev_step_time(delta: float) -> bool:
	if not can_use_devtool() or not is_finite(delta):return false
	var d=clampf(delta,-1.,1.)
	var base=sky_world_phase if photo_preview_phase>=0. else (sky.phase if sky else .37)
	photo_preview_phase=-1.
	if lan.visiting:
		lan.send_dev_action("step_time",{"delta":d})
		return true
	sky_world_phase=fposmod(base+d,1.)
	sky.phase=sky_world_phase
	sky.refresh()
	_broadcast_sky_state()
	return true

func dev_set_time_speed(speed: float) -> bool:
	if not can_use_devtool() or not is_finite(speed):return false
	var s=clampf(speed,0.,20.)
	if lan.visiting:
		lan.send_dev_action("set_time_speed",{"speed":s})
		return true
	time_speed=s
	_broadcast_sky_state()
	return true

func dev_set_weather(w: int) -> bool:
	if not can_use_devtool() or w not in [-1,0,1,2,3]:return false
	photo_preview_weather=-2
	if lan.visiting:
		lan.send_dev_action("set_weather",{"weather":w})
		return true
	weather=w
	if storm:
		if w==3:storm.active=true
		elif storm.active:storm.clear(sky)
	climate_clock=.19
	_broadcast_sky_state()
	return true

func dev_trigger_shooting_star() -> bool:
	if not can_use_devtool() or not life:return false
	if lan.visiting:
		lan.send_dev_action("shooting_star",{})
		return true
	var seed_val=randi()|1
	life.trigger_shooting_star(cam.position,seed_val)
	_broadcast_sky_event("shooting_star",{"seed":seed_val})
	return true

func dev_trigger_lightning() -> bool:
	if not can_use_devtool() or not storm:return false
	if lan.visiting:
		lan.send_dev_action("lightning_strike",{})
		return true
	var seed_val=randi()|1
	storm.trigger_strike(self,seed_val)
	_broadcast_sky_event("lightning_strike",{"seed":seed_val})
	return true

func dev_toggle_event(event_name: String, enabled = null) -> bool:
	if not can_use_devtool() or event_name not in ["aurora","meteor_shower","firefly_surge","rainbow"]:return false
	if enabled!=null and not (enabled is bool):return false
	if lan.visiting:
		var payload={"event":event_name}
		if enabled!=null:payload.enabled=enabled
		lan.send_dev_action("toggle_event",payload)
		return true
	match event_name:
		"aurora":
			aurora_enabled=not aurora_enabled if enabled==null else enabled
			sky.aurora=1. if aurora_enabled else 0.
			sky.refresh()
		"rainbow":
			var active=rainbow_enabled or rainbow_natural_timer>0.
			rainbow_enabled=(not active) if enabled==null else enabled
			if not rainbow_enabled:rainbow_natural_timer=0.
		"meteor_shower":
			if not life:return false
			life.meteor_shower=not life.meteor_shower if enabled==null else enabled
		"firefly_surge":
			if not life:return false
			life.firefly_surge=not life.firefly_surge if enabled==null else enabled
	_broadcast_sky_state()
	return true

func dev_reset_sky() -> bool:
	if not can_use_devtool():return false
	var had_phase_preview=photo_preview_phase>=0.
	photo_preview_phase=-1.
	photo_preview_weather=-2
	if lan.visiting:
		lan.send_dev_action("reset_sky",{})
		return true
	time_speed=1.
	weather=-1
	aurora_enabled=false
	rainbow_enabled=false
	rainbow_natural_timer=0.
	rainbow_rain_peak=0.
	rainbow_had_thunder=false
	if storm:storm.clear(sky)
	if sky:
		if had_phase_preview:sky.phase=sky_world_phase
		sky.aurora=0.
		sky.rainbow=0.
		sky.storm=0.
		sky.refresh()
	if life:
		life.meteor_shower=false
		life.firefly_surge=false
		life.clear_meteors()
	climate_clock=.19
	_broadcast_sky_state()
	return true

func dev_time_text() -> String:
	var p=fposmod(sky_world_phase if photo_preview_phase>=0. else (sky.phase if sky else .37),1.)
	var mins=int(round(p*1440.))%1440
	var label="Night"
	if p>=.22 and p<.30:label="Dawn"
	elif p>=.30 and p<.44:label="Morning"
	elif p>=.44 and p<.60:label="Noon"
	elif p>=.60 and p<.71:label="Golden"
	elif p>=.71 and p<.79:label="Dusk"
	return "%02d:%02d · %s"%[mins/60,mins%60,label]

func dev_weather_name(w = null) -> String:
	var mode=weather if w==null else int(w)
	match mode:
		-1:return "Auto"
		0:return "Clear"
		1:return "Rain"
		2:return "Mist"
		3:return "Thunderstorm"
	return "Auto"

func enter_visit(seed, snapshot):
	if snapshot.get("generator") not in ["atlas",Stream.Highlands.GENERATOR]:return false
	enter(seed,false,false,snapshot)
	return true

func apply_lan_world(state, elapsed):
	var old_elapsed=record.elapsed
	record.elapsed=elapsed
	world.elapsed=elapsed
	var changes=state.get("changes", record.changes)
	world.refresh_lan_changes(record.changes,changes,old_elapsed,elapsed,record.pins,state.get("pins",record.pins))
	if state.is_empty():return
	var sites=state.sites
	for key in work.placed.keys():
		if record.sites.get(key)!=sites.get(key):work.refresh(key)
	record.merge(state,true)
	world.changes=record.changes
	world.pins=record.pins
	work.next_scan=0.
	marker_dirty=true

func home():
	if lan.visiting:return
	record.erase("altitude")
	record.flying=false
	record.location=[0.,9.,-.113,0.]
	if not benchmark:
		world.anchor=Vector2i.ZERO
		FileAccess.open(shelf+"valley-%d.dat"%code,FileAccess.WRITE).store_var(record)
		enter(code)
	else:
		pose(0.,9.,-.113,0.)
		ui.page("play")
func leave(notify_host=true):
	if lan.leaving:return
	photo_preview_phase=-1.
	photo_preview_weather=-2
	var previous_seed=ui.lan_seed if lan.visiting else code
	save()
	if notify_host and lan.visiting and lan.invite:await lan.prepare_departure()
	lan.close()
	enter(previous_seed,false,true)
func pose(x,z,pitch,yaw,h=1.68):
	var y=world.field.height(x,z)
	if not benchmark:
		x-=float(world.anchor.x)*48.
		z-=float(world.anchor.y)*48.
	cam.position=Vector3(x,maxf(.73,y+h),z)
	cam.rotation=Vector3(pitch,yaw,0.)
	pilot.reset(Vector3(x,maxf(-.95,y+.12),z),yaw)

func showroom():
	if world:
		ui.page("gallery")
		world.hide()
		life.hide()
		sky.hide()
	var gallery=Studio.new()
	gallery.lib=catalog
	add_child(gallery)
	gallery.closed.connect(func():
		gallery.queue_free()
		if world:
			cam.current=true
			world.show()
			life.show()
			sky.show()
			ui.page("title")
		else:get_tree().quit())

func key(k):
	if ui.chat.visible:return 0.
	return float(Input.is_key_pressed(prefs.bindings.get(k,k)))
func key_label(k) -> String:
	return OS.get_keycode_string(prefs.bindings.get(k,k))
func bind_key(k):
	if k==KEY_ESCAPE:
		remap=-1
		return
	if remap==0:
		remap=k
		return
	var old=prefs.bindings.get(remap,remap)
	var other=prefs.bindings.find_key(k)
	if other==null:other=k
	prefs.bindings[other]=old
	prefs.bindings[remap]=k
	remap=-1
	apply_prefs()
var shutting=false
func shutdown():
	if shutting:return
	shutting=true
	voice.leave()
	if ui and not testing:save()
	lan.close()
	if world and is_instance_valid(world):
		for stream_player in world.find_children("*","AudioStreamPlayer3D",true,false):
			stream_player.stop()
			stream_player.stream=null
	if music:
		music.set_process(false)
		for player in music.get_children():
			player.stop()
			player.stream=null
		# The dummy mixer has its own clock even in fixed-rate captures.
		var stop=Time.get_ticks_msec()+245
		while Time.get_ticks_msec()<stop:await get_tree().process_frame
	get_tree().quit()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and ui and not testing and ui.state=="play":
		ui.page("pause")
		save()

func want_mouse_captured():
	return ui!=null and ui.state in ["play","photo"] and not pointer_free

func sync_mouse_mode():
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if want_mouse_captured() and not testing else Input.MOUSE_MODE_VISIBLE

func _input(e):
	if not ui or filming or ui.state=="gallery":return
	if ui.state=="join" and ui.lan_address.has_focus() and e is InputEventKey and e.keycode!=KEY_ESCAPE:return
	if ui.state=="play" and not benchmark:
		if e is InputEventKey and e.pressed:
			if e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
				if not e.echo:ui.toggle_chat()
				get_viewport().set_input_as_handled()
				return
			if ui.chat.visible and e.keycode==KEY_ESCAPE:
				ui.close_chat()
				get_viewport().set_input_as_handled()
				return
		if ui.chat.visible:return
	if e is InputEventKey and e.pressed and e.keycode==KEY_F11:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F8:
		if ui.state in ["devtool","devtool_guests"]:
			ui.page("photo" if ui.previous=="photo" else "play")
			return
		if ui.state in ["play","photo"]:
			if can_use_devtool():ui.page("devtool")
			elif lan.visiting:ui.say("Only the host can use Sky & weather controls")
			return
	if ui.state=="pause" and e is InputEventKey and e.pressed and not e.echo:
		if remap>=0:
			bind_key(e.keycode)
			return
		if e.keycode==KEY_F2:
			remap=0
			return
		if e.keycode==KEY_F3:
			prefs.bindings.clear()
			apply_prefs()
			return
	if ui.state=="play" and lan.active() and e is InputEventKey and e.keycode==KEY_TAB:return
	if ui.state=="play" and e is InputEventKey and prefs.bindings.has(e.keycode):
		e=e.duplicate()
		e.keycode=prefs.bindings.find_key(e.keycode)
	if ui.state=="pack":
		ui.pack_input(e)
		return
	if ui.state=="play" and e is InputEventMouseButton and e.pressed:
		if pointer_free:return
		match e.button_index:
			1:field_action("use")
			2:field_action("alt")
			4,5:work.select(record.slot+(1 if e.button_index==5 else -1))
		return
	if ui.state not in ["play","photo"]:
		var old=ui.state
		ui.handle(e)
		if old=="pause" and ui.state=="photo":begin_photo()
		return
	if e is InputEventMouseMotion and not pointer_free and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		cam.rotation.y-=e.relative.x*prefs.sense*.00022
		cam.rotation.x=clampf(cam.rotation.x-e.relative.y*prefs.sense*.00022*(-1. if prefs.invert else 1.),-1.55,1.55)
	if e is InputEventMouseButton and ui.state=="photo" and not pointer_free:
		if e.button_index in [4,5] and e.pressed:cam.fov=clampf(cam.fov+(3 if e.button_index==5 else -3),22,90)
	if not (e is InputEventKey and e.pressed and not e.echo):return
	if e.keycode==KEY_QUOTELEFT:
		pointer_free=not pointer_free
		sync_mouse_mode()
		ui.say("Pointer unlocked" if pointer_free else "Pointer locked",1.8)
		return
	if e.keycode==KEY_H:ui.show_hud=!ui.show_hud
	if ui.state=="photo":
		match e.keycode:
			KEY_P,KEY_ESCAPE:
				var had_preview=photo_preview_phase>=0. or photo_preview_weather>=-1
				photo_preview_phase=-1.
				photo_preview_weather=-2
				if sky:
					sky.phase=sky_world_phase
					if had_preview:
						var wv=_world_weather_values(sky_world_phase,weather)
						sky.rain=wv.x
						sky.mist=wv.y
						sky.storm=wv.z
						if storm:
							if weather==3:storm.active=true
							elif storm.active:storm.clear(sky)
					climate_clock=.19
					sky.refresh()
				pilot.show()
				if work and work.preview:work.preview.show()
				if photo_pose!=null:cam.transform=photo_pose
				cam.fov=photo_fov
				ui.page("play")
				ui.show_hud=true
			KEY_C:pilot.visible=not pilot.visible
			KEY_O:
				photo_orbit=not photo_orbit
				photo_distance=clampf(cam.position.distance_to(pilot.position+Vector3.UP),1.1,28.)
			KEY_ENTER:snap()
			KEY_T:
				photo_time=posmod(photo_time+1,4)
				photo_t_hold=0.
				photo_preview_phase=[.259,.42,.715,.02][photo_time]
				if sky:
					sky.phase=photo_preview_phase
					sky.refresh()
				climate_clock=.19
				ui.say("Photo: "+["Dawn","Day","Dusk","Night"][photo_time])
			KEY_V:
				photo_preview_weather=0 if photo_preview_weather<0 else posmod(photo_preview_weather+1,4)
				if storm:
					if photo_preview_weather==3:storm.active=true
					elif storm.active:storm.clear(sky)
				climate_clock=.19
				ui.say("Photo: "+dev_weather_name(photo_preview_weather))
		return
	if e.keycode>=KEY_1 and e.keycode<=KEY_9:
		work.select(e.keycode-KEY_1)
		return
	match e.keycode:
		KEY_Y:
			if not voice.enabled:ui.say("Enable Nearby voice in the pause menu")
			elif not benchmark:voice.toggle_speaker()
		KEY_T:
			if not voice.enabled:ui.say("Enable Nearby voice in the pause menu")
			elif voice.open_mic:voice.mute_mic()
			elif not benchmark:voice.open_mic=true
		KEY_I,KEY_TAB:
			if e.keycode==KEY_TAB and lan.active():return
			if lan.visiting:ui.say("The host handles gathering and crafting during visits")
			elif work.timer<=0:
				work.cancel()
				ui.page("pack")
		KEY_R:work.rotation_step+=1
		KEY_X:field_action("lift")
		KEY_G:
			if not lan.visiting:work.drop(record.slot)
		KEY_ESCAPE:
			if work.ghost:
				work.cancel()
				return
			save()
			ui.page("pause")
		KEY_P:begin_photo()
		KEY_J:ui.page("journal")
		KEY_SPACE:pilot.jump()
		KEY_F:pilot.flight()
		KEY_F5:pilot.first=not pilot.first
		KEY_EQUAL:pilot.distance=maxf(1.5,pilot.distance-.42)
		KEY_MINUS:pilot.distance=minf(8.,pilot.distance+.42)
		KEY_E:
			if not glide:field_action("context")
		KEY_B:
			if not lan.visiting:mark_trail()
func field_action(verb):
	if lan.visiting:
		ui.say("The host handles world interactions during visits")
	else:
		work.start(verb)

func begin_photo():
	save()
	photo_time=-1
	photo_t_hold=0.
	pilot.model.first=false
	if pilot.model.is_node_ready():pilot.model.animate(0.,0.)
	photo_fov=cam.fov
	photo_pose=cam.transform
	# The first-person camera sits inside the head once the full model is shown.
	photo_orbit=pilot.first
	if photo_orbit:photo_distance=pilot.distance
	photo_preview_phase=-1.
	photo_preview_weather=-2
	if sky:sky_world_phase=sky.phase
	if work:
		if work.highlight:work.highlight.hide()
		if work.preview:work.preview.hide()
	ui.page("photo")

func photo_scrub_time(dt: float):
	if not sky:return
	if photo_preview_phase<0.:photo_preview_phase=sky.phase
	photo_preview_phase=fposmod(photo_preview_phase+dt*.08,1.)
	sky.phase=photo_preview_phase
	sky.refresh()
func snap():
	ui.hide()
	await RenderingServer.frame_post_draw
	var name="Windhalos-"+Time.get_datetime_string_from_system().replace(":","-")+".png"
	var err=get_viewport().get_texture().get_image().save_png(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(name))
	if err!=OK:get_viewport().get_texture().get_image().save_png("user://"+name)
	ui.show()
	ui.say("Photograph saved")
func address(p):
	return [roundi(p.x if benchmark else world.map_x(p)),roundi(p.z if benchmark else world.map_z(p))]
func ring():
	if nearest==Vector3.INF or pilot.position.distance_to(nearest)>6.:return
	pilot.model.gather_low=0.
	pilot.action=.55
	if record.bells.has(address(nearest)):return
	record.bells.append(address(nearest))
	music.play("halo",.92,pow(2.,float(record.bells.size()%5)/12.),nearest+Vector3.UP*5)
	ui.say("Bell awakened   ·   %02d"%record.bells.size())
	marker_dirty=true
	save()
func mark_trail():
	if glide or not grounded or work.timer>0:return
	var p=pilot.position+Vector3.FORWARD.rotated(Vector3.UP,cam.rotation.y)*2.4
	var a=address(p)
	if world.field.height(a[0],a[1])<.32 or world.field.slope(a[0],a[1]).y<.9:return
	for pin in record.pins:
		if absf(pin[0]-a[0])+absf(pin[1]-a[1])<3:return
	var foot=Vector3(a[0]-mx()+pilot.position.x,world.field.height(a[0],a[1]),a[1]-mz()+pilot.position.z)
	if pilot.ray(foot+Vector3.UP*2.5,foot,1):return
	for site in record.sites.values():
		if foot.distance_to(work.at(site))<1.5:return
	pilot.model.gather_low=1.
	pilot.action=.55
	record.pins.append(a)
	marker_dirty=true
	music.play("lyre",.5,1.5)
	ui.say("Guide light placed")
	save()
func markers():
	nearest=Vector3.INF
	var dist=INF
	for p in world.rings:
		if record.bells.has(address(p)):continue
		var d=p.distance_squared_to(pilot.position)
		if d<dist:
			dist=d
			nearest=p
	if not marker_dirty:return
	marker_dirty=false
	for l in lights.values():l.queue_free()
	lights.clear()
	for a in record.pins+record.bells:
		if absf(a[0]-mx())>195 or absf(a[1]-mz())>195:continue
		var p=Vector3(a[0]-mx()+pilot.position.x,world.field.height(a[0],a[1]),a[1]-mz()+pilot.position.z)
		var bell=record.bells.has(a)
		var lamp=OmniLight3D.new()
		lamp.position=p+Vector3.UP*(6.9 if bell else 1.54)
		lamp.light_color=Color("ffba54")
		lamp.light_energy=14. if bell else 3.
		lamp.omni_range=12. if bell else 5.
		add_child(lamp)
		lights[str(a)]=lamp
		if bell:
			var flecks=CPUParticles3D.new()
			flecks.amount=108
			flecks.direction=Vector3.UP
			flecks.gravity=Vector3(0,.49,0)
			flecks.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
			flecks.emission_sphere_radius=2.6
			flecks.lifetime=5.
			flecks.preprocess=3.
			flecks.initial_velocity_min=.55
			flecks.initial_velocity_max=1.3
			flecks.scale_amount_min=.29
			flecks.mesh=QuadMesh.new()
			flecks.mesh.size=Vector2(.052,.15)
			var shine=StandardMaterial3D.new()
			shine.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			shine.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
			shine.albedo_color=Color(4.,2.3,.6)
			flecks.mesh.material=shine
			lamp.add_child(flecks)
		else:
			var m=MeshInstance3D.new()
			m.mesh=catalog.mesh("Relics",1,0)
			m.position.y=-1.54
			lamp.add_child(m)
			preload("world/solid.gd").attach(lamp,m.mesh,m.transform)

func _physics_process(dt):
	if shutting or filming or not ui or ui.state!="play":return
	pilot.approach(dt)
	if lan.visiting:
		work.next_scan-=dt
		if work.next_scan<=0.:
			work.objects.clear()
			work.sync()
			work.next_scan=.24
	else:
		work.tick(dt)
		record.elapsed+=dt
		world.elapsed=record.elapsed
func free_camera(dt):
	if photo_orbit:
		photo_distance=clampf(photo_distance+dt*4.*(key(KEY_S)-key(KEY_W)),.35,29.)
		cam.position=pilot.position+Vector3.UP+cam.basis.z*photo_distance
		return
	var dir=Vector3(key(KEY_D)-key(KEY_A),key(KEY_E)-key(KEY_Q),key(KEY_S)-key(KEY_W))
	var p=cam.position+cam.basis*dir*dt*7.
	cam.position=photo_pose.origin+(p-photo_pose.origin).limit_length(33.)
func voice_has_focus():
	return get_window().has_focus() or DisplayServer.get_name()=="headless"

func _process(dt):
	if shutting or not ui or not world or ui.state=="gallery":return
	if not testing and not benchmark and not filming:
		if ui.state in ["play","photo","devtool","devtool_guests"] and voice_has_focus():
			if ui.state!="play" and voice.open_mic:voice.mute_mic()
			voice.tick(code,Vector3(mx(),pilot.position.y,mz()))
		elif voice.link or voice.open_mic or voice.in_session:
			voice.suspend()
	dt=minf(dt,.05)
	if not benchmark:world.tick(pilot.position,vel)
	lan.tick(dt)
	if (sky.rain>0. or damp>0.) and shelter:shelter.update(self,dt)
	if filming:
		pilot.hide()
		RenderingServer.global_shader_parameter_set("forest_wet",sky.rain)
		return
	if ui.state=="loading":
		# Build one crown per loading frame so new families do not stall fast travel.
		if warm<catalog.groups.Trees.size():
			catalog.mesh("Trees",warm,0)
			catalog.mesh("Trees",warm,1)
			warm+=1
		if not benchmark and not world.ready_to_walk:return
		frames+=1
		if frames<6:return
		if not title_after_load and not glide:
			var v=pilot.position
			var hit=pilot.ray(v+Vector3.UP*26.,v-Vector3.UP*.29,1)
			if hit and hit.position.y>v.y-.02:
				pilot.position.y=hit.position.y+.048
		ui.page("title" if title_after_load else "play")
		if lan.visiting:ui.say("Visiting world   ·   F Fly   ·   Tab Players   ·   Esc Pause",5.)
		elif not title_after_load:ui.say("F   Fly     ·     I   Craft     ·     F5   View     ·     J   Journal",5.)
	var awake=ui.state=="play"
	var photo=ui.state=="photo"
	var devtool=ui.state in ["devtool","devtool_guests"]
	if awake or photo or devtool:
		if photo:free_camera(dt)
		elif awake:pilot.camera(dt)
		var clock_rate=0. if (lan.visiting and not lan_clock_running) else (1./1360.)*time_speed
		if photo:
			if key(KEY_T)>0.:
				photo_t_hold+=dt
				if photo_t_hold>=.28:photo_scrub_time(dt)
			else:photo_t_hold=0.
		else:
			var base_phase=sky_world_phase if photo_preview_phase>=0. else sky.phase
			sky_world_phase=fposmod(base_phase+dt*clock_rate,1.)
			if photo_preview_phase<0.:sky.phase=sky_world_phase
		climate_clock+=dt
		if climate_clock>.18:
			var eff_weather=photo_preview_weather if ((photo or (devtool and ui.previous=="photo")) and photo_preview_weather>=-1) else weather
			var change=sin(sky.phase*TAU*4.+.37)+.26*sin(sky.phase*TAU*11.)
			if storm:
				if eff_weather==3:
					storm.active=true
				elif eff_weather<0:
					if change>1.12:storm.active=true
					elif storm.active and change<1.:storm.clear(sky)
				elif storm.active:
					storm.clear(sky)
			var wv=_world_weather_values(sky.phase,eff_weather)
			if eff_weather<0 and storm and storm.active:
				wv.x=1.
				wv.z=1.
			sky.rain=move_toward(sky.rain,wv.x,.035 if eff_weather<0 else .15)
			sky.mist=move_toward(sky.mist,wv.y,.034 if eff_weather<0 else .15)
			sky.storm=move_toward(sky.storm,wv.z,.08 if eff_weather<0 else .18)
			if not lan.visiting and not benchmark and not title_after_load and photo_preview_weather<-1 and photo_preview_phase<0.:
				if sky.rain>=.45:
					rainbow_rain_peak=maxf(rainbow_rain_peak,sky.rain)
					if sky.storm>=.35 or (storm and storm.active):rainbow_had_thunder=true
				elif rainbow_rain_peak>=.45 and sky.rain<.25:
					var was_thunder=rainbow_had_thunder
					rainbow_rain_peak=0.
					rainbow_had_thunder=false
					try_spawn_natural_rainbow(was_thunder)
			sky.refresh()
			climate_clock=0.
			if awake or photo:
				markers()
				if not benchmark:
					var next_area=world.field.region(mx(),mz())
					var strength=world.field.emerald(mx(),mz(),world.field.height(mx(),mz()))
					if area!="Emerald Rainforest" or strength<.4 or next_area=="Mirrorwater":area=next_area
					if not area in record.areas and awake:
						record.areas.append(area)
						ui.say("Discovered   ·   "+area)
						music.play("lyre",.47,.75)
				else:area="Sunlake  ·  Benchmark"
		if rainbow_natural_timer>0.:
			var sun_a=(sky_world_phase-.24)*TAU
			var sun_day=smoothstep(-.12,.2,sin(sun_a))
			if sky.rain>.55 or sun_day<=.15:
				rainbow_natural_timer=0.
				if not lan.visiting:_broadcast_sky_state()
			else:
				rainbow_natural_timer=maxf(0.,rainbow_natural_timer-dt)
				if rainbow_natural_timer<=0. and not lan.visiting:_broadcast_sky_state()
		var rb_target=1. if (rainbow_enabled or rainbow_natural_timer>0.) else 0.
		if not is_equal_approx(sky.rainbow,rb_target):
			sky.rainbow=move_toward(sky.rainbow,rb_target,dt*(.25 if rb_target>sky.rainbow else .12))
			sky.sky.set_shader_parameter("rainbow",clampf(sky.rainbow,0.,1.))
		if awake:
			last_saved+=dt
			if last_saved>12:
				if Vector2(pilot.position.x-step.x,pilot.position.z-step.y).length()>78.:
					marker_dirty=true
					step=Vector2(pilot.position.x,pilot.position.z)
				save()
	bird_center=bird_center.lerp(cam.position,1.-exp(-dt*.085))
	life.flock=bird_center
	if storm:storm.update(dt,self,awake or photo)
	life.update(dt,cam.position,sky,storm.strength if storm else 0.)
	var surface="wade" if cam.position.y<1.96 else ("grit" if world.field.path(mx(),mz())>.51 else "grass")
	damp=move_toward(damp,sky.rain,dt*(.22 if sky.rain>damp else .032))
	RenderingServer.global_shader_parameter_set("forest_wet",damp)
	RenderingServer.global_shader_parameter_set("forest_walker",Vector4(pilot.position.x,pilot.position.y+.64,pilot.position.z,1.85 if glide else 1.02))
	music.update(dt,pilot.position,sky,vel.length(),surface,false,area=="Emerald Rainforest",storm.active if storm else false)
func shoot():
	ui.hide()
	filming=true
	for item in [["grove",0,9,-.113,0,1.68,.37],["shore",-1,-7,-.07,.8,1.68,.44],["spire",4,-14,.48,-.18,1.68,.30],["hill",10,17,-.39,.38,21,.34],["bark",-4,4,.16,.89,1.68,.33],["shade",1,6,.03,2.76,1.68,.48],["flowers",-1.35,9,-.27,.37,.72,.39],["dawn",0,9,-.12,0,1.68,.259],["dusk",0,9,-.12,0,1.68,.715],["night",0,9,-.12,0,1.68,.02],["rain",0,9,-.12,0,1.68,.4],["fog",0,9,-.12,0,1.68,.4]]:
		pose(item[1],item[2],item[3],item[4],item[5])
		sky.phase=item[6]
		sky.rain=float(item[0]=="rain")
		sky.mist=float(item[0]=="fog")
		sky.refresh()
		for n in 16:
			life.update(.033,cam.position,sky)
			await RenderingServer.frame_post_draw
		preload("output.gd").png(get_viewport(), "benchmark/"+item[0]+".png")
		print(item[0]," ",Engine.get_frames_per_second())
	shutdown()

func survey():
	ui.hide()
	filming=true
	while not world.ready_to_walk:await get_tree().process_frame
	print("ready ",Time.get_ticks_msec())
	for item in [["awake",0,9,-.113,0,1.68],["walk",1.1,1,.02,-.08,1.68],["gate",4,-15,.52,-.16,1.68],["shore",-1,-7,-.02,.8,1.68],["beyond",7,-30,-.14,-1,5.],["air",73,-58,-.45,-1,30.],["new",139,18,0,2.,1.68],["wood",148,112,-.18,2.,1.68],["hills",210,77,-.19,1.7,4.]]:
		pose(item[1],item[2],item[3],item[4],item[5])
		cam.position.y=maxf(cam.position.y,1.)
		for n in 2:await get_tree().process_frame
		while world.queue.size()>0 and world.queue[0].d<159:await get_tree().process_frame
		for n in 20:await RenderingServer.frame_post_draw
		preload("output.gd").png(get_viewport(), "survey/"+item[0]+".png")
		print(item[0]," ",Engine.get_frames_per_second()," ",world.active.size()," ",world.jobs," ",world.work_ms/world.jobs," ",world.max_ms)
	shutdown()

func capture(name):
	for i in 4:await RenderingServer.frame_post_draw
	preload("output.gd").png(get_viewport(), name+".png")

func automate(k,down):
	var ev=InputEventKey.new()
	ev.keycode=k
	ev.pressed=down
	Input.parse_input_event(ev)

func run_check():
	while ui.state=="loading":await get_tree().process_frame
	for i in 20:await RenderingServer.frame_post_draw
	if "menu" in args:
		await capture("menu")
		ui.page("join")
		await capture("join-lan")
		ui.page("title")
		ui.page("settings")
		await capture("settings")
		ui.page("title")
		showroom()
		await capture("showroom")
		for k in [KEY_5,KEY_L,KEY_M,KEY_R,KEY_F]:
			automate(k,true)
			await get_tree().process_frame
			automate(k,false)
		await capture("edges")
		automate(KEY_ESCAPE,true)
		await get_tree().process_frame
		automate(KEY_ESCAPE,false)
		await capture("returned")
	elif "flight" in args:
		glide=true
		pilot.position.y=31.
		cam.rotation=Vector3(-.31,-1.26,0.)
		automate(KEY_W,true)
		automate(KEY_SHIFT,true)
		var times=[]
		var begin=Time.get_ticks_usec()
		var last=begin
		for n in 1800:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			times.append((now-last)*.001)
			last=now
			if n%300==0:print("ROUTE ",n," ",mx()," ",mz()," ",world.active.size()," ",world.removed," ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.)
		times.sort()
		print("FLIGHT ",1800e6/(last-begin)," fps, p50 ",times[900]," p95 ",times[1710]," p99 ",times[1782]," max ",times[1799]," ms. End ",mx()," ",mz()," anchor ",world.anchor)
		await capture("flight")
	elif "movie" in args:
		await movie()
	elif "stress" in args:
		await stress()
	elif "reload" in args:
		print("RESTORE ",record," loc ",mx()," ",mz())
		await capture("restore")
	else:
		var preset=UI.PRESETS[prefs.quality]
		await capture("play"+preset)
		ui.page("journal")
		await capture("journal"+preset)
		ui.page("play")
		var timings=[]
		var peak_mem=0.
		print("RUN START ",Time.get_ticks_msec()," ",RenderingServer.get_video_adapter_name()," ",get_window().size)
		var wall=Time.get_unix_time_from_system()
		var begin=Time.get_ticks_usec()
		var last=begin
		for i in range(300):
			if i==1:automate(KEY_W,true)
			if i==96:automate(KEY_W,false)
			if i==18:automate(KEY_SPACE,true)
			if i==20:automate(KEY_SPACE,false)
			cam.rotation.y=.27*sin(i*.021)
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			if i%100==0:print("SAMPLE ",i," ",Engine.get_frames_per_second()," ",get_window().size," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," tris")
			timings.append((now-last)*.001)
			last=now
			peak_mem=maxf(peak_mem,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.)
		timings.sort()
		print("WALL elapsed ",Time.get_unix_time_from_system()-wall)
		print("PERF ",preset," ",get_window().size," fps ",300000000./(last-begin)," p50 ",timings[150]," p95 ",timings[285]," p99 ",timings[297]," video MiB ",peak_mem," jobs ",world.jobs," mean ms ",world.work_ms/world.jobs," max ",world.max_ms," pos ",cam.position)
		pose(6.,-21.,.3,0)
		for i in 24:await get_tree().process_frame
		ring()
		pose(0.,7.,-.12,0)
		for i in 24:await get_tree().process_frame
		mark_trail()
		save()
		print("SAVE ",record)
		ui.show_hud=false
		await capture("pillar"+preset)
		sky.rain=1.
		sky.refresh()
		weather=1
		for i in 44:await RenderingServer.frame_post_draw
		await capture("storm"+preset)
		music.play("halo",.8,1.)
		ui.page("pause")
		await capture("pause"+preset)
	shutdown()

func movie():
	print("MOVIE begins ",Engine.get_process_frames())
	weather=0
	ui.life=0
	for i in range(642):
		if i==36:ui.show_hud=false
		if i==63:automate(KEY_W,true)
		if i==268:automate(KEY_W,false)
		var move=smoothstep(34.,127.,i)
		var turn=smoothstep(335.,503.,i)
		var end=smoothstep(504.,628.,i)
		cam.rotation.y=-.179*move+1.34*turn-1.01*end
		cam.rotation.x=-.13+.13*move+.84*smoothstep(147.,296.,i)-.87*turn-.28*end
		if i==289:
			print("MOVIE at bell ",cam.position)
			ring()
		if i==413:
			glide=true
			automate(KEY_E,true)
		if i==454:automate(KEY_E,false)
		await RenderingServer.frame_post_draw

func stress():
	ui.hide()
	glide=true
	for i in range(22):
		var raw=pilot.position+Vector3(52.,0.,19.)
		raw.y=66.
		pilot.position=raw-world.rebase(raw)
		world.tick(pilot.position,Vector3.RIGHT*18.)
		for n in 4:await RenderingServer.frame_post_draw
		while world.queue.size()>0 and world.queue[0].d<122.:await get_tree().process_frame
		print("STRESS ",i," ",mx()," ",mz()," ",world.anchor," active ",world.active.size()," generated ",world.jobs," freed ",world.removed," resources ",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)," ram ",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.)
	await capture("distance")
	while not world.queue.is_empty() or not world.pending.is_empty():await get_tree().process_frame
	await capture("settled")

func audit():
	while ui.state=="loading":await get_tree().process_frame
	print("Menu ",ui.rows)
	ui.index=1
	ui.activate()
	ui.draft="478102"
	ui.activate()
	while ui.state=="loading":await get_tree().process_frame
	for n in 26:await RenderingServer.frame_post_draw
	print("Seed ",world.field.code," Player ",cam.position," Marker ",nearest)
	pose(3.65,3.6,0.,0.)
	automate(KEY_W,true)
	for n in 75:await RenderingServer.frame_post_draw
	automate(KEY_W,false)
	print("Lantern clearance radius ",Vector2(cam.position.x-3.65,cam.position.z-2.).length()," m vs target >= 0.6927")
	pose(-9.,-10.,-.07,0.)
	for n in 20:await RenderingServer.frame_post_draw
	print("Swimming eye y=",cam.position.y)
	ui.page("pause")
	ui.index=2
	ui.activate()
	begin_photo()
	for n in 4:await RenderingServer.frame_post_draw
	automate(KEY_ESCAPE,true)
	await get_tree().process_frame
	automate(KEY_ESCAPE,false)
	print("Photo returned ",ui.state)
	ui.page("pause")
	ui.index=3
	ui.activate()
	for n in 8:
		ui.index=n
		ui.activate()
		await get_tree().process_frame
	print("Control changes ",prefs)
	ui.index=8
	ui.activate()
	ui.index=5
	ui.activate()
	while ui.state=="loading":await get_tree().process_frame
	print("Returned ",ui.state," last seed ",code)
	shutdown()

func emerald_walk():
	while ui.state=="loading":await get_tree().process_frame
	pose(138,-21,-.32,-1.05)
	sky.phase=.49
	weather=0
