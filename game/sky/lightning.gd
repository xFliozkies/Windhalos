extends MeshInstance3D

var _bolt := ImmediateMesh.new()

func _init() -> void:
	mesh = _bolt
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(2.2, 2.55, 3.25)
	material.emission_enabled = true
	material.emission = Color(.66, .8, 1.)
	material_override = material

func strike(camera: Camera3D, target: Vector3, rng: RandomNumberGenerator) -> void:
	var eye := camera.global_position
	var across := Vector3.UP.cross(eye - target).normalized()
	if across.is_zero_approx():
		across = Vector3.RIGHT
	var depth := across.cross(Vector3.UP)
	var height := maxf(target.y + 85., eye.y + 65.) - target.y + rng.randf_range(0., 16.)
	var lean := across * rng.randf_range(-15., 15.) + depth * rng.randf_range(-9., 9.)
	var trunk := PackedVector3Array([target])
	for step in range(1, 20):
		var point := target + (Vector3.UP * height + lean) * (step / 20.)
		point += across * rng.randf_range(-4., 4.) + depth * rng.randf_range(-2., 2.)
		trunk.append(point)
	trunk.append(target + Vector3.UP * height + lean)

	_bolt.clear_surfaces()
	var to_mesh := global_transform.affine_inverse()
	_ribbon(trunk, across, to_mesh, .21, .38)
	var side := -1. if rng.randf() < .5 else 1.
	for joint in [5, 9, 13]:
		var root := trunk[joint]
		var reach := across * side * rng.randf_range(10., 18.) + depth * rng.randf_range(-5., 5.)
		reach.y = (target.y - root.y) * rng.randf_range(.32, .62)
		var fork := PackedVector3Array([root])
		for step in range(1, 4):
			var point := root + reach * (step / 4.)
			fork.append(point + across * rng.randf_range(-2.4, 2.4))
		fork.append(root + reach)
		_ribbon(fork, across, to_mesh, .19, .035)
		side = -side

func _ribbon(points: PackedVector3Array, across: Vector3, to_mesh: Transform3D, start_width: float, end_width: float) -> void:
	_bolt.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var edge := across * lerpf(start_width, end_width, float(i) / (points.size() - 1))
		_bolt.surface_add_vertex(to_mesh * (points[i] - edge))
		_bolt.surface_add_vertex(to_mesh * (points[i] + edge))
	_bolt.surface_end()
