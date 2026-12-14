extends SceneTree

func _initialize():
	preview.call_deferred()

func preview():
	var sky=WorldEnvironment.new()
	var e=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("669cc7")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_energy=.65
	e.ambient_light_color=Color("c6e3ff")
	e.tonemap_mode=Environment.TONE_MAPPER_ACES
	e.ssao_enabled=true
	e.glow_enabled=true
	sky.environment=e
	root.add_child(sky)
	var sun=DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at(Vector3(.51,-.49,-.82))
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=48.
	sun.light_energy=1.55
	sun.light_color=Color("fff5de")
	var c=Camera3D.new()
	c.fov=45
	root.add_child(c)
	var plane=MeshInstance3D.new()
	var ground=PlaneMesh.new()
	ground.size=Vector2.ONE*240.
	plane.mesh=ground
	var stone=StandardMaterial3D.new()
	stone.albedo_color=Color("586d47")
	plane.material_override=stone
	root.add_child(plane)
	var model=MeshInstance3D.new()
	root.add_child(model)
	var maker=preload("res://shrines/halos.gd").new()
	for v in [0,1,2,3,4]:
		var t=Time.get_ticks_msec()
		model.mesh=maker.make(v%3 if v<3 else 0,1 if v==4 else 0)
		print("asset ",v," ",Time.get_ticks_msec()-t,"ms ",model.mesh.get_faces().size()/3)
		var h=[14.,2.22,4.5,14.,14.][v]
		c.position=Vector3(.48*h,.39*h,1.45*h)
		c.look_at(Vector3.UP*h*.5)
		if v==3:
			c.position=Vector3(1.74,2.14,7.6)
			c.look_at(Vector3.UP*8.5)
		for i in 5:
			await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		preload("../output.gd").save(image, "halo%d.png"%v)
	quit()
