extends SceneTree

class Coast:
	var samples=0
	func height(x,_z):
		samples+=1
		return x

var failures=0

func check(ok,message):
	if not ok:
		push_error(message)
		failures+=1

func _initialize():
	run.call_deferred()

func run():
	var music=preload("res://sound/music.gd").new()
	root.add_child(music)
	music.wait=100.
	music.chirp=100.
	var coast=Coast.new()
	var sky={"rain":0.,"phase":.4}
	var last=2.
	for x in [-1.,4.,7.,10.,13.,15.]:
		var gain=music.shore_gain(.21,coast,Vector2(x,0),.4)
		check(gain<last and gain>=0.,"Surf should fade with distance")
		last=gain
		for frame in 60:music.update(.02,Vector3.ZERO,sky,0.,false,gain)
		check(music.loops.surf.playing==(x<15.),"Unexpected surf playback at %s m"%x)
	var count=coast.samples
	music.shore_gain(1.,coast,Vector2(15,0),.4)
	check(count==coast.samples,"Stationary listener resampled terrain")
	check(music.shore_gain(.01,coast,Vector2.ZERO,8.)==0.,"Surf audible at altitude")
	check(music.shore_gain(.01,coast,Vector2.ZERO,.4)==1.,"Travel kept stale surf")

	var peak=Vector3.UP*150.
	check(music.wind_gain(peak,0.,0.,false)>music.wind_gain(Vector3.ZERO,0.,0.,false),"Missing mountain wind")
	var previous=-100.
	for speed in [0.,12.,21.,30.,0.]:
		for frame in 180:
			var before=music.loops.wind.pitch_scale
			music.update(1./60.,peak,sky,speed,false,0.)
			check(absf(music.loops.wind.pitch_scale-before)<.011,"Abrupt wind pitch change")
		var wind=music.loops.wind
		if speed>0.:check(wind.volume_db>previous,"Wind should rise with speed")
		else:check(wind.pitch_scale==1.,"Flight pitch persisted on foot")
		previous=wind.volume_db
	for player in music.loops.values():player.stop()
	music.queue_free()
	# Let the audio thread release queued streams before the tree shuts down.
	await create_timer(.25).timeout
	if failures==0:print("PASS shore and flight ambience")
	quit(int(failures>0))
