extends RefCounted
## Ring-foundry kit. All profile pairs are [height,radius] in metres.
const SAND = Color("ebd6ac")
const CREAM = Color("fff4ce")
const SHADE = Color("cdb994")
const JADE = Color("167875")
const DARK = Color("3c3440")
const BRONZE = Color("93532a")
const OLD = Color("c27831")
const SUN = Color("ffb62e")
const LIGHT = Color("ffdf78")
const FIRE = Color("ffe189")
const U = Vector3.UP
const Z = Vector3.BACK
const X = Vector3.RIGHT
const ALLOY = preload("res://shrines/relic.gdshader")
const SILK = preload("res://shrines/sail.gdshader")
var verts:PackedVector3Array
var norms:PackedVector3Array
var cols:PackedColorArray
var tex:PackedVector2Array
var indices:PackedInt32Array
var near:bool

func _flush(model:ArrayMesh,shader:Shader):
	if indices.is_empty(): return
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=verts
	a[Mesh.ARRAY_NORMAL]=norms
	a[Mesh.ARRAY_COLOR]=cols
	a[Mesh.ARRAY_TEX_UV]=tex
	a[Mesh.ARRAY_INDEX]=indices
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var mat=ShaderMaterial.new()
	mat.shader=shader
	model.surface_set_material(model.get_surface_count()-1,mat)
	verts.clear()
	norms.clear()
	cols.clear()
	tex.clear()
	indices.clear()

func _vertex(v:Vector3, n:Vector3, c:Color, uv:Vector2):
	verts.append(v)
	norms.append(n)
	cols.append(c)
	tex.append(uv)

func _tri(a:Vector3,b:Vector3,c:Vector3,tint:Color,look:Vector3,m:=0.0,g:=0.0):
	var n=(b-a).cross(c-a).normalized()
	var flip=n.dot(look)>0
	if not flip: n=-n
	var i=verts.size()
	var dye=tint.srgb_to_linear()
	for v in [a,b,c]: _vertex(v,n,dye,Vector2(m,g))
	if flip: indices.append_array([i,i+2,i+1])
	else: indices.append_array([i,i+1,i+2])

func _poly(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,look:Vector3,m:=0.0,g:=0.0):
	var n=(b-a).cross(c-a).normalized()
	var flip=n.dot(look)>0
	if not flip: n=-n
	var i=verts.size()
	var dye=tint.srgb_to_linear()
	for v in [a,b,c,d]: _vertex(v,n,dye,Vector2(m,g))
	if flip: indices.append_array([i,i+2,i+1,i+2,i,i+3])
	else: indices.append_array([i,i+1,i+2,i+2,i+3,i])

# Closed stepped lathes, either upright, fluted or a vertical wheel
func _cast(o:Vector3,p:Array,c:Color,n:=8,m:=0.,g:=0.,rim:=false,flute:=0.):
	var axis=Z if rim else U
	var rs:Array[Vector3]=[]
	var facets= n<=12 or flute>0.
	var paint=c.srgb_to_linear()
	var mg=Vector2(m,g)
	for i in n+1:
		var a=TAU*(i+.5)/n
		rs.append((X*sin(a)+(-U if rim else Z)*cos(a))*(1.+flute*(i%2)))
	for j in range(0,p.size()-2,2):
		var h:float=p[j]
		var r:float=p[j+1]
		var dy:float=p[j+2]-h
		var dr:float=p[j+3]-r
		var end=verts.size()
		for i in n+1:
			var v=rs[i]
			var a=o+axis*h+v*r
			var b=o+axis*(h+dy)+v*(r+dr)
			if facets:
				if i==n: break
				var w=rs[i+1]
				var e=o+axis*h+w*r
				var f=o+axis*(h+dy)+w*(r+dr)
				var face=(v+w)*.5*dy-axis*dr
				_poly(a,b,f,e,c,face,m,g)
			else:
				var normal=(v*dy-axis*dr).normalized()
				_vertex(a,normal,paint,mg)
				_vertex(b,normal,paint,mg)
				if i:
					indices.append_array([end,end+1,end+3,end+3,end+2,end])
					end+=2

