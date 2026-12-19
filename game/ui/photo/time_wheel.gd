extends "dial.gd"

const ICONS := [preload("icons/moon.svg"),preload("icons/dawn.svg"),preload("icons/clear.svg"),preload("icons/sunset.svg")]
@export var step_minutes := 15
var original := 0.
var phase := ""

static func angle(hour: float) -> float:
	return hour/24.*TAU+PI/2.

static func hours(offset: Vector2) -> float:
	return fposmod((offset.angle()-PI/2.)/TAU*24.,24.)

static func display(hour: float) -> String:
	var minute := floori(hour*60.+.00001)%1440
	return "%02d:%02d" % [minute/60,minute%60]

func pick(offset: Vector2) -> float:
	return fposmod(snappedf(hours(offset)*60.,step_minutes)/60.,24.)

func _draw():
	ring()
	draw_arc(CENTER,124,0,TAU,128,Color("e8cf9266"),1.,true)
	for i in 96:
		var d := Vector2.from_angle(angle(i*.25))
		var major := i%4==0
		draw_line(CENTER+d*207,CENTER+d*(190 if major else 201),GOLD if major else QUIET,2 if major else 1,true)
		if i%24==0: icon(ICONS[i/24],CENTER+d*156,42,GOLD)
		elif i%8==0:
			draw_string(get_theme_default_font(),CENTER+d*166+Vector2(-19,6),str(i/4),HORIZONTAL_ALIGNMENT_CENTER,38,17,QUIET)
	var a := angle(original)
	draw_arc(CENTER,214,a,a+fposmod(pointer-a,TAU),120,SEA,4,true)
	draw_circle(CENTER+Vector2.from_angle(a)*214,5,GOLD)
	var dir := Vector2.from_angle(pointer)
	var tip := CENTER+dir*210
	draw_colored_polygon(PackedVector2Array([tip,CENTER+dir*112+dir.orthogonal()*11,CENTER+dir*136,CENTER+dir*116-dir.orthogonal()*7]),SEA)
	draw_circle(tip,18,Color("73e3d540"))
	draw_circle(tip,10,SEA)
	draw_circle(tip,5,MILK)
	label(phase.to_upper(),194,17,GOLD,true)
	label(display(selected),258,48,MILK)
	label("World  "+display(original),302,17,QUIET)
