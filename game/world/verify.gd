extends SceneTree
const Atlas=preload("atlas.gd")
const Batch=preload("batch.gd")
const PROFILES=["Windgrass Plains","Amber Savanna","Redglass Desert","Moonbloom Reach"]
var failures=0
func check(ok,label):
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _init():
	var geology=preload("geology.gd").new(74)
	var geology_batch=Batch.new(geology,1024.,1024.)
	var geology_mesh=geology_batch.ground(24.,5,true,-32.)
	var geology_vertices:PackedVector3Array=geology_mesh[Mesh.ARRAY_VERTEX]
	check(geology_vertices[1].y<=-32. and absf(geology_vertices[9].y-geology.height(1000.,1000.))<.001,
		"geology skirts reach below the distant mesh without lowering the ground")
	var mountains=preload("highlands.gd").new(74)
	var original=Atlas.new(74)
	for p in [[0.,9.],[88.,-329.],[138.,-21.],[768.,0.]]:
		check(mountains.height(p[0],p[1])==original.height(p[0],p[1]),"grove retained %s"%[p])
	for r in [768.,1200.,1800.,6000.]:
		check(absf(mountains.height(r-.001,0)-mountains.height(r+.001,0))<.1,"grove blend %d"%r)
	check(absf(mountains.height(-2841754.,3318367.)-14839.85)<.1,"seeded massif")
	var foot=Batch.new(mountains,905616.,-1012896.)
	var repeat=Batch.new(preload("highlands.gd").new(74),foot.cx,foot.cz)
	mountains.populate(foot,0,.45)
	repeat.field.populate(repeat,0,1.12)
	for key in foot.objects:
		if key[0]!="Meadow":check(foot.objects[key]==repeat.objects[key],"quality-independent %s"%[key])
	var a=Atlas.new(74)
	var b=Atlas.new(74,0)
	var c=Atlas.new(142)
	var samples=[]
	var deltas=0
	for i in range(512):
		var x=i*11345.1-1293.234
		var z=i*i*7.-27773
		var v=a.height(x,z)
		samples.append(v)
		if absf(v-c.height(x,z))>.01:deltas+=1
	var match_count=0
	for i in range(511,-1,-1):
		if b.height(i*11345.1-1293.234,i*i*7.-27773)==samples[i]:match_count+=1
	check(match_count==512,"64-bit positions in reverse order (%d)"%match_count)
	check(deltas>490,"distinct seeds differ in %d / 512 elevations"%deltas)
	for x in [0.,48.,4096.,-4096.,93849600000.]:
		var error=0.
		for j in 291:
			var z=-57.+j*.29
			error=maxf(error,absf(a.height(x+.001,z)-a.height(x-.001,z)))
		check(error<.11,"continuity x=%s (max span %.6f m over 2 mm)"%[x,error])
	for k in [0,1,2]:
		var x=Batch.new(a,48.,96.)
		var y=Batch.new(b,48.,96.)
		a.populate(x,k,1.)
		b.populate(y,k,1.)
		check(x.objects==y.objects and x.footprints==y.footprints,"same arrangements LOD %d"%k)
	var aligned=Batch.new(a)
	var plain=Batch.new(b)
	aligned.ground(24.,80,true)
	a.populate(aligned,0,.45)
	b.populate(plain,0,.45)
	check(aligned.objects==plain.objects and aligned.objects.keys().any(func(k):return k[0]=="Wildflowers"),"slope fitting preserves grass and wildflower placements")
	var fitted=0
	var covered=0
	for key in aligned.blades:
		var data=aligned.blades[key]
		if data.size()!=aligned.objects[key].size()*20:
			check(false,"meadow transform, mask and clearance stride")
			break
		for idx in range(0,data.size(),20):
			if absf(data[idx+1])+absf(data[idx+9])>.001:fitted+=1
			if data[idx+12]>0. and data[idx+12]<.99:covered+=1
	check(fitted>0 and covered>0,"meadow follows slopes and softens at paths")
	var left=Batch.new(a,-48.,96.).ground(24.,80,true)
	var right=Batch.new(a,0.,96.).ground(24.,80,true)
	var seam=true
	for j in 83:
		if left[0][j*83+81].y!=right[0][j*83+1].y or left[1][j*83+81]!=right[1][j*83+1]:seam=false
	check(seam,"matching 83 shared edge heights and normals")
	for seed_id in [74,142,614]:
		var field=Atlas.new(seed_id)
		var found={}
		for z in range(-2400,2401,80):
			for x in range(-2400,2401,80):
				var name=field.region(x,z)
				if name in PROFILES:found[name]=found.get(name,0)+1
		check(found.size()==PROFILES.size(),"four terrain profiles for seed %d (%s)"%[seed_id,found])
	var profile_seam=true
	var active_edge=false
	for x in [-4080.,-936.,936.,4080.]:
		for z in [-1008.,0.,1008.]:
			# Generate coarse east first, then compare each coincident vertex on the fine west edge.
			var east=Batch.new(b,x+24.,z).ground(24.,8,true)
			var west=Batch.new(a,x-24.,z).ground(24.,16,true)
			for j in 9:
				var e=(j+1)*11+1
				var w=(2*j+1)*19+17
				var coverage:float=east[Mesh.ARRAY_COLOR][e].a
				active_edge=active_edge or (coverage>0. and east[Mesh.ARRAY_TEX_UV2][e]!=Vector2.ZERO)
				if coverage!=west[Mesh.ARRAY_COLOR][w].a or east[Mesh.ARRAY_TEX_UV2][e]!=west[Mesh.ARRAY_TEX_UV2][w]:
					profile_seam=false
	check(profile_seam and active_edge,"matching terrain profile data on shared edges across LODs")
	var terrain=Batch.new(a).ground(2400.,120)
	var protected={}
	for i in terrain[Mesh.ARRAY_VERTEX].size():
		var p:Vector3=terrain[Mesh.ARRAY_VERTEX][i]
		var color:Color=terrain[Mesh.ARRAY_COLOR][i]
		var kind=""
		if p.x*p.x+p.z*p.z<=650.*650.:kind="spawn"
		elif p.y>=25.:kind="mountain"
		elif p.y<=.65:kind="water"
		elif color.b>=.4:kind="emerald"
		if kind!="":protected[kind]=protected.get(kind,true) and color.a==0.
	for kind in ["spawn","emerald","mountain","water"]:
		check(protected.get(kind,false),"no profile material over protected %s ground"%kind)
	var fresh=Atlas.new(74,1)
	check_landforms(a,fresh)
	check_lowland_edges(fresh)
	check_lowland_sites(a,fresh)
	check_lowland_plants(a,fresh)
	var bed=[]
	bed.resize(Mesh.ARRAY_MAX)
	bed[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(0,-1,0),Vector3(2,1,0),Vector3(0,1,2),Vector3(2,1,2),Vector3(2,-2,2)])
	bed[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,2,1,3,2,3,4])
	var water=Batch.new(a).water_surface(bed)
	check(water==PackedVector3Array([Vector3(0,0,1),Vector3.ZERO,Vector3(1,0,0)]),"water clips mixed banks and skips dry ground and skirts")
	quit(failures)

