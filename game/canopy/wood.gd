extends RefCounted
# Catalog order. Bark, heartwood, foliage, trunk girth, seedling height, stem sweep.
const traits=[
	["703d30","edab64","ff6229",1.14,.81,.13],
	["a55332","ffbd79","ff9829",.84,.93,-.04],
	["5e3032","da8462","e63943",.96,.76,-.16],
	["90512e","ffc471","ffc942",.98,.71,.08],
	["554336","dca562","369661",1.,.97,.05],
	["80523b","e9be78","91cb47",1.1,.85,.14],
	["973e29","ec9b53","387e55",.68,1.06,.02],
	["654138","e7b167","579048",.76,.93,-.15],
	["473a3c","d5ae84","61a299",.51,1.15,0.],
	["e5daca","f5ce8d","a6cf51",.45,1.0,.09],
	["c6c9ba","e1af70","d5cb46",.38,.89,.1],
	["504333","d59d54","7fb758",1.02,.72,-.13],
	["665139","ebbe74","95c96d",.88,.89,.16],
	["66504b","b58a67","897267",.66,.77,-.14],
	["714134","dd8961","55ae61",1.23,.88,.06],
	["685144","eaa672","85c94d",1.32,1.08,-.05],
	["664232","dc9d56","247c56",.91,.83,.09]
]
static var cache={}
var st=SurfaceTool.new()
var id:int
var bark:Color
var wood:Color
var foliage:Color
var girth:float
const U=Vector3.UP

func make(kind:String,tree:int,trunk:Mesh=null)->Mesh:
	var key=Vector3i(tree,["sapling","stump","log"].find(kind),trunk.get_meta("cut_rim").size() if trunk else 0)
	if cache.has(key):return cache[key]
	id=tree
	var row=traits[id]
	bark=Color(row[0])
	wood=Color(row[1])
	foliage=Color(row[2])
	girth=row[3]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind=="sapling":seedling(row[4],row[5])
	else:section(trunk)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.91
	st.set_material(mat)
	st.generate_normals()
	st.index()
	cache[key]=st.commit()
	return cache[key]

func tri(a,b,c,color):
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func radial(angle):
	return Vector3(cos(angle),0,sin(angle))

func branch(a,b,r,s,color):
	var axis=(b-a).normalized()
	var side=axis.cross(Vector3.FORWARD if absf(axis.z)<.9 else U).normalized()
	var prev=side
	for i in range(1,8):
		var d=side.rotated(axis,i*TAU/7)
		var tint=color.darkened(.11*(i%3))
		tri(a+prev*r,b+prev*s,b+d*s,tint)
		tri(a+prev*r,b+d*s,a+d*r,tint)
		prev=d

func leaf(a,b,width,color):
	var mid=a.lerp(b,.52)
	var ridge=mid+U*width*.44
	var side=(b-a).cross(U).normalized()*width
	for s in [-1,1]:
		var tip=mid+side*s
		var tint=color.lightened(.16 if s>0 else 0.)
		tri(a,tip,ridge,tint)
		tri(ridge,tip,b,tint)

func seedling(height,sweep):
	var pine=id in [6,7,8]
	var willow=id in [11,12]
	var forks=2 if id in [10,15] else 1
	var base=U*height*(.32 if id==15 else .1)
	branch(-U*.036,base,.032,.025,bark)
	for f in forks:
		var peak=U*height*(1.-.21*f)+Vector3.RIGHT*(sweep-f*.35)
		var bend=base.lerp(peak,.53)-Vector3.RIGHT*sweep*.68
		branch(base,bend,.024,.016,bark)
		branch(bend,peak,.016,.003,bark)
		var count=([22,15,30][id-6] if pine else 6+id%4)
		for j in count:
			var t=.17+.81*j/count
			var p=base.lerp(bend,t*2) if t<.5 else bend.lerp(peak,2*t-1)
			var d=radial(j*2.4+id+f)
			var length=(.31 if willow else .21)*(1.25-t*.77)
			var q=p+d*length+U*(.08 if not pine else -.06)
			branch(p,q,.011,.004,bark)
			if id==13:
				branch(q,q+U*.08-d*.04,.005,.001,bark.lightened(.3))
				continue
			var tint=foliage.lightened(.29*t)
			if willow:
				for i in (5 if id==12 else 3):
					var start=q-U*.061*i
					branch(start,start-U*.063,.004,.002,bark)
					leaf(start,start+d.rotated(U,1.1*(1-2*(i%2)))*.07-U*.16,.025,tint)
			elif pine:
				for i in 5:
					var a=p.lerp(q,i*.19)
					leaf(a,a+d.rotated(U,.75*(1-2*(i%2)))*(.16-.06*t)+U*.05,.046,tint)
			else:
				var lobes=5 if id<6 or id==15 else 3
				for i in lobes:
					var angle=(i-(lobes-1)*.5)*.62
					var span=.21 if id==14 else (.11 if id in [9,10] else .15)
					leaf(q,q+d.rotated(U,angle)*span+U*(.066+.05*cos(angle)),span*(.53 if id==14 else .29),tint)

