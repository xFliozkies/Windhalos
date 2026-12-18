extends RefCounted
## Hand-shaped scaffold, spline-swept limbs, grooved heartwood and overlapping
## sprays of cutout leaves. All levels share an identical crown scaffold.
const BARK_SHADER = preload("res://canopy/bark.gdshader")
const LEAF_SHADER = preload("res://canopy/leaf.gdshader")
const ACER = preload("res://canopy/acer.png")
const SIENNA = preload("res://canopy/sienna.png")
const COLORS = [
	["671225","ed3215","ff9824"],
	["852023","ff6211","ffd24b"],
	["641536","e82434","ff8520"],
	["a83e0b","ffa416","ffed74"],
	["0f343d","328857","bed846"],
	["123239","449960","f5dd54"]
]
var rng = RandomNumberGenerator.new()
var family=0
var lod: int
var mesh: ArrayMesh
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var colors := PackedColorArray()
var index := PackedInt32Array()
var clouds: Array[Vector3] = []
var radii: Array[float] = []
var tall: float
var width: float
var weight: float
var lean: float
var shift: float

func make(variant_id:int,detail:int)->Mesh:
	family=variant_id
	var id := posmod(variant_id,6) if variant_id<6 else (5 if variant_id>=9 else 4)
	mesh=ArrayMesh.new()
	mesh.resource_name="Wind maple %d • L%d" % [id+1, detail]
	clouds.clear()
	radii.clear()
	lod=detail
	tall=[1.,1.14,.95,.88,1.17,1.03][id]
	width=[1.03,.83,1.03,1.14,.84,1.02][id]
	weight=[1.14,.84,.96,.98,1.,1.1][id]
	lean=[.9,-.16,-.96,.47,.28,.77][id]
	shift=[.3,1.,2.4,3.2,1.3,5.7][id]
	rng.seed=282364+family*4981
	if family>=6 and family<14:
		weight=[.68,.76,.51,.45,.38,1.02,.88,.66][family-6]
		tall=[1.52,1.21,1.73,1.35,1.15,.82,1.,.83][family-6]
		lean=[.12,-.72,.03,.18,.48,-.66,.8,-1.][family-6]
	if family>=14:rain_tree()
	else:_build()
	var bark := ShaderMaterial.new()
	bark.shader=BARK_SHADER
	bark.set_shader_parameter("grain",SIENNA)
	bark.set_shader_parameter("birch",float(family in [9,10]))
	bark.resource_name="Umber • fluted maple"
	_finish(bark)
	if family==13:return mesh
	# Approximate contact with the upper crown. Low fronds and willow trails can bend.
	var limits=Vector2(1.4,1.4)
	for i in clouds.size():
		var center=Vector2(clouds[i].x,clouds[i].y)
		if center.y>tall*4.:
			var spread=asin(clampf(radii[i]*.8/center.length(),0.,1.))
			limits.x=minf(limits.x,atan2(center.y,-center.x)-spread)
			limits.y=minf(limits.y,atan2(center.y,center.x)-spread)
		rng.seed=321947+i*43+id*517
		_cluster(clouds[i],radii[i])
	mesh.set_meta("fall_angles",limits)
	var leaf := ShaderMaterial.new()
	leaf.shader=LEAF_SHADER
	leaf.set_shader_parameter("sprays",ACER)
	leaf.set_shader_parameter("low",Color(COLORS[id][0]))
	leaf.set_shader_parameter("middle",Color(COLORS[id][1]))
	leaf.set_shader_parameter("crown",Color(COLORS[id][2]))
	leaf.set_shader_parameter("cutoff",[.41,.31,.21][lod])
	leaf.resource_name="Acer • flaring leaf"
	_finish(leaf)
	return mesh

func _finish(mat:Material):
	var data: Array=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	index.clear()
	vertices.clear()
	normals.clear()
	uv.clear()
	colors.clear()

func _r(minimum:float,maximum:float) -> float:
	return rng.randf_range(minimum,maximum)

