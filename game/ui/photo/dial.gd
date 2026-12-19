extends Control

const CENTER := Vector2(240,240)
const GOLD := Color("e8cf92")
const SEA := Color("73e3d5")
const MILK := Color("f8f3e8")
const QUIET := Color("b8c9d9")
const INK := Color("101d32d8")
const TITLE := preload("../cinzel.ttf")
var selected := 0.
var hovered := -1
var motion := true
var spin: Tween
var pointer := 0.

func _ready():
	size = Vector2(480,480)
	pivot_offset = CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func aim(angle: float):
	var end := pointer + angle_difference(pointer,angle)
	if spin: spin.kill()
	if motion:
		spin = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		spin.tween_method(move_hand,pointer,end,.15)
	else: move_hand(end)

func move_hand(value: float):
	pointer = value
	queue_redraw()

func label(value: String, y: float, height: int, color: Color, decorative := false):
	draw_string(TITLE if decorative else get_theme_default_font(),Vector2(0,y),value,HORIZONTAL_ALIGNMENT_CENTER,480,height,color)

func icon(texture: Texture2D, point: Vector2, width: float, color: Color):
	draw_texture_rect(texture,Rect2(point-Vector2.ONE*width*.5,Vector2.ONE*width),false,color)

func ring():
	draw_circle(CENTER,232,Color("101d3255"))
	draw_circle(CENTER,224,INK)
	draw_arc(CENTER,224,0,TAU,180,GOLD,1.4,true)
	draw_arc(CENTER,217,0,TAU,180,Color("e8cf9266"),1.,true)
	for i in 8:
		var d := Vector2.from_angle(i*PI/4.)
		var p := CENTER+d*224
		draw_colored_polygon(PackedVector2Array([p+d*8,p+d.orthogonal()*4,p-d*8,p-d.orthogonal()*4]),GOLD)
