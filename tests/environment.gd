extends SceneTree

const Climate = preload("res://sky/climate.gd")
var failed := false

func check(value: bool, label: String):
	if not value:
		failed = true
		push_error(label)

func storm_zones():
	var c = Climate.new(74)
	c.weather.force("storm",0.)
	c.weather.automatic = false
	var zones = c.zones
	var start = zones.center(Vector2i.ZERO,c.drift)
	c.tick(1.)
	var motion = zones.center(Vector2i.ZERO,c.drift)-start
	check(motion.length()>0. and motion.normalized().dot(c.wind().normalized())>.999,"zones move downwind")
	c.frozen = true
	var stopped = c.snapshot()
	c.tick(30.)
	check(c.snapshot()==stopped,"frozen storm does not drift")
	c.frozen = false
	c.weather.lightning_in = .001
	var legacy := RandomNumberGenerator.new()
	legacy.state = c.weather.rng.state
	legacy.randf_range(.6,1.45)
	var before_distance := legacy.state
	legacy.randf_range(320.,1450.)
	c.tick(20.)
	check(c.weather.rng.state==legacy.state,"lightning preserves the forecast random stream")
	legacy.state = before_distance
	var replay = Climate.new(74)
	replay.drift = c.drift
	replay.strike(legacy.randf())
	check(replay.bolt==c.bolt,"automatic strikes use the visible cloud drift after a long frame")
	var listener := Vector3(379.,8.,-420.)
	c.listener = func():return listener
	var quadrants := {}
	var cells := {}
	var counts := [0,0,0]
	for i in 100:
		var draw := (i+.5)/100.
		c.strike(draw)
		var hit = c.bolt
		var area = zones.previous
		var cell := Vector2i(int(area.z),int(area.w))
		var core = zones.center(cell,c.drift)
		cells[cell] = true
		for point in [hit.start,hit.end]:
			check(Vector2(point.x,point.z).distance_to(core)<=zones.RADIUS+.001,"endpoints inside storm zone")
		var source: Vector3 = hit.end if hit.ground else hit.start.lerp(hit.end,.5)
		var d := source-listener
		check(is_equal_approx(c.thunder,d.length()/343.),"thunder uses actual strike range")
		quadrants[Vector2(signf(d.x),signf(d.z))] = true
		if i<95: counts[0 if hit.ground else (2 if hit.get("internal",false) else 1)]+=1
		check(var_to_bytes(c.packet()).size()<1250,"storm packet fits MTU")
	check(counts==[50,35,10],"ground, cloud and internal draw ranges")
	check(quadrants.size()==4 and cells.size()>1,"strikes cover multiple zones all around traveler")
	c.strike(.24)
	var first: Vector3 = c.bolt.end
	c.tick(1.)
	var saved = c.snapshot()
	var restored = Climate.new(74)
	restored.listener = c.listener
	restored.restore(saved)
	c.strike(.977)
	restored.strike(.977)
	check(first.distance_to(c.bolt.end)<=32.01 and first!=c.bolt.end,"repeat near the last strike")
	check(restored.bolt==c.bolt and restored.thunder==c.thunder,"reload preserves moving repeat area")
	c.drift += Vector2(2.,-3.)
	c.strike(.977)
	var next_target := Vector2(c.bolt.end.x,c.bolt.end.z)
	var next_cell := Vector2i(int(zones.previous.z),int(zones.previous.w))
	check(c.bolt.ground and next_target.distance_to(zones.center(next_cell,c.drift))<=zones.RADIUS+.001,
		"repeat switches to an active zone after the old one moves out of range")
	check(next_target.distance_to(Vector2(listener.x,listener.z))<=zones.REACH+zones.RADIUS,
		"distant storm cells cannot pull repeats outside the active area")
	c.weather.force("clear",0.)
	c.tick(1.)
	check(not c.snapshot().has("strike_area"),"clear sky forgets old strike area")