func _band(o:Vector3,bottom:float,top:float,r:float,c:Color,m:=0.,n:=8,g:=0.):
	var e=minf(minf((top-bottom)*.22,r*.11),.065)
	_cast(o,[bottom,.001,bottom,r-e,bottom+e,r,top-e,r,top,r-e,top,.001],c,n,m,g)

func _lozenge(o:Vector3,u:Vector3,x:Vector3,c:Color,m:=.6,g:=0.,height:=.085):
	var z=x.cross(u).normalized()
	var v=[u,x,-u,-x,u]
	for i in 4:
		_tri(o+v[i],o+z*height,o+v[i+1],c,z,m,g)
		_tri(o+v[i],o-z*height,o+v[i+1],c,-z,m,g)

# A mortised diamond, with shared edges across the rim, enamel and central stone.
func _inlay(o:Vector3,u:Vector3,x:Vector3,h:float,c:Color,d:Color,e:Color,m:=.47):
	var z=x.cross(u).normalized()
	var v=[u,x,-u,-x,u]
	for i in 4:
		var a=v[i]
		var b=v[i+1]
		var lip=o+z*h*.37
		var mid=o+z*h*.46
		_poly(o+a-z*h*.58,lip+a*.88,lip+b*.88,o+b-z*h*.58,c,z,m)
		_poly(lip+a*.88,mid+a*.71,mid+b*.71,lip+b*.88,c,z,m)
		_poly(mid+a*.71,mid+a*.39,mid+b*.39,mid+b*.71,d,z,.19)
		_tri(mid+a*.39,o+z*h,mid+b*.39,e,z,m,.06)

func _cord(a:Vector3,b:Vector3,r:float,c:Color):
	var d=(b-a).normalized()
	var v=Vector3.FORWARD if absf(d.z)<.99 else U
	var side=d.cross(v).normalized()*r
	var out=d.cross(side)
	for i in 4:
		var e=[side,out,-side,-out,side]
		_poly(a+e[i],a+e[i+1],b+e[i+1],b+e[i],c,e[i]+e[i+1],.46)

func _arc(o:Vector3,r:float,t:float,w:float,c:Color,m:=.58,g:=0.,res:=96):
	var b=minf(w,t)*.37
	_cast(o,[-w,r-t+b, -w,r+t-b, -w+b,r+t, w-b,r+t, w,r+t-b, w,r-t+b, w-b,r-t, -w+b,r-t,-w,r-t+b],c,res if near else 36,m,g,true)

func _halo(o:Vector3):
	_arc(o,3.42,.19,.19,BRONZE)
	_arc(o,3.42,.118,.244,SUN)
	_arc(o,3.12,.055,.08,LIGHT,.5,.19)
	_arc(o,2.93,.037,.05,OLD)
	if near: _arc(o,3.68,.027,.03,LIGHT,.48)
	for i in 32:
		var a=TAU*i/32.
		var u=U*cos(a)+X*sin(a)
		var x=X*cos(a)-U*sin(a)
		if i%2==0:
			_lozenge(o+u*3.32,u*.44,x*.23,OLD,.54,0.,.33)
			for side in [-1.,1.]:
				_lozenge(o+u*3.32+Z*side*.244,u*.27,x*.109,LIGHT,.48,.16,.128)
			if absf(u.x)<.88:
				var l=1.31 if i%8==0 else .62
				if i%4==2: l=.43
				_lozenge(o+u*(3.52+l*.49),u*(l*.64),x*.16,SUN,.56,.10,.128)
				if near:
					_lozenge(o+u*(3.53+l*.49)+Z*.077,u*(l*.34),x*.061,FIRE,.21,.33,.098)
		else:
			_lozenge(o+u*3.21,u*.31,x*.118,SUN,.53,.12)
		if near:
			for side in [-1.,1.]:
				_lozenge(o+u*3.42+Z*side*.245,u*.06,x*.11,CREAM,.45,.24,.033)

