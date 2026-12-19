extends Resource

@export var icon: Texture2D
@export var preferred: PackedStringArray
@export var transition := 22.0
@export var volume := 1.0
@export var id: String
@export var title: String
@export var description: String
@export var weight: float
@export var minimum: float
@export var maximum: float
@export var allowed: PackedStringArray
@export var coverage: float
@export var density: float
@export var sunlight: float
@export var ambient: float
@export var fog: float
@export var wind: float
@export var variation: float
@export var gust: float
@export var rain: float
@export var wetness: float
@export var lightning: float
@export var particles: float
@export var roughness: float
@export var tint: Color
@export var fog_color: Color

func sample() -> Dictionary:
	return {
		"coverage": coverage,
		"density": density,
		"sunlight": sunlight,
		"ambient": ambient,
		"fog": fog,
		"wind": wind,
		"variation": variation,
		"gust": gust,
		"rain": rain,
		"wetness": wetness,
		"lightning": lightning,
		"particles": particles,
		"roughness": roughness,
		"tint": tint,
		"fog_color": fog_color,
		"volume": volume,
		"celestial": float(id == "celestial"),
	}
