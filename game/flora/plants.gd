extends RefCounted
## Windhalos botanical studies. Local Y = botanical height, also stored in UV.x
## to keep vertex flex independent of landscape altitude. All colours use sRGB.
const U := Vector3.UP
const GOLDEN := 2.39996323
const FOLIAGE = preload("res://flora/petals.gdshader")
var pos: PackedVector3Array
var normals: PackedVector3Array
var dye: PackedColorArray
var indices: PackedInt32Array
var flex: PackedVector2Array
var far: bool

func make(variant_id:int,lod:int)->Mesh:
	pos.clear()
	normals.clear()
	dye.clear()
	indices.clear()
	flex.clear()
	far = lod != 0
	match variant_id:
		0,1,2: flowers(variant_id)
		3: fern()
		4: toadstools()
		5: tea()
		6: reed()
		7,8,9: rainforest(variant_id)
		10: lunar_lantern()
		11: silk_plume()
		12: sun_spear()
		13: coral_agave()
		_: return null
	var a = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = dye
	a[Mesh.ARRAY_TEX_UV] = flex
	a[Mesh.ARRAY_INDEX] = indices
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat = ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("flex",[1.3,1.4,1.1,0.9,0.035,0.38,0.84,.55,.31,.09,.48,1.1,.38,.04][variant_id])
	m.surface_set_material(0,mat)
	return m

func put(v:Vector3,c:Color,n:Vector3=U,vein:float=0.0)->int:
	pos.append(v)
	normals.append(n.normalized())
	dye.append(c)
	flex.append(Vector2(v.y,vein))
	return pos.size()-1

func tri(a:int,b:int,c:int):
	indices.append(a)
	indices.append(b)
	indices.append(c)

func quad(a:int,b:int,c:int,d:int):
	tri(a,b,c)
	tri(a,c,d)

func rad(a:float)->Vector3:
	return Vector3(cos(a),0,sin(a))

# Loft a branch between gently flared sections.
func lathe(p:Vector3,axis:Vector3,profile:Array,colors:Array,sides:int):
	var e = axis.normalized()
	var s = e.cross(Vector3.FORWARD).normalized()
	var f = s.cross(e)
	var start = pos.size()
	for j in profile.size():
		var lo:Vector2 = profile[max(0,j-1)]
		var hi:Vector2 = profile[min(j+1,profile.size()-1)]
		var ring:Vector2 = profile[j]
		for k in sides:
			var theta = k*TAU/sides
			var r = cos(theta)*s+sin(theta)*f
			var n = (r*(hi.y-lo.y) - e*(hi.x-lo.x)).normalized()
			var i = put(p+axis*ring.y+r*ring.x,colors[j],n+U*0.42)
			if j>0:
				var t = start+j*sides+(k+1)%sides
				if lo.x>0.0: tri(i-sides,t-sides,t)
				if ring.x>0.0: tri(i-sides,t,i)

func stem(a:Vector3,b:Vector3,width:float,c:Color,d:Color):
	if far:
		var x = (b-a).normalized().cross(rad(a.x*3.0)).normalized()*width*1.5
		var i = put(a-x,c)
		quad(i,put(a+x,c),put(b+x*0.7,d),put(b-x*0.7,d))
	else:
		lathe(a,b-a,[Vector2(width,0),Vector2(width*0.64,1)],[c,d],4)

# Creased blade with bent apex and painted central vein.
func blade(a:Vector3,v:Vector3,w:float,bow:float,c:Color,d:Color,detail:bool=true):
	var o = v.cross(U).normalized()
	var mid = a+v*0.49+U*bow
	var base = put(a,c,U,0.5)
	var mixc = c.lerp(d,0.59)
	var l = put(mid-o*w,mixc,U-o*0.55,0.02)
	var r = put(mid+o*w,mixc.lightened(0.035),U+o*0.55,0.98)
	var tip = put(a+v,d,v.normalized()+U,0.5)
	if far or !detail:
		tri(base,l,r)
		tri(l,r,tip)
	else:
		var spine = put(mid-U*w*0.36,mixc.lerp(d,0.45),U,0.5)
		var l2 = put(mid.lerp(a+v,0.52)-o*w*0.67+U*bow*0.27,mixc.lerp(d,0.27),U-o*0.61,0.02)
		var r2 = put(mid.lerp(a+v,0.52)+o*w*0.67+U*bow*0.22,mixc.lerp(d,0.42),U+o*0.61,0.98)
		tri(base,l,spine)
		tri(base,spine,r)
		quad(l,l2,tip,spine)
		quad(spine,tip,r2,r)

