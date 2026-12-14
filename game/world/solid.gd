extends RefCounted
static var cache={}
static func attach(root,mesh,t=Transform3D.IDENTITY,identity="",layer=1):
	var shape
	if layer==2:
		shape=mesh.create_trimesh_shape()
	else:
		var key=mesh.get_instance_id()
		if not cache.has(key):
			# First surface excludes animated leaves and streamers.
			var surface=ArrayMesh.new()
			surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0))
			cache[key]=surface.create_trimesh_shape()
		shape=cache[key]
	shape.backface_collision=true
	var body=StaticBody3D.new()
	body.collision_layer=layer
	body.transform=t
	body.set_meta("key",identity)
	var col=CollisionShape3D.new()
	col.shape=shape
	body.add_child(col)
	root.add_child(body)
	return body
