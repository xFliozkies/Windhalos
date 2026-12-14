extends SceneTree
const Plants = preload("res://flora/plants.gd")
const NAMES = ["Oxeye","Fire cup","Spire lupine","Ladder fern","Candied caps","Pear tea","Lake plumes"]
func _initialize():
	call_deferred("inspect")

func inspect():
	var s = Node3D.new()
	root.add_child(s)
	var cam = Camera3D.new()
	cam.fov=36
	s.add_child(cam)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-44,42,0)
	light.light_energy=1.55
	light.shadow_enabled=true
	light.directional_shadow_max_distance=12.0
	s.add_child(light)
	var world=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("24445a")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cce6ff")
	env.ambient_light_energy=0.65
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	world.environment=env
	s.add_child(world)
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(120,120)
	ground.material_override=StandardMaterial3D.new()
	ground.material_override.albedo_color=Color("374f45")
	s.add_child(ground)
	if "test-bed" in OS.get_cmdline_user_args():
		light.directional_shadow_max_distance=70
		await test_bed(s,cam)
		quit()
		return
	var plant = MeshInstance3D.new()
	s.add_child(plant)
	var generator = Plants.new()
	for lod in 2:
		for i in 7:
			plant.mesh=generator.make(i,lod)
			print(NAMES[i],"  LOD ",lod,"  ",plant.mesh.get_faces().size()/3," tri")
			var bb=plant.mesh.get_aabb()
			var center=bb.get_center()+Vector3.UP*0.05
			cam.position=center+Vector3(0.7,0.62,1.35)*max(bb.size.x*1.08,bb.size.y*1.31) * (1.3 if i==4 else 1.0)
			cam.look_at(center)
			for t in 4: await process_frame
			preload("../output.gd").png(root, "flora_%d_%d.png"%[lod,i])
	quit()

# Mixed-detail stress test. All clumps inside camera frustum. This intentionally
# isolates the plant batches, without terrain, atmosphere and game logic.
func test_bed(s,cam):
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var gen = Plants.new()
	cam.fov=55
	cam.position=Vector3(0,6,5)
	cam.look_at(Vector3(0,0,-13))
	var rng = RandomNumberGenerator.new()
	rng.seed=1337
	var tris=0
	var plants=0
	for lod in 2:
		for id in 7:
			var multi = MultiMeshInstance3D.new()
			var m = MultiMesh.new()
			m.transform_format=MultiMesh.TRANSFORM_3D
			m.mesh=gen.make(id,lod)
			m.instance_count=40 if lod==0 else 246
			tris+=m.instance_count*(m.mesh.get_faces().size()/3)
			plants+=m.instance_count
			for i in m.instance_count:
				var depth = rng.randf_range(8,18) if lod==0 else rng.randf_range(18,50)
				var x = rng.randf_range(-0.81,0.81)*depth
				var scale=rng.randf_range(0.72,1.24)
				var basis=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale)
				m.set_instance_transform(i,Transform3D(basis,Vector3(x,0,5-depth)))
			multi.multimesh=m
			s.add_child(multi)
	for t in 60:
		await RenderingServer.frame_post_draw
	var start=Time.get_ticks_usec()
	var prev=start
	var times=[]
	for t in 240:
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		times.append((now-prev)/1000.0)
		prev=now
	times.sort()
	print("Instances ",plants," base triangles ",tris," mean FPS ",240e6/(prev-start)," p50 ",times[120]," ms p95 ",times[228]," ms")
	preload("../output.gd").png(root, "flora_bed.png")
