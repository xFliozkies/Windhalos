extends Node3D

var bolt=preload("lightning.gd").new()
var flash=DirectionalLight3D.new()
var rng=RandomNumberGenerator.new()
var active=false
var strength=0.
var next_strike=1.6
var flash_left=0.
var thunder_left=0.

func _ready():
	add_child(bolt)
	bolt.hide()
	add_child(flash)
	flash.rotation_degrees=Vector3(-65.,30.,0.)
	flash.light_color=Color("ccddff")
	flash.light_energy=0.

func clear(sky):
	active=false
	strength=0.
	next_strike=1.6
	flash_left=0.
	thunder_left=0.
	bolt.hide()
	flash.light_energy=0.
	sky.env.background_energy_multiplier=1.

func _fire_bolt(game,s_rng):
	var camera=game.cam
	var heading=camera.rotation.y+s_rng.randf_range(-.63,.63)
	var distance=s_rng.randf_range(70.,130.)
	var target=camera.position+Vector3.FORWARD.rotated(Vector3.UP,heading)*distance
	var offset=target-game.pilot.position
	target.y=maxf(0.,game.world.field.height(game.mx()+offset.x,game.mz()+offset.z))
	bolt.position=Vector3.ZERO
	if camera.is_inside_tree() and bolt.is_inside_tree():
		bolt.strike(camera,target,s_rng)
	flash_left=.36
	thunder_left=distance/343.+.12

func trigger_strike(game,seed_val=0):
	if not game or not game.cam or not game.world:return
	var s_rng=rng
	if seed_val!=0:
		s_rng=RandomNumberGenerator.new()
		s_rng.seed=seed_val
	_fire_bolt(game,s_rng)

func update(dt,game,allow_strikes=true):
	if not active:
		if flash_left<=0. and thunder_left<=0.:return
	else:
		strength=move_toward(strength,1.,dt)
		if allow_strikes:next_strike-=dt
		if next_strike<=0.:
			_fire_bolt(game,rng)
			next_strike=rng.randf_range(5.,13.)
	if thunder_left>0.:
		thunder_left-=dt
		if thunder_left<=0.:
			game.music.play("thunder",.82,rng.randf_range(.75,1.))
	flash_left=maxf(0.,flash_left-dt)
	var pulse=flash_left/.36
	bolt.visible=flash_left<.31 and flash_left>.06
	flash.light_energy=2.4*pulse*pulse
	game.sky.env.background_energy_multiplier=1.-.46*strength+1.55*pulse*pulse
