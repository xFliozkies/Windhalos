extends Node3D

const StormZones=preload("storm_zones.gd")
const FLASH_DURATION=.36
var bolt=preload("climate_bolt.gd").new()
var zones: StormZones
var strike={}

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
	strike.clear()
	bolt.hide()
	flash.light_energy=0.
	sky.env.background_energy_multiplier=1.

func reset_zones(seed_number: int):
	zones=StormZones.new(seed_number)
	rng.seed=seed_number

func trigger_strike(game):
	if not zones or not game.world:return
	var observer=Vector2(game.mx(),game.mz())
	strike=zones.discharge(rng.randf(),game.sky.cloud_drift,observer,game.world.field)
	var sound_point: Vector3=strike.end if strike.ground else strike.start.lerp(strike.end,.5)
	var listener=Vector3(observer.x,game.pilot.position.y,observer.y)
	flash_left=FLASH_DURATION
	thunder_left=sound_point.distance_to(listener)/343.+.12

func update(dt,game,allow_strikes=true):
	if not active:
		if flash_left<=0. and thunder_left<=0.:return
	else:
		strength=move_toward(strength,1.,dt)
		if allow_strikes:next_strike-=dt
		if next_strike<=0.:
			trigger_strike(game)
			next_strike=rng.randf_range(5.,13.)
	if thunder_left>0.:
		thunder_left-=dt
		if thunder_left<=0.:
			game.music.play("thunder",.82,rng.randf_range(.75,1.))
	flash_left=maxf(0.,flash_left-dt)
	var pulse=0. if game.prefs.flashes else flash_left/FLASH_DURATION
	if strike.get("internal",false):pulse*=.58
	var origin=Vector3(game.mx()-game.pilot.position.x,0.,game.mz()-game.pilot.position.z)
	var bolt_remaining=flash_left if not game.prefs.flashes and flash_left<FLASH_DURATION-.05 else 0.
	bolt.present(strike,bolt_remaining,FLASH_DURATION,origin,game.sky.quality)
	flash.light_energy=2.4*pulse*pulse
	game.sky.env.background_energy_multiplier=1.-.46*strength+1.55*pulse*pulse
