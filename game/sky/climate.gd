extends RefCounted

var clock = preload("clock.gd").new()

var weather
var elapsed := 0.0
var drift := Vector2.ZERO
var frozen := false
var remote := false
var flash := 0.0
var thunder := -1.0
var bolt := {}
var zones
var listener: Callable
var field
var received_flash := false
signal rumble

func _init(seed_value := 74):
	zones = preload("storm_zones.gd").new(seed_value)
	weather = preload("weather.gd").new(seed_value)

func strike(draw: float):
	var ear: Vector3 = listener.call() if listener.is_valid() else Vector3.ZERO
	bolt = zones.discharge(draw,drift,Vector2(ear.x,ear.z),field)
	flash = clock.profile.flash_energy
	var source: Vector3 = bolt.end if bolt.ground else bolt.start.lerp(bolt.end,.5)
	thunder = maxf(1.,ear.distance_to(source))/343.

func wind() -> Vector2:
	var data: Dictionary = weather.values
	var profile = clock.profile
	var wave := elapsed * float(profile.gust_hz) * TAU
	var strength: float = data.wind + data.gust * (.5 + .5*sin(wave + profile.turbulence*sin(wave*2.7)))
	return Vector2.from_angle(deg_to_rad(profile.breeze + data.direction + sin(wave*.37)*6.)) * strength

func tick(dt: float):
	if frozen: return
	# This frame's delta predates the packet. Present the host's flash
	# before extrapolating it, even after a slow load or a stalled frame.
	if received_flash:
		received_flash = false
		return
	flash = move_toward(flash,0.,dt*2.)
	if flash == 0. and not bolt.is_empty(): bolt = {}
	if thunder > 0:
		thunder -= dt
		if thunder <= 0: rumble.emit()
	clock.tick(dt)
	var draw := -1.
	if remote:
		# Guests only extrapolate the current blend. The host picks its successor.
		weather.interpolate(dt)
		weather.dry(dt)
	else:
		draw = weather.tick(dt,clock.phase())
	elapsed += dt
	drift += wind()*dt*.00125
	if draw >= 0.: strike(draw)
	if weather.values.lightning <= 0.: zones.previous = Vector4.INF

func snapshot() -> Dictionary:
	var data := {"version":1,"time":clock.seconds,"scale":clock.scale,"paused":clock.paused,
		"weather":weather.snapshot(),"elapsed":elapsed,"drift":drift,"next":weather.forecast(clock.phase()),
		"flash":flash,"thunder":thunder}
	if not bolt.is_empty(): data.bolt = bolt.duplicate()
	if zones.previous.is_finite(): data.strike_area = zones.previous
	return data

func restore(data: Dictionary):
	if data.get("version") != 1: return
	clock.seconds = data.time
	clock.scale = data.scale
	clock.paused = data.paused
	elapsed = data.elapsed
	restore_weather(data)

func restore_weather(data: Dictionary):
	drift = data.drift
	flash = data.get("flash",0.)
	thunder = data.get("thunder",-1.)
	bolt = data.get("bolt",{})
	zones.previous = data.get("strike_area",Vector4.INF)
	received_flash = false
	weather.restore(data.weather)

# Keep the frequent RPC below ENet's MTU. Saves retain self-describing dictionaries.
const CHANNELS := ["coverage","density","sunlight","ambient","fog","wind","variation","gust",
	"rain","wetness","lightning","particles","roughness","tint","fog_color","volume","celestial","direction"]

func packet() -> Dictionary:
	var data := snapshot()
	for slot in ["source","target"]:
		var values := []
		for key in CHANNELS: values.append(data.weather[slot][key])
		data.weather[slot] = values
	return data

func receive(data: Dictionary):
	for slot in ["source","target"]:
		var values := {}
		if data.weather[slot].size()!=CHANNELS.size(): return
		for i in CHANNELS.size(): values[CHANNELS[i]] = data.weather[slot][i]
		data.weather[slot] = values
	restore(data)
	received_flash = remote and flash > 0.