func _dir(a:float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _tube(path:Array,thickness:Array,sides:int,smooth:bool=false):
	var p: Array[Vector3]=[]
	var radii_local: Array[float]=[]
	for j in path.size():
		p.append(path[j])
		radii_local.append(thickness[j]*weight)
		if smooth and lod==0 and j<path.size()-1:
			var steps:=4 if sides>10 else 2
			for k in range(1,steps):
				var fraction:=float(k)/steps
				p.append(path[j].cubic_interpolate(path[j+1],path[maxi(0,j-1)],path[mini(j+2,path.size()-1)],fraction))
				radii_local.append(lerpf(thickness[j],thickness[j+1],fraction)*weight)
	var length:=0.
	var spin:=0.
	var u:=Vector3.RIGHT
	var x_scale:=maxf(.27,roundf(thickness[0]*2.65))
	for j in p.size():
		var n:Vector3=(p[mini(p.size()-1,j+1)]-p[maxi(0,j-1)]).normalized()
		if absf(n.dot(u))>.999:
			u=n.cross(Vector3.UP)
		u=u.slide(n).normalized()
		var v:=n.cross(u)
		if j>0:
			length+=p[j-1].distance_to(p[j])
			spin=length*.29
		for k in (sides+1):
			var angle:=TAU*k/sides
			var rim:Vector3=u*cos(angle)+v*sin(angle)
			var groove:=angle*7.+spin
			var r:=radii_local[j]*(1.+.056*sin(groove)+.066*cos(angle*4.-spin))
			var point:Vector3=p[j]+r*rim
			var crease:float=cos(groove)*.16-sin(angle*4.-spin)*.11
			var nn:Vector3=(rim+(v*cos(angle)-u*sin(angle))*crease).normalized()
			var start:=vertices.size()
			vertices.append(point)
			normals.append(nn)
			uv.append(Vector2(angle/TAU*x_scale+.015*spin,length*.28))
			colors.append(Color(.81+.14*sin(groove)+.05*cos(angle*4.)-.31*exp(-maxf(point.y,0.)*3.),exp(-maxf(point.y,0.)*.91),0.))
			if j>0 and k>0:
				index.append_array(PackedInt32Array([start-sides-2,start-1,start,start-sides-2,start,start-sides-1]))

# Called immediately after the first tube, before any roots or branches are added.
func trunk_section(sides:int,height:float)->PackedVector3Array:
	var ring=PackedVector3Array()
	var stride=sides+1
	for i in sides:
		for j in range(i+stride,vertices.size(),stride):
			var a=vertices[j-stride]
			var b=vertices[j]
			if a.y<=height and b.y>height:
				ring.append(a.lerp(b,(height-a.y)/(b.y-a.y)))
				break
	ring.reverse()
	return ring

func record_trunk(sides:int):
	var rim=trunk_section(sides,.43)
	mesh.set_meta("cut_rim",rim)
	mesh.set_meta("foot_rim",trunk_section(sides,0.))
	var radius=0.
	for point in rim:radius+=Vector2(point.x,point.z).length()
	mesh.set_meta("cut_radius",radius/rim.size())

func _build():
	# The trunk bends twice, with an asymmetric sweep in the upper crown.
	var stem:Array=[
		Vector3(0,-.86,0),Vector3.ZERO,Vector3(.08,.4,0),Vector3(-.08,1.12,.22),
		Vector3(-.35*lean,2.18,.12),Vector3(.28*lean,3.19,-.21),
		Vector3(.91*lean,4.15,-.45),Vector3(1.06*lean,5.35,-.14),
		Vector3(.76*lean,6.7,.26),Vector3(1.36*lean,7.9,.06),
		Vector3(1.21*lean,8.8,-.29),Vector3(1.93*lean,9.96,.3)]
	for j in stem.size():
		stem[j].y*=tall
	if lod<2:
		_tube(stem,[.77,.8,.68,.525,.485,.443,.338,.284,.235,.148,.091,.023],[24,9][lod],true)
		record_trunk([24,9][lod])
	else:
		_tube([stem[0],stem[4],stem[6],stem[10]],[.68,.51,.36,.09],5)
	for j in 10:
		var a:=TAU*j/10+_r(-.12,.12)
		var wide:=_r(.72,1.2)
		var at:Vector3=stem[3].lerp(stem[4],.122+.11*sin(a*4.))
		var path:Array=[
			at+_dir(a-.17)*.19,
			stem[3].lerp(stem[2],.34)+_dir(a-.09)*.40*weight,
			stem[2]+_dir(a)*.553*weight,
			_dir(a+.07)*.98*wide+Vector3.UP*.126,
			_dir(a-.14)*1.38*wide+Vector3.UP*.04,
			_dir(a+.01)*1.96*wide-Vector3.UP*.09,
			_dir(a+.12)*2.28*wide-Vector3.UP*.56]
		if lod==0:
			_tube(path,[.133,.18,.265,.209,.153,.081,.02],10,true)
			_tube([path[3],path[3]+_dir(a+.66)*.64-Vector3.UP*.1,path[3]+_dir(a+1.)*.97-Vector3.UP*.46],[.137,.081,.02],6)
		elif lod==1:
			_tube([path[0],path[3],path[5],path[6]],[.37,.25,.071,.01],4)
	if family>=6 and family<14:
		orchard(stem)
		return
	for j in 12:
		var at:=4+int(j*.5)
		var angle:=j*2.4+shift+_r(-.2,.2)
		var distance:=width*(4.42-.019*j*j+_r(-.5,.54))
		var level:=tall*(5.23+j*.402+_r(-.57,.38))
		var target:=_dir(angle)*distance+Vector3(lean*level*.221,level,0)
		var start:Vector3=stem[at].lerp(stem[at+1],.36*(j%2))
		var end:Vector3=target-start
		var bend:=_dir(angle+PI*.5)*_r(-.61,.58)
		var rise:=Vector3.UP
		var branch:Array=[start,start+end*.223+bend*.73+rise*.18,start+end*.48+bend-rise*.11,start+end*.74-bend*.4-rise*.32,target-rise*.4,target+rise*.31]
		var fat:=1.-j*.047
		if lod==0:
			_tube(branch,[fat*.285,fat*.211,fat*.163,fat*.097,.043,.007],10,true)
		elif lod==1:
			_tube([start,branch[2],branch[3],target],[fat*.25,fat*.162,fat*.095,.025],5)
		elif j<6:
			_tube([start,branch[2],target],[fat*.27,fat*.17,.049],3)
		clouds.append(target)
		radii.append(_r(1.25,1.74))
		for side in [-1,1]:
			var split:Vector3=branch[3 if side==1 else 2]
			var delta:=_dir(angle+side*_r(.79,1.86))*_r(1.21,2.14)
			var out:=split+delta+rise*_r(.73,1.46)
			var elbow:=split+delta*.55+rise*.16
			var tip:=out-delta*.18-rise*.31
			if lod==0:
				_tube([split,elbow,tip,out],[.093*fat,.064*fat,.031,.006],6,true)
				_tube([elbow,elbow+(out-elbow)*.65-end*.096, out-end*.224],[.041,.023,.005],5)
				_tube([branch[3],target+delta*.35-rise*.24, target+delta*.64+rise*.21],[.048,.029,.008],5)
			elif lod==1:
				_tube([split,elbow,out],[.099*fat,.063*fat,.015],3)
			clouds.append(out)
			radii.append(_r(.79,1.37))
	clouds.append(stem[11])
	radii.append(1.79)

func _cluster(center:Vector3,radius:float):
	var heat:=_r(-.145,.135)+center.y/(tall*10.)*.23
	if family>=14:heat=.04+center.y/tall*.018+_r(-.1,.1)
	var layers:int=([18,6,2][lod] if family>=6 else [42,11,3][lod])
	for i in layers:
		var a:=TAU*float(i)*.381966+_r(-.33,.33)
		var bias:=_r(-.9,1.)
		var axis:=_dir(a)*sqrt(1.-bias*bias)+Vector3.UP*bias
		var offset:Vector3=axis*Vector3(1.,.61,1.)*_r(.39,.95)*[1.,.82,.49][lod]
		var point:=center+offset*radius
		var normal:Vector3=(axis+Vector3.UP*(.68 if lod==2 else .61)).normalized()
		var plane:Vector3=(_dir(a+_r(-1.,1.))+Vector3.UP*_r(-1.75,1.78)).normalized()
		if i<3:
			# Inclined, intersecting sprays preserve a soft distant silhouette.
			var h:=center.x*1.76+center.z*.61
			plane=(_dir(h+float(i)*TAU/3.)+Vector3.UP*.707).normalized()
		var x:=plane.cross(Vector3.UP)
		if x.length_squared()<.001:
			x=Vector3.RIGHT
		x=x.normalized()
		var y:=plane.cross(x)
		var scale:float=_r(.89,1.21)*[.526,.852,1.165][lod]*radius
		var t:=rng.randi_range(0,3)
		var base:=vertices.size()
		var light:=_r(-.15,.09)+heat
		var twist:=_r(-.64,.64)
		x=x.rotated(plane,twist)*scale
		y=y.rotated(plane,twist)*scale
		for uv0 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var delta:Vector3=(x*(2.*uv0.x-1.)+y*(2.*uv0.y-1.))*Vector3(1.,.68,1.)
			var ambient:=clampf(.335+light+(offset.y+delta.y/radius)*.43,0.,1.)
			vertices.append(point+delta)
			normals.append((normal*.54+delta/scale*.52+Vector3.UP*.31).normalized())
			colors.append(Color(ambient,.92,0.))
			uv.append((uv0+Vector2(t%2,t/2))*.5)
		if lod==0:
			# Camber each spray and turn its outer leaves toward the light.
			vertices.append(point+(.17*plane+.06*Vector3.UP)*scale)
			normals.append((normal+Vector3.UP*.52).normalized())
			colors.append(Color(clampf(.365+light+offset.y*.46,0.,1.),.89,0.))
			uv.append((Vector2(.5,.5)+Vector2(t%2,t/2))*.5)
			index.append_array(PackedInt32Array([base,base+1,base+4,base+1,base+2,base+4,base+2,base+3,base+4,base+3,base,base+4]))
		else:
			index.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))

