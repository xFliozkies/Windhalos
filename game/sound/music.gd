extends Node
var volume=.62
var theme=.52
var loops={}
var sounds={}
var song=[0,7,12,14,19,16,14,7,0,4,9,7,-3,4,7,12]
var note=0
var wait=2.
var chirp=2.
var thunder=5.
var shore_position=Vector2.INF
var shore_field=0
var shore_timer=0.
var shore_level=0.
func _ready():
	for n in ["wind","surf","rain","bird0","bird1","bird2","bird3","lyre","halo","thunder","grass","grit","wade"]:
		sounds[n]=load("res://sound/"+n+".wav")
	for k in ["wind","surf","rain"]:
		var p=AudioStreamPlayer.new()
		add_child(p)
		p.stream=sounds[k]
		p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		p.stream.loop_end=roundi(p.stream.get_length()*p.stream.mix_rate)
		p.volume_db=-70
		if k=="wind":p.play()
		loops[k]=p
func play(n:String,strength:float,pitch:float,where:Vector3=Vector3.INF):
	var p=AudioStreamPlayer.new() if where==Vector3.INF else AudioStreamPlayer3D.new()
	add_child(p)
	if where!=Vector3.INF:
		p.position=where
		p.unit_size=7.
	p.stream=sounds[n]
	p.volume_db=linear_to_db(maxf(.00001,strength*(theme if n=="lyre" else volume)))
	p.pitch_scale=pitch
	p.finished.connect(p.queue_free)
	p.play()

func shore_gain(dt:float,field,point:Vector2,y:float)->float:
	if y>=6.7:return 0.
	shore_timer-=dt
	# Reuse stationary samples, but refresh immediately on travel or a new seed.
	var moved=point.distance_squared_to(shore_position)
	if shore_field!=field.get_instance_id() or moved>64. or (shore_timer<=0. and moved>=.0625):
		shore_position=point
		shore_field=field.get_instance_id()
		shore_timer=.2
		shore_level=nearby_water(field,point.x,point.y)
	return shore_level*(1.-smoothstep(.66,6.7,y))

func nearby_water(field,x,z):
	# Sample the lake plane in map coordinates, independent of origin shifts.
	if field.height(x,z)<0.:return 1.
	for radius in [1.,3.,6.,9.,12.,15.]:
		for i in 12:
			var offset=Vector2.from_angle(TAU*i/12.)*radius
			if field.height(x+offset.x,z+offset.y)<0.:
				return 1.-smoothstep(1.,16.,radius)
	return 0.

func wind_gain(pos:Vector3,rain:float,flow:float,forest:bool)->float:
	# Follow the local gust pattern in canopy/leaf.gdshader.
	var gust=sin(Time.get_ticks_msec()*.0017-pos.x*.69-pos.z*.24)
	var exposure=smoothstep(12.,120.,pos.y)
	var breeze=lerpf(.045,.15,exposure)*(1.+.12*gust)
	if forest:breeze*=.7
	# Mix ambient wind and air rushing past the wings by sound power.
	return Vector2(breeze+rain*.09,.52*flow).length()

func fade_loop(player:AudioStreamPlayer,strength:float,weight:float):
	var target=linear_to_db(maxf(.0001,volume*strength))
	player.volume_db=lerpf(player.volume_db,target,weight)

func fade_surface(player:AudioStreamPlayer,strength:float,dt:float):
	if strength>0. and not player.playing:player.play()
	fade_loop(player,strength,minf(1.,dt*3.5))
	if strength==0. and player.playing and player.volume_db<=-65.:
		player.stop()

func update(dt,pos,sky,airspeed,forest,shore,surface_distance):
	var surf=(.14 if forest else .58)*shore
	# Nearby impacts fall away with clearance. Weather still affects wind aloft.
	var proximity=(1.-smoothstep(8.,14.,surface_distance))/(1.+.08*surface_distance*surface_distance)
	# Cruise is 12 m/s, fast flight 21 m/s and a steep dive about 30 m/s.
	var flow=clampf(airspeed/30.,0.,1.)
	var wind=wind_gain(pos,sky.rain,flow,forest)
	var response=1.-exp(-dt*3.5)
	if flow>0. or loops.wind.pitch_scale>1.:
		var pitch=lerpf(loops.wind.pitch_scale,1.+.18*flow,response)
		loops.wind.pitch_scale=1. if pitch<1.0001 else pitch
	fade_loop(loops.wind,wind,response if flow>0. else 1.-exp(-dt*1.8))
	fade_surface(loops.surf,surf,dt)
	fade_surface(loops.rain,sky.rain*.53*proximity,dt)
	wait-=dt
	if wait<0:
		play("lyre",randf_range(.092,.18),pow(2.,(song[note%16]-12.)/12.))
		note+=1
		wait=randf_range(.7,2.2)+(randf_range(6.,15.) if note%5==0 else 0.)
	chirp-=dt
	if chirp<0 and sky.rain<.1:
		var night=sky.phase<.25 or sky.phase>.75
		play("bird"+str(randi()%4),.072 if night else .14,1.78 if night else randf_range(.77,1.12),pos+Vector3(randf_range(-14,14),6,randf_range(-14,14)))
		chirp=randf_range(1.2,4.) if forest else randf_range(2.6,8.2)
	thunder-=dt
	if thunder<0 and sky.rain>.72:
		play("thunder",.44,randf_range(.7,1.))
		thunder=randf_range(19.,47.)
