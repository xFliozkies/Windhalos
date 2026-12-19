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

func update(dt,game,allow_strikes=true):
	if not active:return
	strength=move_toward(strength,1.,dt)
	if allow_strikes:next_strike-=dt
	if next_strike<=0.:
		var camera=game.cam
		var heading=camera.rotation.y+rng.randf_range(-.63,.63)
		var distance=rng.randf_range(70.,130.)
		var target=camera.position+Vector3.FORWARD.rotated(Vector3.UP,heading)*distance
		var offset=target-game.pilot.position
		target.y=maxf(0.,game.world.field.height(game.mx()+offset.x,game.mz()+offset.z))
		bolt.position=Vector3.ZERO
		bolt.strike(camera,target,rng)
		next_strike=rng.randf_range(5.,13.)
		flash_left=.36
		thunder_left=distance/343.+.12
	if thunder_left>0.:
		thunder_left-=dt
		if thunder_left<=0.:
			game.music.play("thunder",.82,rng.randf_range(.75,1.))
	var pulse=flash_left/.36
	bolt.visible=flash_left<.31 and flash_left>.06
	flash.light_energy=2.4*pulse*pulse
	game.sky.env.background_energy_multiplier=1.-.46*strength+1.55*pulse*pulse
	flash_left=maxf(0.,flash_left-dt)
