extends Resource

@export var title: String
@export var enabled := true
@export_enum("Motes","Golden","Moonveil","Starfall","Spirit","Aurora","Sunshower") var effect := 0
@export_range(0,24) var peak := 0.
@export_range(0,12) var radius := 0.
@export_range(1,60) var every_days := 1
@export var clear_only := false
@export var weather_id: String
@export var night_only: bool
@export var color: Color
@export var size := .04

func strength(weather: Dictionary, darkness: float, hour: float, day: int) -> float:
	if not enabled: return 0.
	var offset := wrapf(hour-peak,-12.,12.)
	if radius>0 and (day+roundi((hour-peak-offset)/24.))%every_days!=0: return 0.
	var amount: float = darkness if night_only else 1.
	if weather_id != "": amount *= weather.get(weather_id,0.)
	if radius>0: amount *= 1.-smoothstep(radius*.45,radius,absf(offset))
	if clear_only: amount *= 1.-smoothstep(.18,.53,float(weather.coverage))
	return amount