func lunar_lantern():
	for j in (5 if far else 10):
		blade(Vector3.ZERO,rad(j*GOLDEN)*.32+U*.16,.075,.12,Color("214667"),Color("51dec9"))
	for j in 3:
		var top=rad(j*GOLDEN)*.18+U*(.54+j*.18)
		stem(Vector3.ZERO,top,.016,Color("214667"),Color("9572db"))
		lathe(top,U,[Vector2(.03,0),Vector2(.115,.12),Vector2(.06,.22),Vector2(0,.27)],
			[Color("723aca"),Color("ca98ff"),Color("99f6ed"),Color("fffbea")],5 if far else 9)
		for i in 5:
			blade(top,rad(i*TAU/5.)*.16+U*.17,.054,-.035,Color("4a3188"),Color("e2b8ff"),false)

func silk_plume():
	for j in (6 if far else 15):
		var d=rad(GOLDEN*j)
		blade(Vector3.ZERO,d*.27+U*(.18+.04*(j%5)),.022,.14,Color("527231"),Color("bfda72"),false)
	for j in (3 if far else 5):
		var tip=rad(GOLDEN*j)*.2+U*(.63+.09*(j%3))
		stem(Vector3.ZERO,tip,.009,Color("759539"),Color("e3d595"))
		lathe(tip,U+Vector3.RIGHT*.33,[Vector2(.012,0),Vector2(.045,.08),Vector2(0,.28)],
			[Color("bca158"),Color("fff0bf"),Color("fffcea")],3 if far else 5)

func sun_spear():
	for j in (6 if far else 13):
		blade(Vector3.ZERO,rad(GOLDEN*j)*.38+U*(.22+.08*(j%3)),.042,.17,Color("705024"),Color("e8b440"))
	var tip=U*.89
	stem(Vector3.ZERO,tip,.026,Color("79572b"),Color("bd5a26"))
	stem(tip,tip+U*.32,.019,Color("bd5a26"),Color("ffcf44"))
	for j in (7 if far else 16):
		var t=float(j)/(7 if far else 16)
		blade(tip+U*t*.32,rad(j*GOLDEN)*(.18-.1*t)+U*.13,.055,-.025,Color("bd3017"),Color("ffcf44"),false)

func coral_agave():
	for j in (9 if far else 19):
		var t=float(j)/(9 if far else 19)
		var d=rad(j*GOLDEN)
		blade(Vector3.ZERO,d*(.58-.49*t)+U*(.14+.62*t),.105,-.045,Color("254e4d"),Color("9fd6b3"))
	for j in 3:
		var tip=rad(j*GOLDEN)*.23+U*(.66+.1*j)
		stem(Vector3.ZERO,tip,.016,Color("557059"),Color("d9543b"))
		lathe(tip,U,[Vector2(.035,0),Vector2(.067,.075),Vector2(0,.16)],
			[Color("bb3326"),Color("ff7046"),Color("ffda62")],4 if far else 7)

func flowers(kind:int):
	var count = [7,6,6][kind]
	for j in count:
		var dir = rad(j*GOLDEN)
		var h = [0.61,0.68,0.83][kind] - (j%4)*0.048 - j*0.012
		var p = dir*sqrt(j*0.021)+U*h
		var a = dir*sqrt(j*0.010)-U*0.134
		var b = a.lerp(p,0.48)+rad(j*4.2)*0.029
		if kind==2: b = p-U*0.24
		if !far:
			stem(a,b,0.009,Color("364322"),Color("5e882e"))
			stem(b,p,0.006,Color("5e882e"),Color("9db130"))
		else:
			stem(a,b if kind==2 else p,0.007,Color("3b6625"),Color("819937"))
		for k in (3 if far else 7):
			var v = rad(j+k*GOLDEN)
			var f = k*(0.25 if far else 0.086) +0.216
			var root = a.lerp(b if kind==2 else p,f) if far else (a.lerp(b,f*2) if f<0.5 else b.lerp(p,(f-0.5)*2))
			blade(root,(v*0.16+U*0.076)*(1.37-f),0.042*(1.21-f),0.03,Color("296039"),Color("95bb44"))
		if kind==2: lupine(p,j)
		else: bloom(p,(U+dir*0.7+rad(j*5.1)*0.44).normalized(),kind==1,j)

