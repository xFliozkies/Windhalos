extends RefCounted
const Solid=preload("solid.gd")
const Villages=preload("villages.gd")
var resources={}
var hidden_ids={}
var channels=[]
var banks=[]
var original={}
var footprints=[]
var roles={}
var blades={}
var boundary=Vector3(0,0,4)
var field
var objects={}
var rings=[]
var cx:float
var cz:float
func _init(f,x=0.,z=0.):
	field=f
	cx=x
	cz=z
func place(group:String,id:int,x:float,z:float,s:float,angle:float,lod:int,y:float=INF,role="",sz:float=1.):
	if y==INF:y=field.height(x,z)
	var key=[group,id,lod]
	if group=="Meadow" or (group in ["Trees","Wildflowers"] and lod==0):
		key.append(Vector2i(floori((x-cx+24.)/16.),floori((z-cz+24.)/16.)))
	var t=Transform3D(Basis(Vector3.UP,angle).scaled_local(Vector3(s,s,s*sz)),Vector3(x-cx,y,z-cz))
	if group=="Stone" and s>.34 or group=="Trees" or group=="Relics" or group=="Villages":
		var r=s*(1.64 if group=="Trees" and id in [14,15] else (.63 if group=="Trees" else (.46 if group=="Relics" else 1.)))
		if group=="Relics" and id==0:
			for side in [-1.,1.]:footprints.append([t*Vector3(4.15*side,0,0),1.38*s,1.38*s,angle])
		else:
			var extent=Vector2.ONE*r
			if group=="Stone":extent=Vector2([.98,1.22,1.31,1.1,1.,1.15,1.3,1.12,1.3,1.36,1.3,1.35][id],[.74,1.15,1.22,.82,.76,1.03,1.24,.93,1.24,1.43,1.28,1.14][id])*s
			elif group=="Villages":extent=Vector2(Villages.FOOTPRINTS[id].x*s,Villages.FOOTPRINTS[id].y*s*sz)
			footprints.append([t.origin,extent.x,extent.y,angle])
	if role!="":roles[t.origin]=role
	if not objects.has(key):objects[key]=[]
	objects[key].append(t)
	if (group=="Relics" or group=="Villages") and id==0:rings.append(t.origin)
func clear_of(p,extra,skip_self=false):
	boundary=Vector3(0,0,4)
	for f in footprints:
		if skip_self and p==f[0]:continue
		if absf(p.x-f[0].x)>f[1]+extra+1. or absf(p.z-f[0].z)>f[2]+extra+1.:continue
		var d=(p-f[0]).rotated(Vector3.UP,-f[3])
		var rx=f[1]+extra
		var rz=f[2]+extra
		var u=d.x/rx
		var w=d.z/rz
		var span=sqrt(u*u+w*w)
		if span<1.:return false
		if extra<.2:
			var dist=(span-1.)*minf(rx,rz)
			if dist<boundary.z:
				var normal=Vector3(u/rx,0,w/rz).normalized().rotated(Vector3.UP,f[3])
				boundary=Vector3(normal.x,normal.z,dist)
	return true
func add_models(root,lib,near=true,changes={},pins=[],elapsed=0.):
	# Keep the original candidate at every LOD. Mutations affect visibility and collision together.
	hidden_ids.clear()

	for key in objects:
		var transforms=objects[key]
		var category=key[0]
		var id=key[1]
		var cover=key[0]=="Meadow"
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=cover or category=="Trees"
		mm.mesh=lib.mesh(key[0],key[1],key[2])
		mm.instance_count=transforms.size()
		var far_mesh
		if category in ["Trees","Wildflowers"] and key[2]==0:
			far_mesh=MultiMesh.new()
			far_mesh.transform_format=MultiMesh.TRANSFORM_3D
			far_mesh.use_custom_data=mm.use_custom_data
			far_mesh.mesh=lib.mesh(category,id,1)
			far_mesh.instance_count=transforms.size()
		if cover:
			mm.buffer=blades[key]
			for pin in pins:
				if absf(pin[0]-cx)>25 or absf(pin[1]-cz)>25:continue
				for j in transforms.size():
					var root_pos=transforms[j].origin
					if absf(cx+root_pos.x-pin[0])+absf(cz+root_pos.z-pin[1])<.68:
						mm.set_instance_transform(j,Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),root_pos))
		for j in (0 if cover else transforms.size()):
			var t=transforms[j]
			var p=t.origin
			var s=t.basis.x.length()
			var x=cx+p.x
			var z=cz+p.z
			var identity="%d:%d:%s:%d:%d:%d"%[cx,cz,category,original.get(p,id),roundi(p.x*1000),roundi(p.z*1000)]
			var solid=category in ["Relics","Trees"] or category=="Villages" and id not in [14,15] or category=="Stone" and s>.34
			var kind=roles.get(p,"")
			if category=="Stone" and kind=="":kind="boulder" if solid else ("flint" if id%2 else "pebble")
			if category=="Trees":kind="tree"
			if category=="Wildflowers" and id<8:kind=["daisy","poppy","lupine","fern","mushroom","myrtle","reeds","mistbell orchid"][id]
			if category=="Forage":kind=["branch","flint","pebble"][id]
			var hidden=changes.get(identity,0.)>elapsed
			if not solid and category!="Villages":
				for pin in pins:
					if absf(x-pin[0])+absf(z-pin[1])<.66:hidden=true
			if hidden:hidden_ids[identity]=true
			var collider
			if near and solid and not hidden:
				collider=Solid.attach(root,lib.mesh(category,id,1 if category=="Trees" else 0),t,identity)
			if near and kind!="" and kind!="cliff" and not cover and (category!="Stone" or s>.083):
				resources[identity]={"key":identity,"kind":kind,"variant":id,"t":t,"mm":mm,"index":j,"body":collider,"root":root,"size":s}
				if far_mesh:resources[identity].far_mesh=far_mesh
			var shown=Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),p) if hidden else t
			mm.set_instance_transform(j,shown)
			if category=="Villages" and id==8 and not hidden:
				var light=OmniLight3D.new()
				light.position=t*Vector3(0,3.04,.78)
				light.light_color=Color("ffb660")
				light.omni_range=8.
				light.light_energy=0.
				light.distance_fade_enabled=true
				light.distance_fade_begin=82.
				light.distance_fade_length=24.
				light.add_to_group("village_lanterns")
				root.add_child(light)
			if far_mesh:far_mesh.set_instance_transform(j,shown)
			if category=="Trees":
				var d=s*1.48
				var gx=(field.height(x+d,z)-field.height(x-d,z))/(2.*d)
				var gz=(field.height(x,z+d)-field.height(x,z-d))/(2.*d)
				mm.set_instance_custom_data(j,Color(gx,gz,1))
				if far_mesh:far_mesh.set_instance_custom_data(j,Color(gx,gz,1))
		var mi=MultiMeshInstance3D.new()
		mi.multimesh=mm
		if cover:mi.visibility_range_end=57.
		if far_mesh:
			# Both representations share transforms and root fitting. Collision stays independent.
			var switch_distance=48. if category=="Trees" else 34.
			mi.visibility_range_end=switch_distance
			var distant=MultiMeshInstance3D.new()
			distant.multimesh=far_mesh
			distant.visibility_range_begin=switch_distance
			if category=="Wildflowers":distant.cast_shadow=0
			root.add_child(distant)
		if cover or key[2]>1 or (key[0]=="Wildflowers" and key[2]):mi.cast_shadow=0
		root.add_child(mi)
