extends Resource

@export_range(1, 86400) var day_seconds := 1800.0
@export_range(0, 24) var start_hour := 6.0
@export var running := true
@export var phases := {"Midnight": 0, "Dawn": 5, "Morning": 7, "Afternoon": 12, "Sunset": 17, "Night": 19}
@export_range(1, 11) var sunrise := 6.0
@export_range(13, 23) var sunset := 18.0
@export_range(-180, 180) var azimuth := -23.0
@export_range(-80, 80) var tilt := -25.0
@export_range(0, 2) var moon_brightness := 1.0
@export var moon_disc := true
@export_group("Wind")
@export var breeze := 16.0
@export var gust_hz := .09
@export var turbulence := .18
@export var rain_speed := 25.0
@export var flash_energy := .38
@export_group("Light")
@export var sun: Gradient
@export var moon: Gradient
@export var ambient: Gradient
@export var horizon: Gradient
@export var zenith: Gradient
@export var fog: Gradient
@export var sun_energy: Curve
@export var moon_energy: Curve
@export var ambient_energy: Curve
@export var fog_density: Curve
@export var stars: Curve
@export var clouds: Curve
@export var exposure: Curve
@export var shadows: Curve
