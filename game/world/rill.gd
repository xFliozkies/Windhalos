extends RefCounted
static var material
static var noise
static func build(root,line,offset):
	if not material:
		material=ShaderMaterial.new()
		material.shader=preload("rill.gdshader")
	var strip=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drop=0.
	var at=Vector3.ZERO
	for i in line.size():
		var tangent=line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]
		var side=tangent.cross(Vector3.UP).normalized()
		var p=line[i]-offset
		if i and line[i-1].y-line[i].y>drop:
			drop=line[i-1].y-line[i].y
			at=p+Vector3.UP*.21
		for j in 5:
			var t=(j-2)*.5
			strip.set_uv(Vector2(t,i))
			strip.set_color(Color(clampf(-tangent.y*.5,0,1),0,0))
			strip.add_vertex(p+side*t*(.74+.11*sin(i))*minf(1.,.25+i*.5)+Vector3.UP*(.135-.24*pow(abs(t),5)))
			if i and j:
				var k=i*5+j
				for n in [k-6,k-5,k,k-6,k,k-1]:strip.add_index(n)
	strip.generate_normals()
	var water=MeshInstance3D.new()
	water.mesh=strip.commit()
	water.material_override=material
	water.cast_shadow=0
	root.add_child(water)
	var spray=CPUParticles3D.new()
	spray.position=at+Vector3.UP*.2
	spray.amount=92
	spray.lifetime=.62
	spray.direction=Vector3.UP
	spray.spread=65
	spray.initial_velocity_min=1.
	spray.initial_velocity_max=3.
	spray.scale_amount_min=.016
	spray.scale_amount_max=.095
	spray.mesh=SphereMesh.new()
	spray.mesh.radial_segments=5
	spray.mesh.rings=3
	root.add_child(spray)
	if not noise:
		var data=PackedByteArray()
		var rng=RandomNumberGenerator.new()
		rng.seed=634
		var v=0.
		for i in 88200:
			v=v*.91+rng.randf_range(-.13,.13)
			data.append(clampi(int(v*120),-127,127)&255)
		noise=AudioStreamWAV.new()
		noise.data=data
		noise.loop_mode=AudioStreamWAV.LOOP_FORWARD
		noise.loop_end=data.size()
	var sound=AudioStreamPlayer3D.new()
	sound.bus="Water"
	sound.stream=noise
	sound.position=at
	sound.unit_size=5.
	sound.max_distance=48.
	sound.autoplay=true
	root.add_child(sound)
