extends RefCounted

signal changed(id: String)
signal transition_started(id: String)
signal transition_finished(id: String)
signal intensity_changed(level: float)

const PRESETS := {
	"clear": preload("weather/clear.tres"),
	"partly": preload("weather/partly.tres"),
	"overcast": preload("weather/overcast.tres"),
	"rain": preload("weather/rain.tres"),
	"storm": preload("weather/storm.tres"),
	"fog": preload("weather/fog.tres"),
	"windy": preload("weather/windy.tres"),
	"celestial": preload("weather/celestial.tres"),
}

var rng := RandomNumberGenerator.new()
var id := "clear"
var automatic := true
var remaining := 0.0
var intensity := 1.0
var progress := 1.0
var duration := 0.0
var wet := 0.0
var lightning_in := 1.0
var values: Dictionary = PRESETS["clear"].sample()
var source := {}
var target := {}

func _init(seed_value := 74):
	rng.seed = seed_value
	force("clear", 0.)

func weights(phase: String) -> Dictionary:
	var result := {}
	var total := 0.0
	for key in PRESETS[id].allowed:
		if key == "fog" and id == "clear" and phase in ["Morning","Afternoon"]:
			continue
		var preset = PRESETS[key]
		var weight: float = preset.weight
		if not preset.preferred.is_empty() and not phase in preset.preferred:
			weight *= .08
		if weight > 0:
			result[key] = weight
			total += weight
	for key in result:
		result[key] /= total
	return result

func forecast(phase: String) -> String:
	var state := rng.state
	var roll := rng.randf()
	rng.state = state
	var chances := weights(phase)
	for key in chances:
		roll -= chances[key]
		if roll <= 0: return key
	return id if chances.is_empty() else chances.keys().back()

func choose(key: String, seconds: float) -> bool:
	if key not in PRESETS[id].allowed: return false
	force(key, seconds)
	return true

func force(key: String, seconds: float):
	if not PRESETS.has(key): return
	id = key
	var preset = PRESETS[id]
	remaining = maxf(1.,rng.randf_range(preset.minimum,preset.maximum))
	var data: Dictionary = preset.sample()
	data.direction = rng.randf_range(-preset.variation,preset.variation)
	intensity = 1.
	blend(data, seconds)
	changed.emit(key)

func adjust(level: float, overrides: Dictionary, seconds := .25):
	intensity = clampf(level,0.,1.)
	var data: Dictionary = PRESETS[id].sample()
	var clear: Dictionary = PRESETS["clear"].sample()
	for key in data:
		data[key] = lerp(clear[key],data[key],intensity)
	data.direction = target.direction
	data.merge(overrides,true)
	blend(data,seconds)
	intensity_changed.emit(intensity)

func blend(data: Dictionary, seconds: float):
	source = values.duplicate()
	if not source.has("direction"): source.direction = 0.
	target = data
	duration = seconds
	progress = 0.
	transition_started.emit(id)
	interpolate(0.)

func interpolate(dt: float):
	if progress >= 1.: return
	progress = minf(1.,progress+dt/duration) if duration > 0 else 1.
	var weight := smoothstep(0.,1.,progress)
	for key in target:
		values[key] = lerp(source[key],target[key],weight)
	if progress >= 1.: transition_finished.emit(id)

func dry(dt: float):
	wet = move_toward(wet,values.wetness,dt*(.14 if values.wetness > wet else .012))

# Return the frame's discharge draw so climate can place it after cloud motion.
func tick(delta: float, phase: String) -> float:
	var draw := -1.
	while delta > 0:
		var dt := minf(delta,remaining) if automatic else delta
		interpolate(dt)
		dry(dt)
		lightning_in -= dt*values.lightning/60.
		if lightning_in <= 0:
			lightning_in = rng.randf_range(.6,1.45)
			draw = rng.randf()
		delta -= dt
		if automatic:
			remaining -= dt
			if remaining <= 0:
				var key := forecast(phase)
				rng.randf()
				if not choose(key,PRESETS[key].transition):
					automatic = false
	return draw

const FIELDS := ["id","remaining","intensity","progress","duration","wet","source","target","automatic","lightning_in"]

func snapshot() -> Dictionary:
	var data := {"rng":rng.state}
	for key in FIELDS: data[key] = get(key)
	return data.duplicate(true)

func restore(data: Dictionary):
	if data.get("id") not in PRESETS: return
	rng.state = data.rng
	for key in FIELDS: set(key,data[key])
	values = target.duplicate()
	interpolate(0.)