func orchard(stem):
	var conifer=family<9
	var willow=family in [11,12]
	var count=[31,23,42,15,19,12,16,7][family-6]
	for j in count:
		var t=float(j)/count
		var at=3.+t*7.5
		var a=shift+j*2.4
		var start=stem[int(at)].lerp(stem[int(at)+1],fmod(at,1.))
		var length=(3.4 if conifer else 2.18)*(1.-.86*t)+.4
		if willow:length=4.3-t*1.6
		var end=start+_dir(a)*length+Vector3.UP*(.34 if conifer else 2.45)
		var elbow=start.lerp(end,.5)+Vector3.UP*(-.44 if conifer else .65)
		if family==13:end.y-=_r(.2,2.)
		if lod<2 or j%3==0:_tube([start,elbow,end],[.22*(1.-.6*t),.11,.021],7 if not lod else 4,true)
		if family==13:continue
		clouds.append(end)
		radii.append((1.24-.54*t) if conifer else 1.37)
		if conifer:
			clouds.append(elbow+Vector3.UP*.39)
			radii.append(1.45-.6*t)
		if willow:
			for k in 3:
				var drop=end+_dir(a+k*.46)*.87
				var tip=drop-Vector3.UP*_r(2.,4.)
				if lod==0:_tube([end,drop,tip],[.08,.037,.012],5,true)
				for i in 3:
					clouds.append(drop.lerp(tip,i*.5))
					radii.append(.69-i*.095)
	clouds.append(stem[11])
	radii.append(.99)

