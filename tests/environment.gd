extends SceneTree

const Climate = preload("res://sky/climate.gd")
var failed := false

func check(value: bool, label: String):
	if not value:
		failed = true
		push_error(label)

func _initialize():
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
