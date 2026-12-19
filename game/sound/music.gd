extends Node
var volume=.62
var theme=.52
var loops={}
var sounds={}
var song=[0,7,12,14,19,16,14,7,0,4,9,7,-3,4,7,12]
var note=0
var wait=2.
var chirp=2.
var mix := {}
var storm := AudioStreamPlayer.new()
var chime := 0.0
var forest_mix := 0.0

func gain(key: String) -> float:
	return mix.get(key,100)*.01

func thunder():
	storm.pitch_scale = randf_range(.74,1.)
	storm.volume_db = linear_to_db(maxf(.00001,.52*volume*gain("thunder")))
	storm.play()

var foot=0.
func _ready():
	for n in ["wind","surf","rain","bird0","bird1","bird2","bird3","lyre","halo","thunder","grass","grit","wade"]:
		sounds[n]=load("res://sound/"+n+".wav")
	sounds.creak=wood_sound(false)
	sounds.thud=wood_sound(true)
	sounds.brush=foliage_brush()
	add_child(storm)
	storm.stream = sounds.thunder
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

static func foliage_brush() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 7343
	var data := PackedByteArray()
	var n := 20400
	data.resize(n*2)
	var low := 0.
	var mid := 0.
	var high := 0.
	var flutter := 0.
	var next := 0
	var decay := .995
	for i in n:
		var t := float(i)/wav.mix_rate
		var noise := rng.randf_range(-1.,1.)
		low += .055*(noise-low)
		mid += .32*(noise-mid)
		high += .76*(noise-high)
		if i>=next:
			flutter = rng.randf_range(.28,1.)
			decay = rng.randf_range(.991,.998)
			next = i+rng.randi_range(120,1100)
		flutter *= decay
		var sweep := smoothstep(0.,.075,t)*(1.-smoothstep(.13,.85,t))
		var brush := (mid-low)*(.52+.42*flutter)
		var leaves := (high-mid)*(.15+.91*flutter)
		data.encode_s16(i*2,roundi(28700.*tanh(brush+leaves)*sweep))
	wav.data = data
	return wav

static func wood_sound(impact: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341 if impact else 7342
	var n := 16800 if impact else 15600
	var data := PackedByteArray()
	data.resize(n*2)
	var cracks := [0.,.041,.112,.187,.305] if impact else [0.,.123,.205,.307,.358,.393,.438,.458,.474]
	var k := 0
	var low := 0.
	var mid := 0.
	var phase := 0.
	for i in n:
		var t := float(i)/wav.mix_rate
		if k+1<cracks.size() and t>=cracks[k+1]: k+=1
		var age: float = t-cracks[k]
		var noise := rng.randf_range(-1.,1.)
		low += .035*(noise-low)
		mid += .38*(noise-mid)
		var snap := (.55*(noise-mid)+1.3*(mid-low))*exp(-age*83.)
		snap += .31*sin(TAU*(224.+37.*k)*age)*exp(-age*44.)
		var sample: float
		if impact:
			var pulse := TAU*(53.*t+.63*(1.-exp(-t*64.)))
			sample = (.65*sin(pulse)+.25*sin(1.84*pulse)+2.7*low)*exp(-t*8.)
			sample += .65*snap*exp(-t*5.)
		else:
			phase += TAU*(148.+92.*t+11.*sin(39.*t)+26.*low)/wav.mix_rate
			var strain := (.17*sin(phase)+.09*sin(phase*2.13)+low)*(.68+.32*sin(86.*t+sin(t*43.)))
			sample = strain*smoothstep(0.,.35,t)*(1.-smoothstep(.45,.5,t))
			sample += snap*(.11+.55*t+(.65 if k==cracks.size()-1 else 0.))
		var envelope := minf(1.,t*400.)*minf(1.,(n-1-i)/480.)
		data.encode_s16(i*2,roundi(30600.*tanh(sample)*envelope))
	wav.data = data
	return wav

func update(dt,pos,sky,speed,material,awake,forest=false):
	forest_mix = move_toward(forest_mix,float(forest),dt*.35)
	var daylight := smoothstep(-.16,.16,sin((sky.phase-.25)*TAU))
	var breeze: float = .29+minf(speed*.028,.49)+sky.wind.length()*.15
	fade("wind",breeze*lerpf(.78,1.,daylight),dt,sky)
	fade("surf",lerpf(.58,.14,forest_mix)*(1.-smoothstep(.66,6.7,pos.y)),dt,sky)
	fade("rain",sky.rain*.59,dt,sky)
	wait-=dt
	if wait<0:
		play("lyre",randf_range(.092,.18),pow(2.,(song[note%16]-12.)/12.))
		note+=1
		wait=randf_range(.7,2.2)+(randf_range(6.,15.) if note%5==0 else 0.)
	chirp-=dt
	if chirp<0 and sky.rain<.1:
		var bird := "bird"+str(randi()%4)
		var pitch := lerpf(1.78,randf_range(.77,1.12),daylight) if sky.phase>=.25 and sky.phase<=.75 else 1.78
		play(bird,lerpf(.072,.14,daylight)*gain("birds"),pitch,pos+Vector3(randf_range(-14,14),6,randf_range(-14,14)))
		chirp=randf_range(lerpf(2.6,1.2,forest_mix),lerpf(8.2,4.,forest_mix))
	chime-=dt
	if chime<=0 and sky.conditions.get("celestial",0.)>.1:
		play("halo",.16*sky.conditions.celestial*gain("celestial"),.63)
		chime=6.
	if awake and speed>.6:
		foot+=speed*dt
		if foot>1.84:
			play(material,.31,randf_range(.79,1.17))
			foot=0.

func fade(key: String, intensity: float, dt: float, sky):
	var level: float = volume*intensity*gain(key)*sky.conditions.get("volume",1.)
	loops[key].volume_db = lerpf(loops[key].volume_db,linear_to_db(maxf(.0001,level)),1.-exp(-dt*3.5))
