extends Node3D
var birds=[]
var motes=CPUParticles3D.new()
var rain=GPUParticles3D.new()
var flakes=CPUParticles3D.new()
var fireflies=CPUParticles3D.new()
var meteor_shower=false
var firefly_surge=false
var meteors=[]
var meteor_timer=0.
var meteor_random=RandomNumberGenerator.new()
var meteor_mesh
var elapsed=0.
var flock=Vector3.ZERO
var wing=ShaderMaterial.new()
func bird_mesh():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wing.shader=preload("wing.gdshader")
	st.set_material(wing)
	# Tapered body with a raked fan of flight feathers, fork tail and dark cap.
	for side in [-1.,1.]:
		for i in 15:
			var a=i/15.
			var b=(i+1.)/15.
			for k in [0,1,2,1,3,2]:
				var u=a if k%2==0 else b
				var wide=.24*(1.-pow(u,3.))
				var back=pow(u-.24,2.)*.43
				st.set_color(Color(.77,.68,.49) if i<10 else Color(.022,.031,.049))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(u*.78*side,.041*sin(PI*u),back+(-.13 if k<2 else -.094+wide+.048*float(k%2))))
		for i in 10:
			for k in [0,1,2,1,3,2]:
				var a=(i+k%2)*PI*.1
				var u=float(k/2)
				var w=sin(a)*.068
				st.set_color(Color(.055,.062,.083) if i<3 else Color(.77,.68,.49))
				st.set_normal(Vector3(side*sin(a),u*2.-1.,-cos(a)).normalized())
				st.add_vertex(Vector3(w*side*(1.-u),w*(u-.34),-.31*cos(a)))
		for p in [Vector3(0,0,.13),Vector3(side*.108,0,.42),Vector3(0,.02,.32)]:
			st.set_color(Color(.08,.09,.146))
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()

func _ready():
	var mesh=bird_mesh()
	for j in 11:
		var b=MeshInstance3D.new()
		b.mesh=mesh
		add_child(b)
		birds.append(b)
	for part in [motes,flakes]:
		add_child(part)
		var leaf=part==flakes
		part.amount=160
		part.lifetime=9.
		part.preprocess=part.lifetime
		part.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		part.emission_box_extents=Vector3(14.,6.,14.)
		part.direction=Vector3(1.,-.63 if leaf else -.06,.27)
		part.spread=23.
		part.gravity=Vector3.ZERO
		part.initial_velocity_min=1.
		part.initial_velocity_max=1.68
		part.scale_amount_min=.37
		part.scale_amount_max=1.24
		part.mesh=QuadMesh.new()
		part.mesh.size=Vector2(.11,.052) if leaf else Vector2(.026,.026)
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(1.,.44,.12,.82) if leaf else Color(2.,1.6,.55,.91)
		part.mesh.material=mat
		part.cast_shadow=0
		if leaf:
			part.angular_velocity_min=-210.
			part.angular_velocity_max=210.
	var drops=ParticleProcessMaterial.new()
	drops.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drops.emission_box_extents=Vector3(13.,3.2,13.)
	drops.direction=Vector3(-.22,-1.,.05)
	drops.spread=5.5
	drops.gravity=Vector3(0.,-2.5,0.)
	drops.initial_velocity_min=17.
	drops.initial_velocity_max=29.
	drops.scale_min=.48
	drops.scale_max=1.28
	var streak=QuadMesh.new()
	streak.size=Vector2(.017,.62)
	var streak_material=ShaderMaterial.new()
	streak_material.shader=preload("rain.gdshader")
	streak.material=streak_material
	rain.process_material=drops
	rain.draw_pass_1=streak
	rain.transform_align=GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	rain.amount=11000
	rain.fixed_fps=0
	rain.lifetime=1.12
	rain.preprocess=rain.lifetime
	rain.visibility_aabb=AABB(Vector3(-28.,-36.,-25.),Vector3(56.,40.,50.))
	rain.cast_shadow=0
	rain.emitting=false
	rain.visible=false
	add_child(rain)
	add_child(fireflies)
	fireflies.amount=420
	fireflies.lifetime=6.5
	fireflies.preprocess=0.
	fireflies.emitting=false
	fireflies.visible=false
	fireflies.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	fireflies.emission_box_extents=Vector3(18.,7.,18.)
	fireflies.direction=Vector3(0.,.25,0.)
	fireflies.spread=180.
	fireflies.gravity=Vector3.ZERO
	fireflies.initial_velocity_min=.4
	fireflies.initial_velocity_max=1.35
	fireflies.scale_amount_min=.55
	fireflies.scale_amount_max=1.65
	fireflies.mesh=QuadMesh.new()
	fireflies.mesh.size=Vector2(.045,.045)
	var fmat=StandardMaterial3D.new()
	fmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	fmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color=Color(3.2,2.3,.65,.95)
	fireflies.mesh.material=fmat
	fireflies.cast_shadow=0
	meteor_mesh=build_meteor_mesh()

