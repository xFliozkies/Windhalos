extends Node3D

var moon := DirectionalLight3D.new()
var clock = preload("clock.gd").new()
var conditions := {}
var drift := Vector2.ZERO
var flash := 0.0
var lightning := preload("climate_bolt.gd").new()
var storm_light := DirectionalLight3D.new()
var wind := Vector2(1,.28)
var wet := 0.0
var sun=DirectionalLight3D.new()
var env=Environment.new()
var sky=ShaderMaterial.new()
var water=ShaderMaterial.new()
var view_distance=0.
var sunlight=1.
var phase=.37
var storm=0.
var rainbow=0.
var aurora=0.
var rain=0.
var mist=0.
var quality=3
var mountains=false

func _ready():
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	add_child(sun)
	add_child(moon)
	add_child(lightning)
	storm_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	storm_light.rotation_degrees = Vector3(-65.,30.,0.)
	storm_light.light_color = Color("ccddff")
	storm_light.hide()
	add_child(storm_light)
	sun.shadow_enabled=true
	sun.light_angular_distance=1.25
	sun.directional_shadow_max_distance=139
	sun.directional_shadow_split_1=.084
	sun.directional_shadow_split_2=.23
	sun.directional_shadow_split_3=.51
	sun.shadow_normal_bias=1.1
	sun.shadow_bias=.046
	sun.shadow_blur=1.18
	sun.directional_shadow_blend_splits=true
	sky.shader=preload("cloud.gdshader")
	sky.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution=0
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.94
	env.tonemap_white=3.2
	env.glow_enabled=true
	env.glow_intensity=.38
	env.glow_bloom=.045
	env.glow_hdr_threshold=1.4
	env.ssao_enabled=true
	env.ssao_radius=1.3
	env.ssao_intensity=2.35
	env.ssao_light_affect=.33
	env.adjustment_enabled=true
	env.adjustment_saturation=1.19
	env.adjustment_contrast=1.04
	env.fog_enabled=true
	env.fog_sky_affect=0.
	env.fog_sun_scatter=.12
	water.shader=preload("water.gdshader")
	water.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	refresh()

func refresh():
	var profile = clock.profile
	clock.seconds = phase * clock.DAY
	var solar: float = clock.solar_phase()
	var light: Vector3 = clock.sun_direction()
	var up := Vector3.FORWARD if absf(light.y) > .9999 else Vector3.UP
	var day := smoothstep(-.19,.17,light.y)
	var gold := (1. - smoothstep(.04,.6,light.y))*day
	var cover: float = conditions.get("coverage",.34 + rain*.6)
	var shade: float = conditions.get("sunlight",1.-maxf(rain,mist*.63)*.8)
	var tint: Color = conditions.get("tint",Color.WHITE)
	sun.look_at(-light,up)
	moon.look_at(light,up)
	sun.light_color = profile.sun.sample(solar).lerp(Color("ffbc6a"),golden*.55)
	moon.light_color = profile.moon.sample(solar)
	sun.light_energy = profile.sun_energy.sample(solar)*shade*smoothstep(0,.055,light.y)*sunlight
	moon.light_energy = profile.moon_energy.sample(solar)*profile.moon_brightness*shade*smoothstep(0,.055,-light.y)
	if sun.shadow_enabled != (light.y >= 0):
		sun.shadow_enabled = light.y >= 0
		moon.shadow_enabled = not sun.shadow_enabled
	moon.directional_shadow_mode = sun.directional_shadow_mode
	moon.directional_shadow_max_distance = sun.directional_shadow_max_distance
	sun.shadow_opacity = profile.shadows.sample(solar)*shade
	moon.shadow_opacity = sun.shadow_opacity
	env.ambient_light_color = profile.ambient.sample(solar)*tint
	env.ambient_light_energy = profile.ambient_energy.sample(solar)*conditions.get("ambient",1.)+flash
	env.tonemap_exposure = profile.exposure.sample(solar)
	var camera = get_viewport().get_camera_3d()
	var altitude: float = camera.global_position.y if camera else 0.
	var above := smoothstep(12.,80.,altitude)
	var valley: float = mist*lerpf(1.,.10,above)
	if view_distance>0.:
		env.fog_mode=Environment.FOG_MODE_DEPTH
		env.fog_density=1.
		env.fog_depth_begin=lerpf(1000.,0.,maxf(rain*.9,valley))
		env.fog_depth_end=view_distance
		env.fog_aerial_perspective=1.
		env.fog_sun_scatter=0.
	else:
		env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = (.000034 if mountains else lerpf(.0037,.0022,above))*profile.fog_density.sample(solar)+valley*.018+rain*.004
	env.fog_light_color = profile.fog.sample(solar)
	if mountains: env.fog_light_color = env.fog_light_color.lerp(Color("939fd9"),day*.74)
	env.fog_light_color = env.fog_light_color.lerp(conditions.get("fog_color",env.fog_light_color),mist*.8)
	env.fog_light_energy = lerpf(.38,.64+.36*shade,day)+flash
	env.volumetric_fog_enabled = quality>=3
	env.volumetric_fog_density = .0017+valley*.008
	env.volumetric_fog_length = 74.
	env.volumetric_fog_sky_affect = .28
	env.volumetric_fog_albedo = Color("e0efff")
	env.volumetric_fog_ambient_inject = .17
	env.volumetric_fog_anisotropy = .65
	sky.set_shader_parameter("aurora",aurora)
	sky.set_shader_parameter("rainbow",rainbow)
	sky.set_shader_parameter("thunder",storm)
	sky.set_shader_parameter("horizon",profile.horizon.sample(solar)*tint)
	sky.set_shader_parameter("zenith",profile.zenith.sample(solar)*tint)
	sky.set_shader_parameter("stars",profile.stars.sample(solar))
	sky.set_shader_parameter("moon_disc",profile.moon_disc)
	sky.set_shader_parameter("cloud_light",profile.clouds.sample(solar))
	sky.set_shader_parameter("coverage",cover)
	sky.set_shader_parameter("density",conditions.get("density",1.))
	sky.set_shader_parameter("drift",drift)
	sky.set_shader_parameter("flash",flash)
	sky.set_shader_parameter("simple",quality==0)
	sky.set_shader_parameter("storm",rain)
	water.set_shader_parameter("storm",rain+storm*.35)
	for mat in [sky,water]:
		mat.set_shader_parameter("day",day)
		mat.set_shader_parameter("sun",light)
		mat.set_shader_parameter("gold",gold)

