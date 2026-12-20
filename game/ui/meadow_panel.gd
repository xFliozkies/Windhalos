extends PanelContainer

# Shader defaults live in project.godot. Only explicit saves write local overrides.
const CONTROLS={
	"meadow_ground":["Ground pattern",0.,1.],
	"meadow_contrast":["Patch contrast",0.,1.],
	"meadow_scale":["Patch size",3.,32.],
	"meadow_relief":["Blade relief",0.,1.],
	"meadow_roots":["Root shade",0.,.85],
	"meadow_brightness":["Brightness",.5,1.5],
	"meadow_wind":["Wind strength",0.,1.5],
	"meadow_glint":["Wind shimmer",0.,1.5],
}
const GOLD=Color("ffd783")
const CREAM=Color("fff5de")
const QUIET=Color("bad2d0")
var sliders={}
var status=Label.new()
var path:String

func _ready():
	hide()
	path=get_parent().game.shelf+"meadow.cfg"
	theme=Theme.new()
	theme.default_font=preload("manrope.ttf")
	theme.default_font_size=18
	var fill=StyleBoxFlat.new()
	fill.bg_color=Color("70c8ae")
	fill.set_corner_radius_all(4)
	theme.set_stylebox("grabber_area","HSlider",fill)
	theme.set_stylebox("grabber_area_highlight","HSlider",fill)
	theme.set_color("font_color","Button",CREAM)
	var box=StyleBoxFlat.new()
	box.bg_color=Color("091d28f2")
	box.set_corner_radius_all(14)
	box.set_content_margin_all(24)
	box.set_border_width_all(1)
	box.border_color=Color("91c5bd65")
	add_theme_stylebox_override("panel",box)
	var list=VBoxContainer.new()
	list.add_theme_constant_override("separation",9)
	add_child(list)
	var heading=label(list,"Meadow",CREAM)
	heading.add_theme_font_override("font",preload("cinzel.ttf"))
	heading.add_theme_font_size_override("font_size",30)
	label(list,"G   Close     ·     T   Time     ·     V   Weather",QUIET)
	list.add_child(HSeparator.new())
	for key in CONTROLS:
		var spec=CONTROLS[key]
		var row=HBoxContainer.new()
		list.add_child(row)
		label(row,spec[0],CREAM).size_flags_horizontal=SIZE_EXPAND_FILL
		var readout=label(row,"",GOLD)
		var slider=HSlider.new()
		slider.custom_minimum_size=Vector2(306,22)
		slider.min_value=spec[1]
		slider.max_value=spec[2]
		slider.step=.5 if key=="meadow_scale" else .01
		slider.scrollable=false
		slider.value_changed.connect(change.bind(key,readout))
		list.add_child(slider)
		sliders[key]=slider
		change(slider.value,key,readout)
	list.add_child(HSeparator.new())
	var actions=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	list.add_child(actions)
	action(actions,"Defaults",defaults)
	action(actions,"Revert",restore)
	action(actions,"Save",save_settings)
	status.add_theme_font_size_override("font_size",16)
	status.add_theme_color_override("font_color",QUIET)
	list.add_child(status)
	restore()
	set_anchors_and_offsets_preset(PRESET_CENTER_LEFT,PRESET_MODE_MINSIZE,32)

func label(parent,caption,color):
	var item=Label.new()
	item.text=caption
	item.add_theme_color_override("font_color",color)
	parent.add_child(item)
	return item

func action(parent,caption,callback):
	var button=Button.new()
	button.text=caption
	var style=StyleBoxFlat.new()
	style.bg_color=Color("235848") if caption=="Save" else Color("1d3843")
	style.set_corner_radius_all(6)
	button.add_theme_stylebox_override("normal",style)
	style=style.duplicate()
	style.bg_color=style.bg_color.lightened(.16)
	button.add_theme_stylebox_override("hover",style)
	button.custom_minimum_size.y=40
	button.size_flags_horizontal=SIZE_EXPAND_FILL
	button.focus_mode=FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)

func change(value,key,readout):
	RenderingServer.global_shader_parameter_set(key,value)
	readout.text="%.1f m"%value if key=="meadow_scale" else "%d%%"%roundi(value*100.)
	status.text="Live preview   ·   Save to keep"

func defaults():
	for key in sliders:
		sliders[key].value=ProjectSettings.get_setting("shader_globals/"+key).value
	status.text="Defaults applied   ·   Save to keep"

func restore():
	defaults()
	var config=ConfigFile.new()
	if config.load(path)==OK:
		for key in sliders:
			var value=config.get_value("meadow",key,sliders[key].value)
			if (value is float or value is int) and is_finite(value):
				sliders[key].value=value
		status.text="Saved settings applied"
	else:
		status.text="Using defaults"

func save_settings():
	var config=ConfigFile.new()
	for key in sliders:config.set_value("meadow",key,sliders[key].value)
	status.text="Saved on this device" if config.save(path)==OK else "Could not save settings"