func bloom(p:Vector3,n:Vector3,gold:bool,j:int):
	var e = n.cross(Vector3.FORWARD).normalized()
	var f = n.cross(e)
	var count = 6 if gold else (8 if far else 11)
	var c = Color("eb4208") if gold else Color("ff9b29")
	var d = Color("ff9910").lerp(Color("ffcf16"),(j%3)*0.26) if gold else Color("fff8e5")
	for k in count:
		var theta = k*TAU/count+float(j)
		var v = e*cos(theta)+f*sin(theta)
		var side = v.cross(n)
		var r = (0.084 if gold else 0.077)*(1.0-0.043*(j%4)+0.052*sin(k*4.1))
		var w = r*(0.59 if gold else (0.35 if far else 0.26))
		var tip = p+v*r+n*r*((0.75 if gold else 0.18)+0.22*sin(theta*3.0))
		var m = p.lerp(tip,0.68)-n*r*0.069
		if far:
			quad(put(p,c,n),put(m-w*side,d,n),put(tip+v*0.01,d,n),put(m+w*side,d,n))
		else:
			var pigment = c.lerp(d,0.76)
			var i = put(p,c,n,0.5)
			var l = put(m-side*w,pigment,n-side*0.27,0.03)
			var r1 = put(m+side*w,pigment,n+side*0.27,0.97)
			var edge = put(tip-side*w*0.7,d,n-side*0.31,0.05)
			var edge2 = put(tip+side*w*0.7,d,n+side*0.31,0.95)
			var core = put(m-n*w*0.14,d,n,0.5)
			tri(i,l,core)
			tri(i,core,r1)
			tri(core,l,edge)
			tri(core,r1,edge2)
			tri(core,edge,put(tip+v*0.006,d,n,0.5))
			tri(core,edge2,pos.size()-1)
	if !far:
		lathe(p,n,[Vector2(0.019,0.001),Vector2(0.021,0.009),Vector2(0.014,0.02),Vector2(0,0.022)],
			[Color("872e0a"),Color("613110") if gold else Color("f07705"),Color("e57a12") if gold else Color("ffd815"),Color("ffbf21")],9)

func lupine(p:Vector3,j:int):
	var a = p - U*0.24
	var c = Color("35269d").lerp(Color("5935bc"),j*0.14)
	var d = Color("949aff")
	if far:
		lathe(a,U,[Vector2(0.032,0),Vector2(0.052,0.095),Vector2(0.018,0.221),Vector2(0,0.252)],[c,c.lerp(d,0.26),d,Color("e1d5ff")],4)
		for k in 10:
			var t = k*0.094
			var v = rad(k*GOLDEN+j)
			var w = v.cross(U)*(0.059-t*0.035)
			var base = a+U*0.22*t
			tri(put(base-w*0.72,c),put(base+w*0.72,c),put(base+v*(0.093-0.056*t)+U*0.062,Color("c2adff")))
		return
	for k in 29:
		var t = k/29.0
		var root = a+U*t*0.237
		var v = rad(k*GOLDEN+j)
		var size = (1.0-t*t*0.78)
		var tip = root+(v*0.065+U*0.036)*size
		var base = c.lerp(d,t*0.68)
		var light = Color("544add").lerp(Color("b596fc"),t)
		blade(root,tip-root,0.031*size,-0.011*size,base,light)
		blade(tip.lerp(root,0.5),(v*0.016+U*0.045)*size,0.019*size,-0.004,base,Color("ceafff"),false)

func fern():
	for j in 13:
		var dir = rad(j*GOLDEN)
		var side = dir.cross(U)
		var length = 0.73-j*0.029+0.048*cos(j*1.53)
		var h = 0.33+j*0.028
		var a = -U*0.07+dir*0.03
		var c = Color("114738").lerp(Color("749530"),j*0.022)
		var d = Color("459334").lerp(Color("9bc840"),j*0.059)
		if far:
			var kink = dir*length*0.21+U*(h*0.48+0.20-j*0.009)
			blade(a,kink-a,0.043,0.046,c,c.lerp(d,0.58))
			blade(kink,dir*length+U*h-kink,0.067,0.05,c.lerp(d,0.28),d)
			for k in 4:
				var root = kink.lerp(dir*length+U*h,k*0.22)
				for signum in [-1,1]:
					blade(root,dir*0.086+side*(signum*0.112),0.045,0.018,c.lerp(d,0.41),d)
			continue
		for k in 14:
			var t = (k+1)/14.0
			var b = dir*length*t*t+U*(h*t+(0.20-j*0.009)*sin(t*PI))
			stem(a,b,0.008-0.004*t,c.lerp(d,t*0.62),c.lerp(d,t))
			if k>=2:
				for s in [-1,1]:
					var r = a.lerp(b,0.39+s*0.26)
					var len_leaf = sin(pow(t,1.6)*PI)*0.074+0.026
					var v = side*(len_leaf*s)+dir*(0.036+t*0.029)+U*(0.049-0.067*t)
					blade(r,v,0.18*len_leaf+0.009,0.008,c.lerp(d,t*0.55),d,true)
			a = b

