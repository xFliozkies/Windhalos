extends Node3D
var birds=[]
var motes=CPUParticles3D.new()
var rain=CPUParticles3D.new()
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
	for part in [motes,rain,flakes]:
		add_child(part)
		var drops=part==rain
		var leaf=part==flakes
		part.amount=2600 if drops else 160
		part.lifetime=1.04 if drops else 9.
		part.preprocess=part.lifetime
		part.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		part.emission_box_extents=Vector3(14.,2. if drops else 6.,14.)
		part.direction=Vector3(.24,-1.,.06) if drops else Vector3(1.,-.63 if leaf else -.06,.27)
		part.spread=2. if drops else 23.
		part.gravity=Vector3.ZERO
		part.initial_velocity_min=21 if drops else 1.
		part.initial_velocity_max=28 if drops else 1.68
		part.scale_amount_min=.37
		part.scale_amount_max=1.24
		part.mesh=QuadMesh.new()
		part.mesh.size=Vector2(.012,.43) if drops else (Vector2(.11,.052) if leaf else Vector2(.026,.026))
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(.72,.86,.97,.48) if drops else (Color(1.,.44,.12,.82) if leaf else Color(2.,1.6,.55,.91))
		part.mesh.material=mat
		part.cast_shadow=0
		if leaf:
			part.angular_velocity_min=-210.
			part.angular_velocity_max=210.
		if drops:
			part.angle_min=-12.
			part.angle_max=-8.
func update(dt,pos,sky):
	elapsed+=dt
	motes.position=pos+Vector3(-4.,1.,0.)
	flakes.position=pos+Vector3(-5.,5.,0.)
	rain.position=pos+Vector3(-2.,10.,0.)
	rain.visible=sky.rain>.08
	motes.visible=not rain.visible
	flakes.visible=not rain.visible and pos.y<38.
	for i in birds.size():
		var b=birds[i]
		var a=elapsed*(.127+sin(i*3.)*.027)+i*.18
		var r=36.+cos(i*1.561)*12.
		b.position=flock+Vector3(cos(a)*r,20.+sin(a*3.+i*.7)*2.+i*.49,sin(a)*r)
		b.rotation=Vector3(0,PI-a,.26*sin(a*.8))
