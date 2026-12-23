extends Node3D

signal closed
var lib
var camera=Camera3D.new()
var lamp=DirectionalLight3D.new()
var model=MeshInstance3D.new()
var ruler=Node3D.new()
var panel=CanvasLayer.new()
var title=Label.new()
var stats=Label.new()
var group=2
var id=0
var lod=0
var yaw=.27
var pitch=-.17
var focus=Vector3.ZERO
var distance=5.
var size=3.
var spin=false
var material=-1
var stage=MeshInstance3D.new()
var categories
var light_angle=-.65
var capturing=false
var wire=MeshInstance3D.new()
var edges=false
var sola
var mode=0

func label(node,t,x,y,sz,display=false):
	node.text=t
	node.position=Vector2(x,y)
	node.add_theme_font_override("font",preload("ui/cinzel.ttf") if display else preload("ui/manrope.ttf"))
	node.add_theme_font_size_override("font_size",sz)
	node.add_theme_color_override("font_color",Color("f9eed6") if display else Color("eaf5f0"))
	node.add_theme_constant_override("outline_size",5)
	node.add_theme_color_override("font_outline_color",Color(0,0,.02,.32))
	panel.add_child(node)

func _ready():
	sola=preload("traveler/sola.gd").new()
	add_child(sola)
	add_child(wire)
	wire.cast_shadow=0
	categories=["Stone","Meadow","Trees","Wildflowers","Relics","Forage","Villages"]
	for item in [camera,lamp,model,ruler,stage,panel]:add_child(item)
	camera.current=true
	camera.near=.012
	camera.fov=40
	lamp.shadow_enabled=true
	lamp.light_angular_distance=1.6
	lamp.light_energy=1.22
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("3b565f")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c1e0ff")
	env.ambient_light_energy=.46
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	camera.environment=env
	stage.mesh=PlaneMesh.new()
	stage.mesh.size=Vector2(1000,1000)
	stage.material_override=StandardMaterial3D.new()
	stage.material_override.albedo_color=Color("526468")
	for j in 20:
		var m=MeshInstance3D.new()
		m.mesh=BoxMesh.new()
		m.mesh.size=Vector3(.066,.099,.066)
		m.position.y=.05+.1*j
		m.material_override=StandardMaterial3D.new()
		m.material_override.albedo_color=Color("ffd992") if j%2 else Color("2c3b45")
		ruler.add_child(m)
	ruler.hide()
	label(Label.new(),"W I N D H A L O S      /      S T U D I O",54,44,18)
	label(title,"",50,86,45,true)
	label(stats,"",54,160,18)
	label(Label.new(),"1 – 6    Stone · Meadow · Trees · Wildflowers · Relics · Forage    7  Sola    8  Villages    ← →       L   Detail       M   Surface       F   Wireframe       R   2 m scale       H   Interface",52,775,18)
	label(Label.new(),"Drag   Orbit         Wheel   Zoom         WASD + QE   Fly         J / K   Light         Space   Turntable         G   Ground         Esc   Return",52,821,19)
	pick()
	if "plates" in OS.get_cmdline_user_args(): plates()

func plates():
	var study="emerald-kit" in OS.get_cmdline_user_args()
	var folder="emerald" if study else "library"
	capturing=true
	panel.hide()
	for g in categories.size():
		group=g
		for k in lib.groups[categories[g]].size():
			if study and not (categories[g]=="Trees" and k>=14 or categories[g]=="Wildflowers" and k>=7):continue
			id=k
			pick()
			for n in 8: await RenderingServer.frame_post_draw
			preload("output.gd").png(get_viewport(), "%s/%s_%02d.png"%[folder,categories[g],k])
	get_tree().quit()

func pick():
	sola.visible=group==-1
	if sola.visible:
		model.hide()
		wire.hide()
		focus=Vector3.UP*.94
		size=1.85
		distance=6.65 if mode==3 else 3.12
		title.text="Sola"
		stats.text="THE BELL KEEPER    /    ←  →     "+["Still","Stride","Knee bend","Wing fold"][mode]
		return
	var cat=categories[group]
	id=posmod(id,lib.groups[cat].size())
	lod=posmod(lod,3 if cat in ["Trees","Villages"] else 2)
	model.mesh=lib.mesh(cat,id,lod)
	var a=model.mesh.get_aabb()
	if cat=="Meadow":a.size.y+=.09
	focus=Vector3.UP*a.end.y*.51
	size=maxf(a.size.x,maxf(a.size.z,a.end.y))
	distance=maxf(a.end.y*2.1,size*1.59)
	ruler.position.x=a.end.x+.25
	model.rotation.y=0
	material=-1
	title.text=lib.groups[cat][id]
	show_info()

