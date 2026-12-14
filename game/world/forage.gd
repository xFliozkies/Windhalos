extends RefCounted
func make(id,lod):
	if id:
		var m=preload("../stone/quarry.gd").new().make(id*3,1)
		var a=m.surface_get_arrays(0)
		var p=a[0]
		for j in p.size():p[j]*=Vector3(.146,.13,.093)
		a[0]=p
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color("365374" if id==1 else "c5ac90")
		mat.roughness=.53
		mesh.surface_set_material(0,mat)
		return mesh
	var tree=preload("../canopy/trees.gd").new()
	tree.mesh=ArrayMesh.new()
	tree.weight=1.
	tree._tube([Vector3(-.32,.05,0),Vector3(0,.035,-.04),Vector3(.37,.06,.06)],[.043,.037,.022],10)
	tree._tube([Vector3(-.06,.035,-.028),Vector3(.13,.08,-.14),Vector3(.25,.12,-.14)],[.03,.016,.009],8)
	var mat=ShaderMaterial.new()
	mat.shader=tree.BARK_SHADER
	mat.set_shader_parameter("grain",tree.SIENNA)
	tree._finish(mat)
	return tree.mesh