func build_meteor_mesh():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.emission_enabled=true
	mat.emission=Color(1.,.87,.6)
	mat.emission_energy_multiplier=2.5
	st.set_material(mat)
	var head=Color(3.4,2.9,2.1,1.)
	var tail=Color(.95,.72,.38,0.)
	var half_w=.65
	var length=28.
	for axis in [Vector3(half_w,0.,0.),Vector3(0.,half_w,0.)]:
		var h0=-axis
		var h1=axis
		var t0=Vector3(0.,0.,length)-axis*.12
		var t1=Vector3(0.,0.,length)+axis*.12
		for tri in [[h0,head],[h1,head],[t1,tail],[h0,head],[t1,tail],[t0,tail]]:
			st.set_color(tri[1])
			st.add_vertex(tri[0])
	return st.commit()

func trigger_shooting_star(camera: Camera3D,seed_val=0) -> bool:
	if meteors.size()>=24 or not camera.is_inside_tree():return false
	var rng=meteor_random
	if seed_val!=0:
		rng=RandomNumberGenerator.new()
		rng.seed=seed_val
	var viewport_size=camera.get_viewport().get_visible_rect().size
	var left=rng.randf_range(.40,.56)
	var right=rng.randf_range(.74,.88)
	var y=rng.randf_range(.14,.28)
	var start_screen=Vector2(left,y)
	var end_screen=Vector2(right,y+.18)
	if rng.randf()<.5:
		start_screen.x=right
		end_screen.x=left
	var depth=rng.randf_range(175.,235.)
	var start=camera.project_position(start_screen*viewport_size,depth)
	var end=camera.project_position(end_screen*viewport_size,depth)
	var travel=end-start
	var duration=rng.randf_range(.85,1.25)
	var node=MeshInstance3D.new()
	node.mesh=meteor_mesh
	node.cast_shadow=0
	node.transparency=1.
	add_child(node)
	node.global_position=start
	node.global_basis=Basis.looking_at(travel,Vector3.UP)
	meteors.append({"node":node,"vel":travel/duration,"age":0.,"life":duration})
	return true

func rebase_meteors(delta: Vector3):
	for meteor in meteors:meteor.node.global_position-=delta

func clear_meteors():
	for m in meteors:
		if is_instance_valid(m.node):m.node.queue_free()
	meteors.clear()
	meteor_timer=0.

func update(dt,camera: Camera3D,sky,storm_strength=0.):
	var pos=camera.position
	elapsed+=dt
	motes.position=pos+Vector3(-4.,1.,0.)
	flakes.position=pos+Vector3(-5.,5.,0.)
	if sky.rain>0.:
		rain.position=pos+Vector3(3.0,10.5,-.7)
		rain.amount_ratio=sky.rain*lerpf(.55,1.,storm_strength)
		var gust=sin(elapsed*.65)*.08+sin(elapsed*1.7)*.04
		var pm=rain.process_material as ParticleProcessMaterial
		if pm:pm.direction=Vector3(-.18-.14*storm_strength+gust,-1.,.05+.04*cos(elapsed*.5))
		if not rain.visible:
			rain.emitting=true
			rain.show()
	elif rain.visible:
		rain.amount_ratio=0.
		rain.emitting=false
		rain.hide()
	motes.visible=sky.rain<=.08
	flakes.visible=sky.rain<=.08 and pos.y<38.
	fireflies.position=pos+Vector3(0.,1.5,0.)
	fireflies.visible=firefly_surge
	fireflies.emitting=firefly_surge
	if meteor_shower:
		meteor_timer-=dt
		if meteor_timer<=0.:
			trigger_shooting_star(camera)
			meteor_timer=meteor_random.randf_range(.35,.95)
	for i in range(meteors.size()-1,-1,-1):
		var m=meteors[i]
		m.age+=dt
		if m.age>=m.life or not is_instance_valid(m.node):
			if is_instance_valid(m.node):m.node.queue_free()
			meteors.remove_at(i)
		else:
			m.node.position+=m.vel*dt
			var alpha=minf(m.age/.12,1.)*(1.-m.age/m.life)
			m.node.transparency=clampf(1.-alpha,0.,1.)
	for i in birds.size():
		var b=birds[i]
		var a=elapsed*(.127+sin(i*3.)*.027)+i*.18
		var r=36.+cos(i*1.561)*12.
		b.position=flock+Vector3(cos(a)*r,20.+sin(a*3.+i*.7)*2.+i*.49,sin(a)*r)
		b.rotation=Vector3(0,PI-a,.26*sin(a*.8))