func show_info():
	var m=model.mesh
	var count=0
	wire.visible=edges
	model.visible=not edges
	var lines=PackedVector3Array()
	for i in m.get_surface_count():
		var a=m.surface_get_arrays(i)
		count+=(a[0].size() if a[Mesh.ARRAY_INDEX]==null else a[Mesh.ARRAY_INDEX].size())/3
		if edges and (material<0 or i==material):
			var idx=a[Mesh.ARRAY_INDEX]
			var verts=a[Mesh.ARRAY_VERTEX]
			var length=verts.size() if idx==null else idx.size()
			for j in range(0,length,3):
				for k in [0,1,1,2,2,0]:
					lines.append(verts[j+k if idx==null else idx[j+k]])
		var blank=StandardMaterial3D.new()
		blank.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		blank.albedo_color=Color.TRANSPARENT
		model.set_surface_override_material(i,null if material<0 or i==material else blank)
	if edges:
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[0]=lines
		var m2=ArrayMesh.new()
		m2.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
		var ink=StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color=Color("161e34")
		m2.surface_set_material(0,ink)
		wire.mesh=m2
	stats.text="%s   %02d / %02d\nLOD %d      %d triangles\n%.2f × %.2f × %.2f m\nSurface   %s / %d"%[categories[group],id+1,lib.groups[categories[group]].size(),lod,count,m.get_aabb().size.x,m.get_aabb().size.y,m.get_aabb().size.z,"All" if material<0 else str(material+1),m.get_surface_count()]

func _process(delta):
	lamp.rotation=Vector3(-.91,light_angle,0)
	camera.rotation=Vector3(pitch,yaw,0)
	if not capturing:
		var move=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_E))-float(Input.is_key_pressed(KEY_Q)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
		focus+=camera.basis*move*delta*distance*.5
		light_angle+=(float(Input.is_key_pressed(KEY_J))-float(Input.is_key_pressed(KEY_K)))*delta
		if spin:model.rotate_y(delta*.6)
		sola.rotation.y=model.rotation.y
		if sola.visible:
			sola.spread=(.5-.5*cos(sola.clock*1.27)) if mode==3 else 0.
			sola.brace=(.5-.5*cos(sola.clock*2.6)) if mode==2 else 0.
			sola.animate(delta,1.58 if mode==1 else 0.)
	wire.transform=model.transform
	camera.position=focus+camera.basis.z*distance
func _input(e):
	if capturing:return
	if e is InputEventMouseMotion and e.button_mask:
		yaw-=e.relative.x*.006
		pitch=clampf(pitch-e.relative.y*.006,-1.56,1.56)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==4:distance*=.88
		if e.button_index==5:distance*=1.14
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_7:
			group=-1
			pick()
			return
		if e.keycode==KEY_8:
			group=6
			id=0
			lod=0
			pick()
			return
		if group==-1:
			if e.keycode in [KEY_F,KEY_L,KEY_M]:return
			if e.keycode in [KEY_LEFT,KEY_RIGHT]:
				mode=posmod(mode+(1 if e.keycode==KEY_RIGHT else -1),4)
				pick()
				return
		match e.keycode:
			KEY_ESCAPE:
				get_viewport().debug_draw=Viewport.DEBUG_DRAW_DISABLED
				closed.emit()
			KEY_SPACE:spin=!spin
			KEY_R:ruler.visible=!ruler.visible
			KEY_H:panel.visible=!panel.visible
			KEY_G:stage.visible=!stage.visible
			KEY_F:
				edges=!edges
				show_info()
			KEY_M:
				material=posmod(material+2,model.mesh.get_surface_count()+1)-1
				show_info()
			KEY_L:
				lod+=1
				pick()
			KEY_LEFT,KEY_RIGHT:
				id+=1 if e.keycode==KEY_RIGHT else -1
				pick()
			_:
				if e.keycode>=KEY_1 and e.keycode<=KEY_6:
					group=e.keycode-KEY_1
					id=0
					lod=0
					pick()