func _initialize():
	storm_zones()
	var dial = preload("res://ui/photo/time_wheel.gd")
	var cardinal = [Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT]
	for i in 4:
		check(Vector2.from_angle(dial.angle(i*6)).is_equal_approx(cardinal[i]), "cardinal")
		check(is_equal_approx(dial.hours(cardinal[i]),i*6.), "inverse")
	var world = Climate.new()
	var clock = world.clock
	check(clock.hour() == 6 and clock.day() == 1, "starting dawn")
	for frame in 54000:
		clock.tick(1.0 / 30)
	check(clock.day() == 2 and is_equal_approx(clock.hours(), 6), "1800 second day")
	var rates = [24,60,144]
	for rate in rates:
		var other = Climate.new()
		for frame in rate*75: other.clock.tick(1./rate)
		check(is_equal_approx(other.clock.hours(),7.), "frame rate "+str(rate))
	clock.set_time(23, 59)
	clock.tick(1.25)
	check(clock.day() == 3 and clock.minute() == 0, "midnight")
	clock.paused = true
	clock.tick(500)
	check(clock.hour() == 0, "pause")
	clock.paused = false
	clock.advance(60 * 24 * 50 + 360)
	check(clock.day() == 53 and clock.phase() == "Dawn", "large skip")
	check(abs(clock.sun_direction().y) < .001, "sunrise")
	clock.set_time(18)
	check(abs(clock.sun_direction().y) < .001, "sunset")
	var seen := []
	clock.sunrise_started.connect(func():seen.append("rise"))
	clock.sunset_started.connect(func():seen.append("set"))
	clock.advance(1440.)
	check(seen==["rise","set"],"skip signals")
	var weather = world.weather
	var twin = Climate.new().weather
	check(is_equal_approx(weather.weights("Dawn").values().reduce(func(a,b): return a+b),1.), "weights")
	check(not weather.choose("storm", 1.), "clear cannot storm")
	var duration = weather.remaining
	weather.tick(duration-.01, "Morning")
	check(weather.id == "clear", "hold weather")
	weather.tick(.02, "Morning")
	twin.tick(duration+.01,"Morning")
	check(weather.id == twin.id and weather.id != "clear", "seeded transition")
	weather.force("rain", 20)
	var start = weather.values.rain
	weather.tick(10,"Morning")
	check(weather.values.rain > start and weather.values.rain < 1 and weather.wet > 0, "blend and wet")
	var sample = weather.values.duplicate()
	weather.force("storm", 2)
	check(weather.values == sample, "interruption")
	var clone = Climate.new()
	clone.restore(world.snapshot())
	check(clone.snapshot() == world.snapshot(), "restore mid fade")
	var lightning := []
	var storm = Climate.new()
	storm.weather.force("storm",0)
	storm.weather.automatic=false
	storm.rumble.connect(func(): lightning.append(true))
	storm.tick(20.)
	check(storm.flash>0 and lightning.is_empty(),"light precedes thunder")
	var old_flash = storm.snapshot()
	old_flash.erase("bolt")
	old_flash.erase("strike_area")
	var active = storm.packet()
	check(var_to_bytes(active).size()<1250, "strike fits environment packet")
	clone.remote = true
	clone.receive(bytes_to_var(var_to_bytes(active)))
	check(clone.bolt==storm.bolt and clone.flash==storm.flash, "network restores the active discharge")
	check(clone.zones.previous==storm.zones.previous, "network restores last strike area")
	clone.tick(.25)
	check(clone.flash>0. and not clone.bolt.is_empty(),"a slow frame cannot consume a newly received bolt before drawing")
	clone.remote = false
	var paused = storm.snapshot()
	clone.restore(old_flash)
	check(clone.bolt.is_empty() and clone.flash>0 and not clone.zones.previous.is_finite(), "legacy flash without a bolt")
	clone.restore(paused)
	clone.tick(.25)
	check(clone.bolt.is_empty() and clone.thunder>0 and paused.bolt==storm.bolt, "saved strike expires before thunder")
	storm.tick(5.)
	check(lightning.size()==1,"delayed thunder")
	var packet = world.packet()
	check(var_to_bytes(packet).size()<1250, "environment packet fits MTU")
	clone.receive(packet)
	check(clone.snapshot()==world.snapshot(), "network restores blend")
	weather.force("clear", 0)
	weather.tick(200,"Morning")
	check(weather.wet == 0 and weather.values.rain == 0, "dry")
	print("FAIL" if failed else "PASS environment")
	quit(int(failed))
