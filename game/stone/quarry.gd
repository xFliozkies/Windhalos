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
