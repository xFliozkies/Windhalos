extends RefCounted

var stone=ShaderMaterial.new()
var meadow=ShaderMaterial.new()
func _init():
	stone.shader=preload("rock.gdshader")
	stone.set_shader_parameter("gesso",preload("gesso.png"))
	meadow.shader=preload("grass.gdshader")

func make(id:int,lod:int)->Mesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id<12:
		var data=FileAccess.get_file_as_bytes("res://stone/crag%d_%d.bin"%[id,mini(1,lod)]).to_float32_array()
		for k in range(0,data.size(),6):
			st.set_normal(Vector3(data[k+3],data[k+4],data[k+5]))
			st.add_vertex(Vector3(data[k],data[k+1],data[k+2]))
		st.set_material(stone)
	elif id==17:
		_wheat(st,lod)
		st.set_material(meadow)
	else:
		var rng=RandomNumberGenerator.new()
		rng.seed=id*5431
		for j in range(17 if lod else 28):
			var angle=rng.randf()*TAU
			var axis=Vector3.RIGHT.rotated(Vector3.UP,angle)
			var lean=Vector3.FORWARD.rotated(Vector3.UP,angle+rng.randf_range(-1.,1.))*rng.randf_range(.046,.26)
			var origin=Vector3(rng.randf()-.5,-.058,rng.randf()-.5)*.79
			var h=rng.randf_range(.22,.535)*[1.,1.32,.75,.62,1.12][id-12]
			var w=rng.randf_range(.012,.023)*(1.24 if lod else 1.)
			var twist=rng.randf_range(-1.14,1.14)
			var steps=2 if lod else 5
			var seed_head=id in [13,16] and j%5==0
			var tint=rng.randf()
			st.set_normal(Vector3.UP)
			for k in steps:
				for n in ([0,1,2] if k==steps-1 else [0,1,2,1,3,2]):
					var v=(k+floorf(n*.5))/steps
					var width=w*pow(1.-v,.67)
					st.set_color(Color(tint,0,0))
					st.set_uv(Vector2(n%2,v))
					st.add_vertex(origin+Vector3.UP*h*v*(1.2-.2*v)+axis.rotated(Vector3.UP,twist*v)*(1 if n%2 else -1)*width+lean*v*v)
			if seed_head:
				for n in [0,1,2,2,1,3]:
					var v=[.91,1.,1.,1.19][n]
					st.set_color(Color(.94,1,0))
					st.set_uv(Vector2(.5,v))
					st.add_vertex(origin+Vector3.UP*h*v+axis*[0.,.018,-.018,0.][n]+lean*v*v)
		st.set_material(meadow)
	st.index()
	return st.commit()

func _wheat(st:SurfaceTool,lod:int):
	var rng=RandomNumberGenerator.new()
	rng.seed=981
	st.set_normal(Vector3.UP)
	for i in (12 if lod else 22):
		var root=Vector3(rng.randf_range(-.19,.19),-.09,rng.randf_range(-.38,.38))
		var side=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var h=rng.randf_range(.88,1.14)
		var lean=side*rng.randf_range(-.12,.12)
		# Each row is height, half-width and ripeness. Pinched joints separate the grains.
		var profile=[Vector3(0,.014,0),Vector3(.75,.008,0),Vector3(.8,.027,.85),Vector3(.95,.023,1),Vector3(1,0,1)]
		if not lod:
			profile.insert(3,Vector3(.84,.015,0))
			profile.insert(4,Vector3(.88,.029,1))
			profile.insert(5,Vector3(.91,.015,0))
		for k in profile.size()-1:
			for n in [0,1,2,1,3,2]:
				var section:Vector3=profile[k+(n>>1)]
				var v=section.x
				st.set_color(Color(.12+.3*absf(side.x),section.z,0))
				st.set_uv(Vector2(n%2,v))
				st.add_vertex(root+Vector3.UP*h*v+lean*v*v+side*section.y*(1 if n%2 else -1))
		if not lod:
			for sign_x in [-1.,1.]:
				for point in [Vector2(.87,.012),Vector2(.9,.028),Vector2(1.05,.049)]:
					st.set_color(Color(.42,.85,0))
					st.set_uv(Vector2(.5,point.x))
					st.add_vertex(root+Vector3.UP*h*point.x+lean*point.x*point.x+side*point.y*sign_x)
			for v in [.28,.62,.49]:
				st.set_color(Color(.36,0,0))
				st.set_uv(Vector2(0,v))
				st.add_vertex(root+Vector3.UP*h*v+lean*v*v+side.rotated(Vector3.UP,.9)*(.17 if v==.62 else (.035 if v==.49 else 0.)))
