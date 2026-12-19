extends Node3D

var sun=DirectionalLight3D.new()
var env=Environment.new()
var sky=ShaderMaterial.new()
var water=ShaderMaterial.new()
var lake=MeshInstance3D.new()
var phase=.37
var rain=0.
var mist=0.
var storm=0.
var aurora=0.
var rainbow=0.
var wind=Vector2(.4,.15)
var quality=3
var mountains=false

func _ready():
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	add_child(sun)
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
	lake.mesh=PlaneMesh.new()
	lake.mesh.size=Vector2(3600,3600)
	lake.material_override=water
	lake.cast_shadow=0
	add_child(lake)
	refresh()

func refresh():
	var a=(phase-.24)*TAU
	var day=smoothstep(-.12,.2,sin(a))
	var gold=(1.-smoothstep(.04,.64,sin(a)))*day
	var light=Vector3(cos(a),sin(a)*.87,-.47).normalized()
	if light.y<0:light=Vector3(light.x,-light.y,.47).normalized()
	sun.look_at(light*-1.)
	var cloudiness=maxf(rain,mist*.63)
	sun.light_color=Color("b6ccff").lerp(Color("fff1d2").lerp(Color("ff9747"),gold),day)
	sun.light_energy=lerpf(.18,1.53,day)*(1.-cloudiness*.8)*(1.-storm*.45)
	env.ambient_light_color=Color("829cfa").lerp(Color("a7caff").lerp(Color("e3b5d4"),gold),day)
	env.ambient_light_energy=lerpf(.21,.56-gold*.24,day)
	# Keep valley mist near the lake without obscuring the landscape from above.
	var camera=get_viewport().get_camera_3d()
	var altitude=camera.global_position.y if camera else 0.
	var above_valley=smoothstep(12.,80.,altitude)
	var valley_mist=mist*lerpf(1.,.10,above_valley)
	env.fog_density=(.000034 if mountains else lerpf(.0037,.0022,above_valley))+valley_mist*.018+rain*.004+storm*.005
	env.fog_light_color=Color("475e9b").lerp(Color("99cdf9").lerp(Color("ffb690"),gold),day)
	if mountains:env.fog_light_color=env.fog_light_color.lerp(Color("939fd9"),day*.74)
	sun.light_color=sun.light_color.lerp(Color("cad8eb"),rain*.24)
	env.ambient_light_color=env.ambient_light_color.lerp(Color("a1b6cc"),rain*.19)
	env.fog_light_color=env.fog_light_color.lerp(Color("96b3cc"),rain*.17)
	env.fog_light_energy=lerpf(.32,1.-.34*cloudiness,day)
	env.volumetric_fog_enabled=quality>=3
	env.volumetric_fog_density=.0017+valley_mist*.008
	env.volumetric_fog_length=74.
	env.volumetric_fog_sky_affect=.28
	env.volumetric_fog_albedo=Color("e0efff")
	env.volumetric_fog_ambient_inject=.17
	env.volumetric_fog_anisotropy=.65
	var sky_storm=clampf(rain,0.,1.)
	var water_storm=rain+storm*.35 if storm>0. else rain
	sky.set_shader_parameter("day",day)
	sky.set_shader_parameter("storm",sky_storm)
	sky.set_shader_parameter("thunder",clampf(storm,0.,1.))
	sky.set_shader_parameter("sun",light)
	sky.set_shader_parameter("gold",gold)
	sky.set_shader_parameter("aurora",aurora)
	sky.set_shader_parameter("rainbow",clampf(rainbow,0.,1.))
	water.set_shader_parameter("day",day)
	water.set_shader_parameter("storm",water_storm)
	water.set_shader_parameter("sun",light)
	water.set_shader_parameter("gold",gold)
