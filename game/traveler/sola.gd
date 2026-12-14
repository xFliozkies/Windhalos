extends Node3D
const Wing=preload("wing.gd")
var rig=Skeleton3D.new()
var head
var coat
var wings=[]
var hand=Node3D.new()
var mat=ShaderMaterial.new()
var clock=0.
var phase=0.
var stride=0.
var spread=0.
var stroke=0.
var power=0.
var lean=0.
var bank=0.
var brace=0.
var use=0.
var swim=0.
var air=0.
var first=false:
	set(value):
		if first==value:return
		first=value
		head.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if first else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for wing in wings:wing.perspective(first)
var run_blend=0.
var previous_speed=0.
var grasp=false
var tool=""
var windup=0.
var gather_low=0.
var draw_amount=0.
var feet=[0.,0.]
var slopes=[0.,0.]
var tilt=0.
var facing=0.
var step_event=false
static var cache={}
static var names=[]
func word(f):return f.get_buffer(f.get_32()).get_string_from_ascii()
func read_mesh():
	var f=FileAccess.open("res://traveler/sola.bin",FileAccess.READ)
	for j in f.get_32():names.append(word(f))
	for part in f.get_32():
		var label=word(f)
		var count=f.get_32()
		var data=f.get_buffer(count*48).to_float32_array()
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		var p=PackedVector3Array()
		var n=PackedVector3Array()
		var c=PackedColorArray()
		var b=PackedInt32Array()
		var w=PackedFloat32Array()
		for i in range(0,data.size(),12):
			p.append(Vector3(data[i],data[i+1],data[i+2]))
			n.append(Vector3(data[i+3],data[i+4],data[i+5]))
			c.append(Color(data[i+6],data[i+7],data[i+8]))
			b.append_array(PackedInt32Array([data[i+9],data[i+10],0,0]))
			w.append_array(PackedFloat32Array([1.-data[i+11],data[i+11],0.,0.]))
		a[Mesh.ARRAY_VERTEX]=p
		a[Mesh.ARRAY_NORMAL]=n
		a[Mesh.ARRAY_COLOR]=c
		a[Mesh.ARRAY_BONES]=b
		a[Mesh.ARRAY_WEIGHTS]=w
		a[Mesh.ARRAY_INDEX]=f.get_buffer(f.get_32()*4).to_int32_array()
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		cache[label]=mesh
func _ready():
	if cache.is_empty():read_mesh()
	mat.shader=preload("paint.gdshader")
	add_child(rig)
	var skin=Skin.new()
	for b in names:
		rig.add_bone(b)
		skin.add_bind(rig.find_bone(b),Transform3D.IDENTITY)
	for part in cache:
		var m=MeshInstance3D.new()
		m.mesh=cache[part]
		m.material_override=mat
		m.skin=skin
		m.skeleton=".."
		m.extra_cull_margin=2.
		rig.add_child(m)
		if part=="head":head=m
		else:coat=m
	for s in [-1,1]:
		var pivot=Node3D.new()
		add_child(pivot)
		var wing=Wing.new()
		pivot.add_child(wing)
		wings.append(wing)
	add_child(hand)
	animate(0.,0.)
func around(p:Vector3,r:Vector3):
	var b=Basis.from_euler(r)
	return Transform3D(b,p-b*p)
func set_joint(id,t):rig.set_bone_pose(rig.find_bone(id),t)
func contact_offset(i):
	var u=fposmod(phase+(PI if i==0 else 0.)-PI*.5,TAU)/PI
	var length=lerpf(1.48,3.64,run_blend)
	var stance=lerpf(1.,.57,run_blend)
	var swing=clampf((u-stance)/(2.-stance),0.,1.)
	return Vector2((stance*.5-minf(u,stance)+stance*smoothstep(0.,1.,swing))*length*.5*stride,sin(PI*swing)*stride)
