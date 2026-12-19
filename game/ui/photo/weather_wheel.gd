extends "dial.gd"

const PRESETS = preload("../../sky/weather.gd").PRESETS
const SLICE := TAU/8.
var intensity := 1.

static func pick(offset: Vector2) -> int:
	return posmod(roundi((offset.angle()+PI/2.)/SLICE),8)

func _draw():
	ring()
	var presets := PRESETS.values()
	for i in presets.size():
		var a := i*SLICE-PI/2.
		var chosen := i == int(selected)
		if chosen or hovered == i:
			draw_arc(CENTER,170,a-.38,a+.38,32,Color("32757bc4") if chosen else Color("456078b0"),88,true)
		var d := Vector2.from_angle(a-.39)
		draw_line(CENTER+d*126,CENTER+d*215,Color("e8cf9288"),1,true)
		icon(presets[i].icon,CENTER+Vector2.from_angle(a)*171,54 if chosen else 46,Color("a8fff0") if chosen else MILK)
	draw_arc(CENTER,216,pointer-.36,pointer+.36,36,SEA,5,true)
	draw_arc(CENTER,124,0,TAU,120,GOLD,1,true)
	draw_arc(CENTER,118,-PI/2.,TAU*intensity-PI/2.,120,SEA,2,true)
	var preset = presets[int(selected)]
	icon(preset.icon,CENTER+Vector2.UP*67,47,GOLD)
	label(preset.title,235,23,MILK)
	label("%d%%" % roundi(intensity*100),275,29,SEA)
	label(preset.description,309,16,QUIET)