func check_landforms(legacy,fresh):
	var changed={}
	var kept={}
	var boundaries=true
	for z in range(-2400,2401,36):
		for x in range(-2400,2401,36):
			var y:float=legacy.height(x,z)
			var next:float=fresh.height(x,z)
			boundaries=boundaries and (y<=.65)==(next<=.65) and (y>=25.)==(next>=25.)
			var name:String=legacy.region(x,z)
			if name in PROFILES and absf(next-y)>.1:changed[name]=changed.get(name,0)+1
			var kind=""
			if x*x+z*z<=650*650:kind="spawn"
			elif y<=.65:kind="water"
			elif y>=25.:kind="highlands"
			elif legacy.emerald(x,z,y)>=.4:kind="emerald"
			if kind!="":kept[kind]=kept.get(kind,true) and next==y
	for name in PROFILES:
		check(changed.get(name,0)>30,"generation 1 relief in %s"%name)
	for kind in ["spawn","water","highlands","emerald"]:
		check(kept.get(kind,false),"generation 1 preserves %s heights"%kind)
	check(boundaries,"generation 1 preserves shore and highland boundaries")

func check_lowland_edges(fresh):
	var span=0.
	for x in [-4096.,48.,4096.,93849600000.]:
		for i in 96:
			var z=-2400.+i*.61
			span=maxf(span,absf(fresh.height(x-.001,z)-fresh.height(x+.001,z)))
	check(span<.11,"generation 1 continuous across chunk and noise tile edges")
	var east=Batch.new(fresh,504.,-2352.).ground(24.,8,true)
	var west=Batch.new(fresh,456.,-2352.).ground(24.,16,true)
	var same=true
	for j in 9:
		var e=(j+1)*11+1
		var w=(2*j+1)*19+17
		same=same and east[Mesh.ARRAY_VERTEX][e].y==west[Mesh.ARRAY_VERTEX][w].y
		for channel in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV2]:
			same=same and east[channel][e]==west[channel][w]
	check(same,"generation 1 shares height, normals and profile data across LOD edges")