func animate(dt,speed):
	if dt==0.:speed=previous_speed
	previous_speed=speed
	clock+=dt
	stride=move_toward(stride,clampf(speed*.48,0.,1.)*(1.-air),dt*6.)
	run_blend=move_toward(run_blend,smoothstep(2.,6.,speed),dt*4.)
	var run=run_blend
	var old=phase
	phase+=dt*TAU*speed/lerpf(1.48,3.64,run)
	step_event=floori((phase+1.57)/PI)!=floori((old+1.57)/PI) and stride>.4
	stroke+=dt*(3.55+power*2.35)
	var beat=sin(stroke)*power
	var breath=sin(clock*2.32)
	var bob=.005*breath+.027*stride*cos(phase*2.)-.052*stride-.238*brace+.032*beat
	var body=Transform3D(Basis.IDENTITY,Vector3(0,bob+minf(feet[0],feet[1])*.55,-brace*.118))
	var pelvis=Vector3(0,.927,0)
	var pitch=.48*gather_low*use+.035+.152*stride+1.03*lean+.39*brace+.66*swim
	var torso=body*around(pelvis,Vector3(pitch,.12*sin(phase)*stride+.33*use-.26*windup,bank-.08*use))
	set_joint("torso",torso)
	set_joint("tail",torso*around(Vector3.UP,Vector3(.09+.17*stride+.067*sin(clock*3.),0,.04*breath)))
	var face=torso*around(Vector3.UP*1.45,Vector3(-pitch*.69-tilt*.41+.026*breath,.067*sin(clock*1.4)+facing,-bank*.44))
	set_joint("face",face)
	set_joint("knot",face*around(Vector3(0,1.72,-.1),Vector3(.07*sin(clock*4.)+.1*beat,0,.065*breath)))
	var lid=1.-.99*exp(-pow((fmod(clock,3.85)-2.82)*17.,2))
	set_joint("blink",face*Transform3D(Basis.from_scale(Vector3(1,lid,1)),Vector3(0,1.576*(1.-lid),0)))
	for i in 2:
		var s=i*2-1
		var suffix=str(s)
		var wave=sin(phase)*s*stride
		var lift=maxf(0.,cos(phase)*s)*stride
		var hip=Vector3(.094*s,.927,0.)
		var knee=Vector3(.094*s,.505,.011)
		var ankle=Vector3(.094*s,.102,0.)
		# A linear support phase moves the boot back by ground distance.
		var offset=contact_offset(i)
		lift=offset.y
		var dz=offset.x-(.57+.048*s)*lean-.119*air+.14*swim*sin(clock*5.+i*PI)
		var dy=feet[i]+lift*(.135+.14*run)+(.455+.041*s)*lean+.11*air+.18*swim
		var delta=Vector2(ankle.y+dy-(body*hip).y,dz-body.origin.z)
		var angle=atan2(delta.y,-delta.x)
		var bend=acos(clampf(delta.length()/.826,.04,1.))
		var leg=body*around(hip,Vector3(-angle-bend,0,.027*s))
		var shin=leg*around(knee,Vector3(2.*bend,0,0))
		set_joint("leg"+suffix,leg)
		set_joint("shin"+suffix,shin)
		set_joint("foot"+suffix,shin*around(ankle,Vector3(angle-bend+slopes[i]+.65*air+.4*lift,0,0)))
		var shoulder=Vector3(.211*s,1.322,0)
		var reach=use if s==-1 else 0.
		var lift_arm=windup if s==-1 else 0.
		if s==-1:reach+=draw_amount*.35
		var arm=torso*around(shoulder,Vector3(.2+wave*.63-(1.39-.42*gather_low)*reach-1.29*lift_arm+.26*lean+.69*swim*sin(clock*4.+s),0,s*(.16+.21*lift_arm+.67*lean+.62*swim+.026*breath)))
		var fore=arm*around(Vector3(.211*s,1.052,0),Vector3(-.32-.51*stride+.13*reach-.94*lift_arm-.38*float(grasp and s==-1)*(1.-reach),s*.15,-s*.08))
		set_joint("arm"+suffix,arm)
		set_joint("fore"+suffix,fore)
		set_joint("hand"+suffix,fore)
		set_joint("grip"+suffix,fore*around(Vector3(.211*s,.698,0),Vector3(0,0,-s*(.25+.95*float(grasp and s==-1)))))
		if s==-1:
			hand.position=fore*Vector3(-.181,.698,.01)
			if tool in ["axe","hammer"]:
				hand.rotation=Vector3(.57+1.23*reach-1.68*lift_arm,.03,.44*(1.-reach))
			elif tool=="bucket":
				hand.rotation=Vector3(-.54*reach+.064*breath,0.,-.12)
			else:
				hand.rotation=Vector3(.35+1.11*reach,.0,.15)
		var wing=wings[i]
		wing.get_parent().transform=torso*around(Vector3(.097*s,1.343,-.175),Vector3(-pitch*spread,0,0))*Transform3D(Basis.from_scale(Vector3(s,1.,1.)),Vector3(.097*s,1.343,-.175))
		wing.bend(spread,beat+.06*breath,sin(stroke-.75)*power,clock,spread-lean)