func toadstools():
	for j in 5:
		var scale = 1.0-j*0.121
		var a = rad(j*GOLDEN)*sqrt(j*0.075)
		var n = (U+rad(j*5.5)*0.24).normalized()
		var height = 0.32*scale
		var r = 0.15*scale
		var p = a+n*height
		var c = Color("98222c")
		var d = Color("ee4624").lerp(Color("ff8f26"),j*0.17)
		var gill = Color("ffe5ba")
		if far:
			lathe(a,n,[Vector2(0.057*scale,-0.17),Vector2(0.032*scale,height)],[Color("ac7651"),gill],4)
			lathe(p,n*r,[Vector2(r,-0.22),Vector2(r*0.59,0.42),Vector2(0,0.55)],[c,d,d],7)
			continue
		lathe(a,n*scale,[
			Vector2(0.047*scale,-0.15/scale),Vector2(0.058*scale,0.03),Vector2(0.039*scale,0.15),
			Vector2(0.025*scale,0.231),Vector2(0.051*scale,0.219),Vector2(0.032*scale,0.245),Vector2(0.041*scale,0.32)
		],[Color("523429"),Color("be8650"),Color("fff6da"),Color("ba764c"),Color("f0d695"),Color("fff2cc"),Color("9a4e35")],11)
		lathe(p,n*r,[
			Vector2(0,-0.11),Vector2(r*0.77,-0.26),Vector2(r,-0.23),Vector2(r*1.01,-0.14),Vector2(0.83*r,0.16),Vector2(r*0.54,0.45),Vector2(r*0.30,0.54),Vector2(0,0.59)
		],[Color("9f6034"),Color("dfa76a"),gill,c,c.lerp(d,0.6),d,d,d.lightened(0.09)],17)
		var e = n.cross(Vector3.FORWARD).normalized()
		var f = n.cross(e)
		for k in 19:
			var t = (k+0.6)/19.0
			var v = cos(k*GOLDEN)*e+sin(k*GOLDEN)*f
			var q = p+r*(v*sqrt(t)*0.88+n*(0.58-0.47*t))
			var size = r*(0.043+0.044*(1.0+cos(k*1.88))/2.0)
			lathe(q,(v*sqrt(t)+n).normalized()*size,[Vector2(size*1.4,-0.72),Vector2(size,0.32),Vector2(0,0.62)],[Color("ffb35d"),gill,Color("fffadf")],5)

func tea():
	for j in 19:
		var a = rad(j*GOLDEN)*0.20-U*0.18
		var dir = rad(j*GOLDEN)
		var h = 0.52+0.034*j+sin(j*1.74)*0.11
		var p = dir*(0.77-0.04*j)+U*h
		var b = a.lerp(p,0.55)+dir*0.13
		stem(a,b,0.033,Color("482e27"),Color("563c22"))
		stem(b,p,0.018,Color("583b25"),Color("9a952c"))
		for k in (7 if far else 12):
			var t = (k+1)/(7.0 if far else 12.0)
			var base = b.lerp(p,t)
			var d = Color("53a04b").lerp(Color("bed535"),base.y*0.46+t*0.25)
			var c = Color("114036").lerp(Color("287241"),t)
			var v = rad(j+k*GOLDEN+0.82)
			var end = base+v*0.19+U*(0.08+sin(k*2.4)*0.04)
			blade(base,end-base,0.128 if far else 0.072,0.042,c,d)
			if !far:
				var v2 = rad(j+k*GOLDEN+1.61)
				blade(base,v2*0.148+U*(0.19-0.08*t),0.055,0.03,c,d.lightened(0.09))
				if j%3==1 and k==10:
					for offset in [0.065,-0.055,0.0]:
						var berry = base+v*0.065+v2*offset+U*0.115
						stem(base,berry,0.004,Color("887039"),Color("bf8342"))
						lathe(berry,U,[Vector2(0,-0.024),Vector2(0.028,0),Vector2(0.024,0.024),Vector2(0,0.029)],
							[Color("762036"),Color("df3623"),Color("ff8431"),Color("8c3e1f")],7)

