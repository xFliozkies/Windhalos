extends SceneTree
func _initialize():
	call_deferred("_render")

func _render():
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("89cfe4")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c1dcff")
	env.ambient_light_energy=.65
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	var sky=WorldEnvironment.new()
	sky.environment=env
	root.add_child(sky)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=46.
	cam.position=Vector3(4,4.77,18.12)
	cam.look_at(Vector3(.4,6.1,0))
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-47,54,0)
	sun.light_energy=1.55
	sun.light_color=Color("fff2d8")
	sun.shadow_enabled=true
	root.add_child(sun)
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(640.,640.)
	ground.material_override=StandardMaterial3D.new()
	ground.material_override.albedo_color=Color("8bae50")
	root.add_child(ground)
	var mi=MeshInstance3D.new()
	root.add_child(mi)
	var builder=preload("res://canopy/trees.gd").new()
	for i in range(10):
		var tick=Time.get_ticks_msec()
		mi.mesh=builder.make(i if i<6 else 0,0 if i<6 or i>7 else i-5)
		print(i," ",Time.get_ticks_msec()-tick,"ms ",mi.mesh.get_aabb()," ",mi.mesh.get_faces().size()/3)
		if i==6 or i==7:
			cam.position=Vector3(9,2,51 if i==6 else 144)
			cam.look_at(Vector3(0,5,0))
		if i>=8:
			cam.position=Vector3(1.4,1.6,2.6)
			cam.look_at(Vector3(0,1.1,0) if i==8 else Vector3(0,5,-1))
		for _j in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		preload("../output.gd").png(root, "maple%d.png"%i)
	quit()