func _bell(o:Vector3):
	var n=48 if near else 20
	# Wooden crown, incised sound bow, deep open resonator and bright striker
	_cast(o,[-1.16,1.27,-.96,1.21,-.69,1.012,-.40,.896,.25,.75,.62,.675,.87,.59,1.08,.36,1.12,.22],BRONZE,n,.6,0.,false,.05)
	_cast(o,[1.07,.04,.71,.453,-.69,.831,-1.18,1.177,-1.18,1.28],DARK,n,.35)
	_cast(o,[-1.21,1.18,-1.21,1.355,-1.16,1.395,-1.,1.33,-.93,1.267],SUN,n,.64)
	_cast(o,[-.9,1.275,-.69,1.105],JADE,n,.26)
	_cast(o,[-.69,1.113,-.62,1.083],SUN,n,.59)
	_band(o,.41,.56,.786,OLD,.58,n)
	_band(o,.64,.72,.737,SUN,.6,n)
	_band(o,.9,1.07,.56,OLD,.53,12)
	_band(o,1.04,1.20,.395,SUN,.58)
	_band(o,1.16,1.56,.164,BRONZE,.44)
	_arc(o+U*1.78,.341,.087,.095,SUN,.57,0.,28)
	_band(o,2.04,3.15,.071,OLD,.56)
	_band(o,2.61,2.78,.21,LIGHT,.61,8)
	_band(o,-1.83,.74,.089,BRONZE,.56)
	_lozenge(o-U*1.68,U*.385,X*.25,FIRE,.22,2.,.25)
	for i in (16 if near else 8):
		var a=TAU*i/(16 if near else 8)
		var x=X*cos(a)-Z*sin(a)
		var z=Z*cos(a)+X*sin(a)
		_inlay(o+z*.876-U*.195,(U-z*.244)*.38,x*.143,.157,SUN,JADE,LIGHT)
		if near:
			_lozenge(o+z*1.184-U*.79,(U-z*.72)*.07,x*.129,LIGHT,.53,.09,.044)