func reed():
	for j in 14:
		var v = rad(j*GOLDEN)
		var a = v*sqrt(j*0.006)-U*0.187
		var p = v*(sqrt(j*0.013)+0.02)+U*(1.32-j*0.052+sin(j*1.72)*0.12)
		var c = Color("43592d")
		var d = Color("c2bf32")
		stem(a,p,0.009,c,Color("e4be54"))
		for k in (3 if far else 6):
			var f = (k+0.5)*0.084
			var start = a.lerp(p,f)
			var spread = rad(j+k*GOLDEN)*(0.39+sin(j)*0.116)
			var along = spread.cross(U).normalized()
			var rise = 0.39+k*0.027
			var length_steps = 2 if far else 6
			var last = pos.size()
			for step in length_steps+1:
				var t = step/float(length_steps)
				var blade_mid = start+spread*t*t+U*(rise*t+sin(t*PI)*0.148-0.163*t*t)
				var wide = along*(0.019+0.019*sin(t*PI))*(1.0-t*t*t)
				var tint = c.lerp(d,t)
				var n = (U*t-spread*(1.0-t)*3.0).normalized()
				var idx = put(blade_mid-wide,tint,n,0.05)
				put(blade_mid+wide,tint.lightened(0.06),n,0.95)
				if step==length_steps:
					tri(last,last+1,idx)
				elif step>0:
					quad(last,last+1,idx+1,idx)
				last = idx
		var axis = (U+Vector3(0.27,0,0.14)+v*0.38).normalized()
		var tip = p+axis*0.29
		var grain = Color("d98737").lerp(Color("eed393"),j*0.065)
		var sun = Color("ffe5aa")
		if far:
			lathe(p,axis,[Vector2(0.013,0),Vector2(0.042,0.15),Vector2(0,0.37)],[grain,grain.lerp(sun,0.76),sun],3)
			for k in 6:
				var dir = rad(k*GOLDEN)
				var side = dir.cross(U)*0.034
				var root = p+axis*k*0.042
				tri(put(root-side,grain),put(root+side,grain),put(root+axis*0.127+dir*0.069,sun))
		else:
			stem(p,tip,0.006,grain,sun)
			for k in 35:
				var f = k/35.0
				var dir = rad(k*GOLDEN)
				var start = p.lerp(tip,f)
				var vec = dir*(0.055-0.038*f)+axis*(0.079+sin(k)*0.036)
				blade(start,vec,0.022-0.013*f,-0.011,grain.lerp(sun,f*0.64),sun,false)

func rainforest(kind):
	var deep=Color("125449")
	var lime=Color("9ecc58")
	var ivory=Color("fff9de")
	var amber=Color("ffb52d")
	var base=U*(1.9 if kind==9 else 0.)
	if kind==9:stem(-U*.25,base,.105,Color("503125"),deep)
	for i in (9 if far else 16):
		var d=rad(i*GOLDEN)
		var size=.39 if kind==7 else (1. if kind==8 else 1.62)
		var tip=d*(.56+.36*cos(i*3.))+U*(.34+.31*sin(i*4.))
		blade(base,tip*size,.118*size,.38*size,deep,lime.lerp(deep,.22+.22*cos(i)),not far)
	if kind!=7:return
	for i in 4:
		var d=rad(i*GOLDEN)
		var top=U*(.7-.084*i)+d*.16
		stem(Vector3.ZERO,top,.009,deep,lime)
		var n=(d-U*.74).normalized()
		lathe(top,n,[Vector2(.012,0),Vector2(.043,.064),Vector2(.067,.098),Vector2(.037,.09)],[lime,ivory,ivory,amber],12)
		for j in 5:
			var v=d.cross(U).rotated(n,j*TAU/5.)
			blade(top+n*.056,n*.067+v*.082,.038,.019,ivory,ivory)
		lathe(top,n,[Vector2(.02,.085),Vector2(.016,.14),Vector2(0,.15)],[amber,amber,ivory],8)