func check_lowland_sites(legacy,fresh):
	var old=Batch.new(legacy,528.,-2160.)
	var new=Batch.new(fresh,528.,-2160.)
	legacy.populate(old,3,1.)
	fresh.populate(new,3,1.)
	check(not old.rings.is_empty() and old.objects==new.objects and old.footprints==new.footprints,
		"generation 1 keeps relic transforms and footprints")
	var channel:Array=legacy.spring(144.,-24.)
	check(not channel.is_empty() and fresh.spring(144.,-24.)==channel,
		"generation 1 keeps the Emerald source and downhill channel")

func plants(batch,group:String,id_min:int,id_max:int)->Array:
	var result=[]
	for key in batch.objects:
		if key[0]==group and key[1]>=id_min and key[1]<=id_max:result.append_array(batch.objects[key])
	return result

func check_lowland_plants(legacy,fresh):
	var cells=[Vector2(624,-2352),Vector2(1440,-2400),Vector2(-1488,-2400),Vector2(480,-2352)]
	var reverse=Atlas.new(74,1)
	var mids=[]
	for i in range(cells.size()-1,-1,-1):
		var p:Vector2=cells[i]
		var mid=Batch.new(reverse,p.x,p.y)
		reverse.populate(mid,1,1.)
		mids.push_front(mid)
	var accents=[]
	for i in cells.size():
		var p:Vector2=cells[i]
		var old=Batch.new(legacy,p.x,p.y)
		var near=Batch.new(fresh,p.x,p.y)
		legacy.populate(old,0,.45)
		fresh.populate(near,0,.45)
		var grown=plants(near,"Wildflowers",10+i,10+i)
		var distant=plants(mids[i],"Wildflowers",10+i,10+i)
		check(not grown.is_empty() and grown.size()==distant.size() and grown.all(func(t):return t in distant),
			"%s harvestable plants match across LOD, density and order"%Atlas.PROFILE_NAMES[i])
		check(plants(old,"Wildflowers",10,13).is_empty(),"legacy %s has no new plant IDs"%Atlas.PROFILE_NAMES[i])
		accents.append(grown.size())
		if i==0:continue
		check(plants(near,"Trees",0,16).size()<plants(old,"Trees",0,16).size(),
			"fewer trees in %s"%Atlas.PROFILE_NAMES[i])
		check(plants(near,"Meadow",0,4).size()<plants(old,"Meadow",0,4).size(),
			"less meadow in %s"%Atlas.PROFILE_NAMES[i])
		check(plants(near,"Wildflowers",0,2).size()<plants(old,"Wildflowers",0,2).size(),
			"fewer common blooms in %s"%Atlas.PROFILE_NAMES[i])
	check(accents[3]>0 and accents[3]<mini(accents[1],accents[2]),"desert accents are sparser than plains and savanna")