func _spire(o:Vector3,sgn:float):
	_cast(o,[-1.35,1.28,.33,1.28,.52,1.135,.56,1.135,.67,.983,2.16,.92,2.42,.79],SHADE)
	_band(o,.49,.62,1.183,BRONZE,.42)
	_band(o,.62,.686,1.12,OLD,.56)
	_band(o,1.89,2.07,.996,DARK,.28)
	_band(o,2.09,2.31,1.,OLD,.52)
	_cast(o,[2.21,.886,2.54,.84,6.71,.638,6.8,.747,7.24,.747,7.46,.65,10.49,.506,10.58,.47],SAND)
	_band(o,6.54,6.82,.794,OLD,.54)
	_band(o,7.1,7.34,.834,JADE,.27)
	_band(o,7.26,7.44,.85,SUN,.54)
	_band(o,8.1,8.87,.69,BRONZE,.54)
	_band(o,8.17,8.29,.746,SUN,.6)
	_band(o,8.69,8.81,.746,SUN,.6)
	_band(o,9.99,10.2,.648,OLD,.54)
	_band(o,10.2,10.37,.754,DARK,.33)
	_band(o,10.37,10.56,.819,SUN,.52)
	_cast(o,[10.51,.745,10.77,.64,11.14,.503,11.98,.33,12.88,.11],CREAM)
	_band(o,11.08,11.25,.585,BRONZE,.5)
	_cast(o,[11.88,.391,12.03,.404,13.87,.005],SUN,8,.61)
	for i in 8:
		var a=TAU*i/8
		var z=X*sin(a)+Z*cos(a)
		var x=X*cos(a)-Z*sin(a)
		var t=U-z*.045
		_inlay(o+U*4.44+z*.684,t*2.03,x*.27,.096,BRONZE,JADE,LIGHT)
		if near:
			_lozenge(o+U*1.275+z*.895,t*.5,x*.235,CREAM,.08)
			_inlay(o+U*8.48+z*.642,U*.416,x*.26,.17,SUN,BRONZE,FIRE)
			_lozenge(o+U*10.76+z*.606,(U-z*.28)*.63,x*.149,OLD)
			_lozenge(o+U*11.845+z*.395,U*.49,x*.13,SUN)
			_cord(o+U*2.27+z*.823+x*.296,o+U*6.6+z*.576+x*.211,.039,OLD)
	# A bronze yard, cast brackets and pair of lantern finials.
	var pole=o+U*10.26
	_cord(pole,pole+X*sgn*2.4,.099,BRONZE)
	_cord(pole-U*1.21,pole+X*sgn*1.73-Z*.076,.073,OLD)
	_lozenge(pole+X*sgn*2.31,U*.146,X*.35,SUN)
	_lozenge(pole+X*sgn*2.23-U*.29,U*.355,X*.148,FIRE,.34,.32,.14)
	_cord(o+U*7.77+Z*1.215,o+U*7.77-Z*1.215,.094,BRONZE)
	for side in [-1.,1.]:
		var hook=o+U*7.77+Z*side*1.215
		_cord(hook-X*.394,hook+X*.394,.071,OLD)
		for k in [-1.,1.]:
			_lozenge(hook+X*.409*k,U*.089,X*.104,SUN,.59,.0,.088)
	if near:
		var p=pole+X*sgn*2.19
		for i in 10:
			var q=float(i+1)/10.
			var v=pole+X*sgn*(2.19-.9*q)-U*(.42*sin(q*PI)+.31*q)-Z*.05*q
			_cord(p,v,.024,SUN)
			if i%3==0: _lozenge(v-U*.133,U*.202,X*.061,LIGHT,.43)
			p=v

func _ribbon(o:Vector3,h:float,w:float,phase:float,weight:float):
	var nx=8 if near else 4
	var ny=32 if near else 12
	var idx=verts.size()
	for j in ny+1:
		var y=float(j)/ny
		for i in nx+1:
			var x=float(i)/nx
			var sag=h*y-.112*h*pow(y,6.)*(1.-abs(x-.5)*2.)
			_vertex(o+X*w*(x-.5)-U*sag+Z*.057*sin(x*11.)*smoothstep(0.,.15,y),Z,Color(phase,weight,.0),Vector2(x,y))
			if i*j:
				var k=idx+j*(nx+1)+i
				var t=k-nx-1
				indices.append_array([k,t-1,t,k,k-1,t-1])

func _votive():
	var o=Vector3.ZERO
	_cast(o,[-.5,.42,.13,.42,.19,.346,.39,.307,.46,.229,1.1,.164,1.24,.294],SAND)
	_band(o,.23,.305,.364,OLD,.51)
	_band(o,.38,.466,.31,BRONZE,.48)
	_band(o,1.123,1.229,.262,JADE,.26)
	_band(o,1.209,1.284,.36,SUN,.64)
	_band(o,1.284,1.332,.285,DARK,.35)
	for i in 8:
		var a=TAU*i/8
		var z=Z*cos(a)+X*sin(a)
		var x=X*cos(a)-Z*sin(a)
		_inlay(o+U*.796+z*.181,(U-z*.092)*.311,x*.07,.04,JADE,BRONZE,SUN)
	var center=U*1.67
	_arc(center,.384,.038,.069,OLD,.58,0.,40)
	_arc(center,.313,.012,.018,LIGHT,.52,.29,40)
	_cast(center,[-.237,.003,-.075,.132,.103,.117,.181,.072],FIRE,12,.08,.86)
	_cast(center,[.081,.001,.081,.197,.139,.182,.197,.092,.244,.065,.383,.048],BRONZE,8,.44)
	_band(center,.07,.104,.205,SUN,.62)
	_band(center,-.156,-.094,.151,OLD,.6)
	if near:
		for i in 8:
			var a=TAU*(i+.5)/8.
			var z=Z*cos(a)+X*sin(a)
			_cord(center+z*.155+U*.084,center+z*.147-U*.126,.011,BRONZE)
	for i in 8:
		var a=TAU*i/8.
		_lozenge(center+(U*cos(a)+X*sin(a))*.409,(U*cos(a)+X*sin(a))*.109,(X*cos(a)-U*sin(a))*.036,LIGHT,.53,.33,.064)