static func ground_color(f,x:float,z:float,y:float)->Color:
	var tint=Color(f.path(x,z),f.hue(x,z),f.emerald(x,z,y) if f.has_method("emerald") else 0.)
	if f.has_method("pasture"):
		var crop=f.pasture(x,z,y,tint.g)
		tint.g=crop.x
		tint.a=crop.y
	return tint

func ground(half:float,n:int,skirt=false):
	var pos=PackedVector3Array()
	var norms=PackedVector3Array()
	var colors=PackedColorArray()
	var inds=PackedInt32Array()
	for j in range(-1 if skirt else 0,n+(2 if skirt else 1)):
		for i in range(-1 if skirt else 0,n+(2 if skirt else 1)):
			var x=cx-half+clampi(i,0,n)*2.*half/n
			var z=cz-half+clampi(j,0,n)*2.*half/n
			var edge=i<0 or j<0 or i>n or j>n
			pos.append(Vector3(x-cx,field.height(x,z)-(maxf(.4,half*3./n) if edge else 0.),z-cz))
			norms.append(field.slope(x,z) if i<=0 or j<=0 or i>=n or j>=n else Vector3.UP)
			colors.append(ground_color(field,x,z,pos[-1].y))
			if i>(-1 if skirt else 0) and j>(-1 if skirt else 0):
				var k=pos.size()-1
				var w=n+(3 if skirt else 1)
				inds.append_array(PackedInt32Array([k-w-1,k-w,k-1,k-1,k-w,k]))
	var stride=n+(3 if skirt else 1)
	var pad=1 if skirt else 0
	for j in range(1,n):
		for i in range(1,n):
			var k=(j+pad)*stride+i+pad
			norms[k]=Vector3(pos[k-1].y-pos[k+1].y,half*4./n,pos[k-stride].y-pos[k+stride].y).normalized()
	if field.has_method("pasture"):
		for k in colors.size():
			if colors[k].a < 1.0 and norms[k].y < field.MIN_WHEAT_UP:
				colors[k].g=field.hue(cx+pos[k].x,cz+pos[k].z)
				colors[k].a=1.0
	var arr=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=pos
	arr[Mesh.ARRAY_NORMAL]=norms
	arr[Mesh.ARRAY_COLOR]=colors
	arr[Mesh.ARRAY_INDEX]=inds
	return arr
func add_ground(root,arr,mat,walk=false):
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	m.surface_set_material(0,mat)
	var mi=MeshInstance3D.new()
	mi.mesh=m
	root.add_child(mi)
	if walk:Solid.attach(root,m,Transform3D.IDENTITY,"ground",2)
func trees_clear():
	for key in objects.keys():
		if key[0]!="Trees":continue
		var clear=[]
		for t in objects[key]:
			if clear_of(t.origin,.47*t.basis.x.length(),true):clear.append(t)
		if clear.is_empty():objects.erase(key)
		else:objects[key]=clear
func trim():
	for key in objects.keys():
		if key[0] not in ["Meadow","Wildflowers","Forage","Stone"]:continue
		var out=[]
		var buffer=PackedFloat32Array()
		var allowance=.12 if key[0]=="Meadow" else .21
		for t in objects[key]:
			if (key[0]=="Meadow" or key[0]=="Wildflowers" and key[1]!=7) and in_channel(t.origin):continue
			if (key[0]=="Stone" and t.basis.x.length()>.34) or clear_of(t.origin,allowance):
				out.append(t)
				if key[0]=="Meadow":
					var b=t.basis
					var p=t.origin
					buffer.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,field.hue(p.x+cx,p.z+cz),boundary.x,boundary.y,boundary.z]))
		if not buffer.is_empty():blades[key]=buffer
		if out.is_empty():objects.erase(key)
		else:objects[key]=out

func in_channel(p):
	for v in banks:
		if absf(v.x-p.x)<.94 and absf(v.z-p.z)<.94:return true
	return false
