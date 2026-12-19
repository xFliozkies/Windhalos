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
var foot=0.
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
		p.play()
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
func update(dt,pos,sky,speed,material,awake,forest=false,storm=false):
	for n in ["wind","surf","rain"]:
		var intensity={"wind":.29+minf(speed*.028,.49)+sky.rain*.19,"surf":(.14 if forest else .58)*(1.-smoothstep(.66,6.7,pos.y)),"rain":sky.rain*(.78 if storm else .53)}[n]
		loops[n].volume_db=lerpf(loops[n].volume_db,linear_to_db(maxf(.0001,volume*intensity)),minf(1.,dt*3.5))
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
	thunder=5. if storm else thunder-dt
	if not storm and thunder<0 and sky.rain>.72:
		play("thunder",.44,randf_range(.7,1.))
		thunder=randf_range(19.,47.)
	if awake and speed>.6:
		foot+=speed*dt
		if foot>1.84:
			play(material,.31,randf_range(.79,1.17))
			foot=0.
