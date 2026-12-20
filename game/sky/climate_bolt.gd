extends MeshInstance3D

# A strike carries two world-space endpoints. Only the renderer subdivides it.
var current := {}
var material := ShaderMaterial.new()
var contact := OmniLight3D.new()
var vertex_count := 0

func _ready():
	name = "Lightning"
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader = preload("lightning.gdshader")
	material.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	material_override = material
	contact.light_color = Color("a7caff")
	contact.omni_range = 46.
	contact.position.y = 8.
	add_child(contact)

func present(bolt: Dictionary, flash: float, peak: float, origin: Vector3, quality: int):
	if flash <= 0. or bolt.is_empty():
		if visible: hide()
		return
	if current != bolt:
		current = bolt
		mesh = build(bolt,quality)
		material.set_shader_parameter("ground",bolt.ground)
		contact.visible = bolt.ground and quality > 0
	var age := 1.-flash/peak
	position = bolt.end-origin
	material.set_shader_parameter("age",age)
	contact.light_energy = 310.*smoothstep(.18,.34,age)*(1.-smoothstep(.48,1.,age))
	show()

# Displace the midpoint of each span. Smaller offsets on successive passes
# keep the long bends while adding short, irregular steps and fine forks.
func path(rng: RandomNumberGenerator, a: Vector3, b: Vector3, passes: int) -> PackedVector3Array:
	var points := PackedVector3Array([a,b])
	var axis := a.direction_to(b)
	var offset := a.distance_to(b)*.19
	for level in passes:
		var next := PackedVector3Array([a])
		for i in range(1,points.size()):
			var noise := Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))
			next.append(points[i-1].lerp(points[i],.5)+noise.slide(axis)*offset)
			next.append(points[i])
		points = next
		offset *= .54
	return points

func ribbon(surface: SurfaceTool, points: PackedVector3Array, radius: float, strength: float, begin: float, duration: float):
	for i in points.size():
		var t := float(i)/(points.size()-1)
		var tangent := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		var taper := 1.-.72*t*t if strength<1. else 1.
		surface.set_normal(tangent)
		surface.set_uv2(Vector2(radius*taper,strength*taper))
		for edge in [-1.,1.]:
			surface.set_uv(Vector2(edge,begin+t*duration))
			surface.add_vertex(points[i])
		vertex_count += 2
		if i>0:
			for k in [0,1,2,2,1,3]: surface.add_index(vertex_count-4+k)

func glow(surface: SurfaceTool, p: Vector3, radius: float, timing: float):
	surface.set_normal(Vector3.UP)
	surface.set_uv2(Vector2(-radius,timing))
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		surface.set_uv(corner)
		surface.add_vertex(p)
	for k in [0,1,2,2,1,3]: surface.add_index(vertex_count+k)
	vertex_count += 4

func build(bolt: Dictionary, quality: int) -> ArrayMesh:
	var span: Vector3 = bolt.start-bolt.end
	var length := span.length()
	var surface := SurfaceTool.new()
	vertex_count = 0
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if bolt.get("internal",false):
		# Diffuse illumination travels inside the cloud without an exposed arc.
		glow(surface,span,length*.85,0.)
		glow(surface,span*.52,length,.45)
		glow(surface,Vector3.ZERO,length*.78,.8)
		extra_cull_margin = length
		return surface.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = bolt.seed
	var radius := length*(.037 if bolt.ground else .022)
	var main := path(rng,span,Vector3.ZERO,6)
	ribbon(surface,main,radius,1.,0.,1.)
	var side := Vector3.UP if not bolt.ground else Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0.,TAU))
	var detail := RandomNumberGenerator.new()
	detail.seed = bolt.seed+1
	for i in (5 if quality==0 else 9):
		var index := 4+(i*17+rng.randi_range(0,6))%46
		var t := index/64.
		var spread := side.rotated(span.normalized(),i*2.4)
		var size := length*rng.randf_range(.23,.46)*(1.-t)
		var tip := main[index]+(spread-span.normalized()*.72)*size
		var fork := path(rng,main[index],tip,4)
		ribbon(surface,fork,radius*.7,.81,t,size/length)
		if quality==0: continue
		for j in [5,10]:
			var twig_end: Vector3 = fork[j]+(spread*.54-span.normalized()*detail.randf_range(-.32,.83))*size*.66
			var twig := path(detail,fork[j],twig_end,3)
			ribbon(surface,twig,radius*.45,.52,t+size/length*j/16.,size/length*.42)
	glow(surface,span,length*.58,0.)
	glow(surface,Vector3.ZERO,length*(.17 if bolt.ground else .54),1.)
	extra_cull_margin = length*.6
	return surface.commit()
