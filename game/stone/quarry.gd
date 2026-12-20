extends RefCounted

var stone=ShaderMaterial.new()
var meadow=ShaderMaterial.new()
var piece=FileAccess.get_file_as_bytes("res://stone/meadow.bin").to_float32_array()
func _init():
	stone.shader=preload("rock.gdshader")
	stone.set_shader_parameter("gesso",preload("gesso.png"))
	meadow.shader=preload("grass.gdshader")
	meadow.set_shader_parameter("wind_map",preload("meadow_wind.png"))
	meadow.set_shader_parameter("gesso",preload("gesso.png"))
	meadow.set_shader_parameter("meadow_map",preload("meadow.png"))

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
		add_grass(st,id-12,lod)
		st.set_material(meadow)
	st.index()
	return st.commit()

func add_grass(st:SurfaceTool,variant:int,lod:int):
	# Six curved blades per tuft. Positions and normals are followed by
	# the five sets of evaluated Geometry Nodes transforms in meadow.bin.
	var height=[1.,1.22,.79,.66,1.1][variant]
	var indices=[0,5,2,2,5,1] if lod else [0,5,2,2,5,4,2,4,3,3,4,1]
	for j in (9 if lod else 14):
		var start=36*6+(variant*14+j)*4
		var root=Vector2(piece[start],piece[start+1])*6.4
		var axis=Vector2(piece[start+2],piece[start+3])
		var rotation=Basis(Vector3.UP,axis.angle())
		var scale=Vector3(1.,height,1.)*axis.length()*3.25
		st.set_uv2(root)
		for blade in 6:
			var points=PackedVector3Array()
			var normals=PackedVector3Array()
			for k in 6:
				var i=(blade*6+k)*6
				points.append(rotation*(Vector3(piece[i],piece[i+1],piece[i+2])*scale))
				normals.append(rotation*Vector3(piece[i+3],piece[i+4],piece[i+5]))
			if lod:
				points[2]=points[2].lerp(points[3],.45)
				points[5]=points[5].lerp(points[4],.45)
			for k in indices:
				st.set_normal(normals[k])
				st.set_uv(Vector2(0.,maxf(0.,points[k].y/points[1].y)))
				st.add_vertex(Vector3(root.x,-.025,root.y)+points[k])