# Shattered octagonal masonry, chipped evenly around a sloping fracture.
func _fracture():
	var foot:Array[Vector3]=[]
	var neck:Array[Vector3]=[]
	var lip:Array[Vector3]=[]
	var cuts=[.04,.19,.03,.02,-.33,-.19,-.17,-.30,.023,-.12,.12,-.08,-.18,.12,.26,.09,-.13,.02,-.04,.12,.14,-.1,.19,-.19]
	var n=3 if near else 1
	for k in 8:
		var a=TAU*(k+.5)/8.
		var d=X*sin(a)+Z*cos(a)
		var e=X*sin(a+PI/4.)+Z*cos(a+PI/4.)
		for j in n:
			var r=d.lerp(e,float(j)/n)
			var v=cuts[(k*n+j)*3/n]
			var h=3.813+r.x*.44+r.z*.14+v
			foot.append(r*.663+U*3.08)
			neck.append(r*(.663-(h-3.2)*.052)+U*maxf(h-.096,3.09))
			lip.append(r*(.51+v*.15)+U*maxf(h,3.12))
	for k in foot.size():
		var i=(k+1)%foot.size()
		var d=foot[k]-U*3.08
		_tri(foot[k],neck[k],neck[i],SHADE,d)
		_tri(foot[k],neck[i],foot[i],SHADE,d)
		_tri(neck[k],lip[k],lip[i],SAND,d+U)
		_tri(neck[k],lip[i],neck[i],SHADE,d+U)
		_tri(lip[k],lip[i],U*3.69,SHADE,U)

func _ruin():
	var o=Vector3.ZERO
	_cast(o,[-1.24,1.086,.25,1.086,.36,.996,.46,.99,.5,.879,1.64,.76,1.72,.667,1.85,.667,2.02,.73,3.08,.663],SHADE)
	_fracture()
	_band(o,.406,.51,.999,DARK,.31)
	_band(o,.525,.582,.929,OLD,.5)
	_band(o,1.572,1.713,.803,BRONZE,.45)
	_band(o,1.79,1.916,.785,JADE,.22)
	_band(o,1.92,2.013,.836,OLD,.52)
	for i in 8:
		var a=TAU*i/8
		var z=Z*cos(a)+X*sin(a)
		var x=X*cos(a)-Z*sin(a)
		_inlay(o+U*1.068+z*.753,(U-z*.096)*.426,x*.265,.153,SAND,BRONZE,JADE,.15)
		_inlay(o+U*2.55+z*.643,(U-z*.055)*.624,x*.18,.098,CREAM,DARK,SUN,.14)

func make(variant_id:int,lod:int)->Mesh:
	var model=ArrayMesh.new()
	near=lod==0
	if variant_id==1:
		_votive()
	elif variant_id==2:
		_ruin()
	else:
		for s in [-1.,1.]:
			_spire(X*s*4.15,s)
		_halo(U*8.48)
		_bell(U*8.48)
	_flush(model,ALLOY)
	if variant_id==0:
		for s in [-1.,1.]:
			_ribbon(X*s*5.69+U*10.26+Z*.077,7.26,.838,s*.16+.5,.92 if s>0. else .24)
			_ribbon(X*s*4.15+U*7.76+Z*1.215,4.21,.613,.42+s*.21,.68)
			_ribbon(X*s*4.15+U*7.76-Z*1.215,4.56,.666,.59+s*.21,.57)
	_flush(model,SILK)
	return model