var events := [preload("fireflies.tres"),preload("celestial.tres"),
	preload("events/golden_breeze.tres"),
	preload("events/moonveil.tres"),
	preload("events/starfall.tres"),
	preload("events/spirit_wind.tres"),
	preload("events/aurora_halo.tres"),
	preload("events/sunshower.tres")]
var golden := 0.
var spirit := 0.
var active_event := ""
var mote_color := Color(2.,1.6,.55,.9)
var mote_size := .026
var live_event := ""
signal event_changed(title: String)

func present(state, reduced_flash: bool, visual_hour := -1., origin := Vector3.ZERO):
	phase = (visual_hour if visual_hour>=0 else state.clock.hours())/24.
	conditions = state.weather.values
	wind = state.wind()
	drift = state.drift
	flash = 0. if reduced_flash else state.flash
	lightning.present(state.bolt, flash, state.clock.profile.flash_energy, origin, quality)
	if state.bolt.get("internal",false): flash *= .5
	var charged := clampf(conditions.lightning,0.,1.)
	# Follow the same flash as the bolt, including frozen previews and reduced flashes.
	var pulse := clampf(flash / maxf(.001,state.clock.profile.flash_energy),0.,1.)
	storm_light.visible = pulse > 0.
	storm_light.light_energy = 2.4*pulse*pulse
	env.background_energy_multiplier = 1. - .46*charged + 1.55*pulse*pulse
	storm = charged
	if charged > 0.:
		# Project the world cells onto the cloud layer. This only affects the
		# view of the clouds. The climate has already chosen the discharge.
		var camera := get_viewport().get_camera_3d()
		var eye := origin + (camera.global_position if camera else Vector3.ZERO)
		var zones = state.zones
		var grid: Vector2 = (Vector2(eye.x,eye.z)-zones.offset(drift))/zones.SPACING
		sky.set_shader_parameter("storm_grid",Vector4(grid.x,grid.y,zones.BASE/zones.SPACING,zones.RADIUS/zones.SPACING))
	rain = conditions.rain
	mist = conditions.fog
	wet = state.weather.wet
	clock.seconds = phase*clock.DAY
	var darkness: float = clock.profile.stars.sample(clock.solar_phase())
	var current := ""
	golden = 0.
	spirit = 0.
	var effects := Vector3.ZERO
	mote_color = Color(1.8,1.6,.68,.78)
	mote_size = .026
	for event in events:
		var weight: float = event.strength(conditions,darkness,phase*24.,state.clock.day())
		if weight<=0: continue
		match event.effect:
			1: golden = weight
			2:
				effects.x = weight
				mist = maxf(mist,weight*.32)
			3: effects.y = weight
			4:
				spirit = weight
				wind *= 1.+weight*(1.+.65*sin(state.elapsed*1.3))
			5: effects.z = weight
			6: rain = maxf(rain,weight*.3)
		mote_color = mote_color.lerp(event.color,weight)
		mote_size = lerpf(mote_size,event.size,weight)
		if weight > .5: current = event.title
	sky.set_shader_parameter("sky_events",effects)
	if effects.y+effects.z>0: sky.set_shader_parameter("event_time",state.elapsed)
	RenderingServer.global_shader_parameter_set("highland_veil",effects.x)
	active_event = current
	if visual_hour<0 and live_event!=current:
		live_event = current
		event_changed.emit(current)
	publish_wind(state.elapsed)
	RenderingServer.global_shader_parameter_set("highland_rain",rain)
	RenderingServer.global_shader_parameter_set("forest_wet",wet)
	refresh()

func publish_wind(elapsed: float):
	RenderingServer.global_shader_parameter_set("highland_wind",Vector4(wind.x,wind.y,elapsed,quality))
