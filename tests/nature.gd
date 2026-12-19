extends SceneTree

var failures=0

func check(ok,label):
	if not ok:
		push_error(label)
		failures+=1

# Follow the playing sound through its actual mixer sends, including Ambience.
func gain(player):
	var level=1.
	var bus=AudioServer.get_bus_index(player.bus)
	while bus>0:
		if AudioServer.is_bus_mute(bus):return 0.
		level*=db_to_linear(AudioServer.get_bus_volume_db(bus))
		bus=AudioServer.get_bus_index(AudioServer.get_bus_send(bus))
	return level

func _initialize():
	run.call_deferred()

func run():
	var game=preload("res://main.tscn").instantiate()
	game.args=PackedStringArray(["low"])
	# Older settings used different keys and dictionary order.
	game.prefs.mix={"thunder":100,"surf":40,"wind":100,"insects":20}
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var m=game.music
	game.ui.page("nature")
	check(is_equal_approx(gain(m.loops.surf),.28),"Lost saved surf level")
	check(is_equal_approx(gain(m.loops.rain),.7),"Missing settings should default to 100%")
	var wheel=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	wheel.position=Vector2(150,game.ui.top+game.ui.gap*game.ui.rows.find("Water"))
	game.ui.handle(wheel)
	check(is_equal_approx(gain(m.loops.surf),.315),"Scroll up over Water should raise its level")
	var sky={"rain":1.,"storm":1.,"phase":.4,"conditions":{"celestial":1.}}
	m.update(.1,Vector3.ZERO,sky,0.,false,1.,0.)
	var mist=m.get_child(-1)
	check(mist is AudioStreamPlayer and mist.stream==m.sounds.halo,"Missing Celestial Mist chime")
	check(is_equal_approx(gain(mist),.14),"Lost saved sixth slider")
	for label in ["Water","Celestial Mist"]:
		game.ui.index=game.ui.rows.find(label)
		for step in 20:game.ui.activate(1)
	m.play("bird2",1.,1.,Vector3.UP)
	var bird=m.get_child(-1)
	m.play("thunder",1.,1.)
	var thunder=m.get_child(-1)
	m.play("lyre",1.,1.)
	var lyre=m.get_child(-1)
	m.play("halo",1.,1.)
	var bell=m.get_child(-1)
	m.play("wade",1.,1.)
	var wade=m.get_child(-1)
	var sources={"Wind":m.loops.wind,"Rain":m.loops.rain,"Water":m.loops.surf,
		"Birds":bird,"Thunder":thunder,"Celestial Mist":mist}
	for label in sources:
		game.ui.index=game.ui.rows.find(label)
		for step in 10:game.ui.activate(-1)
		for other in sources:
			var expected=.35 if label==other else .7
			check(is_equal_approx(gain(sources[other]),expected),label+" at 50% affected "+other+" incorrectly")
		for step in 10:game.ui.activate(-1)
		check(gain(sources[label])==0.,label+" at zero should be silent")
		check((gain(wade)==0.)==(label=="Water"),"Wading should follow Water")
		check(is_equal_approx(gain(bell),.7) and is_equal_approx(gain(lyre),.45),"Bell or music changed with "+label)
		for step in 20:game.ui.activate(1)
	game.prefs.sound=0
	game.apply_prefs()
	for player in sources.values():check(gain(player)==0.,"Ambience mute missed "+player.bus)
	check(is_equal_approx(gain(lyre),.45),"Music should be independent of Ambience")
	game.prefs.music=0
	game.apply_prefs()
	check(gain(lyre)==0.,"Music mute missed the lyre")
	if failures==0:print("PASS nature sounds")
	await game.shutdown()
	quit(int(failures>0))