func rain_tree():
	var h=[25.,31.,16.][family-14]
	var u=Vector3.UP
	weight=1. if family!=16 else .63
	tall=h*.1
	var fork=h*(.39 if family==15 else .61)
	_tube([-u,u*.6,u*3,u*fork*.7,u*fork],[1.7,1.29,.94,.78,.61],28)
	record_trunk(28)
	for i in 7:
		var d=_dir(i*TAU/7+.12*sin(i))
		var q=d*_r(2.2,3.7)*weight
		_tube([u*_r(2.6,5.)+d*.58,d*1.17*weight+u*1.36,q*.78+u*.35,q-u*.65],[.29,.49,.33,.15],9)
		_tube([d*.79*weight+u*1.6,q*.52,q*.63-u*.84],[.38,.52,.29],8)
	for j in (2 if family==15 else 3):
		var tip=u*(h-j*1.47)+_dir(j*TAU/3.+family)*h*.14
		var base=u*fork
		_tube([base-u*.33,base.lerp(tip,.31)+_dir(j)*.56,tip],[.61,.42,.12],12)
		for k in 6:
			var d=_dir(k*2.4+j)
			var start=base.lerp(tip,.23+.096*k)
			var end=tip+d*(.23*h*(1.-.09*k))-u*(5-k)*1.06
			_tube([start,start.lerp(end,.58)-u*.76,end],[.26,.16,.044],7)
			clouds.append(end)
			radii.append(_r(.135,.207)*h)
			if k==0 or k==2:
				var loop=[]
				var widths=[]
				for n in 17:
					var t=n/16.
					loop.append(start.lerp(end,t)-u*sin(t*PI)*(start.y-3.-j))
					widths.append(.056+.02*cos(t*TAU))
				_tube(loop,widths,5)
