extends Node3D
var birds=[]
var motes=CPUParticles3D.new()
var rain := GPUParticles3D.new()
var drops := ParticleProcessMaterial.new()
var flakes=CPUParticles3D.new()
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
	add_child(rain)
	rain.emitting = false
	rain.cast_shadow = 0
	rain.fixed_fps = 0
	rain.lifetime = 1.05
	rain.visibility_aabb = AABB(Vector3(-23,-30,-23),Vector3(46,36,46))
	rain.process_material = drops
	drops.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(14,1,14)
	drops.gravity = Vector3.ZERO
	drops.spread = 1.5
	var streak := QuadMesh.new()
	streak.size = Vector2(.015,.33)
	var material := ShaderMaterial.new()
	material.shader = preload("rain.gdshader")
	streak.material = material
	rain.draw_pass_1 = streak
	for part in [motes,flakes]:
		add_child(part)
		var leaf = part == flakes
		part.lifetime = 9.
		part.preprocess = part.lifetime
		part.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		part.emission_box_extents = Vector3(14.,6.,14.)
		part.spread = 23.
		part.gravity = Vector3.ZERO
		part.scale_amount_min = .37
		part.scale_amount_max = 1.24
		part.mesh = QuadMesh.new()
		part.mesh.size = Vector2(.11,.052) if leaf else Vector2(.026,.026)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.,.44,.12,.82)
		part.mesh.material = mat
		part.cast_shadow = 0
		if leaf:
			part.angular_velocity_min = -210.
			part.angular_velocity_max = 210.

func update(dt,pos,sky,sheltered := false):
	elapsed += dt
	var air := Vector3(sky.wind.x,0,sky.wind.y)
	var speed: float = sky.clock.profile.rain_speed
	var density: float = sky.conditions.get("particles",1.)
	var budget: int = [36,90,160,210,260][sky.quality]
	if rain.amount != budget*25:
		rain.amount = budget*25
		motes.amount = budget
		flakes.amount = budget
	rain.position = pos + Vector3.UP*10. - air*2.
	drops.direction = (air*4.5 + Vector3.DOWN*speed).normalized()
	drops.initial_velocity_min = speed*.9
	drops.initial_velocity_max = speed*1.1
	rain.amount_ratio = sky.rain*density
	rain.visible = sky.rain>.001 and not sheltered
	rain.emitting = rain.visible
	rain.speed_scale = float(dt>0)
	motes.position = pos - air*3. + Vector3.UP
	flakes.position = pos - air*4. + Vector3.UP*5.
	motes.mesh.material.albedo_color = sky.mote_color*Color(1,1,1,density*(1.-sky.rain))
	motes.mesh.size = Vector2.ONE*sky.mote_size
	var leaves := Color(1.,.44,.12).lerp(Color(2.,1.2,.2),sky.golden).lerp(Color(.24,2.3,1.8),sky.spirit)
	leaves.a = density*clampf(air.length()-.45+sky.golden+sky.spirit,0.,.85)*(1.-sky.rain)
	flakes.mesh.material.albedo_color = leaves
	for part in [motes,flakes]:
		part.direction = air + Vector3.DOWN*(.63 if part==flakes else .06)
		part.initial_velocity_min = air.length()*.9
		part.initial_velocity_max = air.length()*1.6
		part.speed_scale = float(dt>0)
		part.visible = part.mesh.material.albedo_color.a>.015 and (part==motes or pos.y<38.)
		part.emitting = part.visible
	for i in birds.size():
		var b=birds[i]
		var a=elapsed*(.127+sin(i*3.)*.027)+i*.18
		var r=36.+cos(i*1.561)*12.
		b.position=flock+Vector3(cos(a)*r,20.+sin(a*3.+i*.7)*2.+i*.49,sin(a)*r)
		b.rotation=Vector3(0,PI-a,.26*sin(a*.8))