func section(trunk:Mesh):
	var stump=trunk!=null
	var rim=trunk.get_meta("cut_rim") if stump else PackedVector3Array()
	var foot=trunk.get_meta("foot_rim") if stump else PackedVector3Array()
	var r=trunk.get_meta("cut_radius") if stump else .113+.046*girth
	var h=rim[0].y if stump else .71+.033*(id%5)
	var count=rim.size() if stump else 18+2*(id%4)
	var phase=id*.73
	if not stump:
		for j in count:
			var angle=TAU*j/count
			var radius=r*(1.+.055*sin(angle*(5+id%5)+phase))
			foot.append(radial(angle)*radius)
			rim.append(foot[j]+U*h)
	for j in count:
		var a=TAU*j/count
		var next_index=(j+1)%count
		var base=U*.085 if stump else Vector3.ZERO
		var p=foot[j]-base
		var q=foot[next_index]-base
		var top=rim[j]
		var end=rim[next_index]
		var radial_a=top-U*h
		var radial_b=end-U*h
		var u=radial_a.normalized()
		var v=radial_b.normalized()
		var c=bark.lightened(.13*sin(a*7+phase)+.05)
		tri(p,top,end,c)
		tri(p,end,q,c.darkened(.13))
		# Bark fissures and horizontal birch markings.
		var mid=p.lerp(top,.22+.44*absf(sin(j*4.+id)))
		var across=(end-top)*.53
		if id in [9,10]:
			tri(mid+u*.004,mid+across*1.6+u*.004,mid+U*.028+u*.004,Color("493e39"))
		else:
			tri(mid+u*.006,mid+across*.69+u*.006,top+u*.006,c.darkened(.38))
		for side in ([1] if stump else [1,-1]):
			var center=U*h if side==1 else Vector3.ZERO
			var last=center
			var next=center
			var rings=4+id%4
			for k in range(1,rings+1):
				var l=center+radial_a*.88*k/rings
				var m=center+radial_b*.88*k/rings
				var grain=wood.darkened(.15 if k%2 else 0.)
				tri(last,l,m,grain)
				if k>1:tri(last,m,next,grain)
				last=l
				next=m
			tri(last,top if side==1 else p,end if side==1 else q,bark)
			tri(last,end if side==1 else q,next,bark)
		# Split lines radiate across the cut, with deeper weathering on snags.
		if j%(6+id%6)==0:
			var lift=U*(h+.001)
			var depth=.28 if id==13 else .52+.18*sin(j+phase)
			tri(lift+radial_a*.9,lift+radial_a*depth,lift+radial_a*.9+across*.32,bark.darkened(.25))
		if id in [11,12,14,16] and sin(a*3+phase)>.12:
			var moss=Color("789a41") if id<14 else Color("41955b")
			var low=p.lerp(top,.61+.18*sin(a*6))
			tri(top+u*.003,low+u*.003,end+v*.003,moss)
	if stump:
		var roots=4+id%5
		for j in roots:
			var d=radial(phase+j*TAU/roots)
			branch(d*r*.66+U*h*.73,d*r*(1.58+.23*sin(j+phase))-U*.045,minf(r*.31,h*.51),r*.089,bark)
	else:
		for j in 1+id%3:
			var d=radial(.42+fmod(phase+j*2.4,2.25))
			var p=U*h*(.26+j*.22)
			var tip=p+d*r*1.31+U*.075
			branch(p+d*r*.73,tip,.046,.02,bark)
			branch(tip,tip+d*.006,.02,.001,wood)
