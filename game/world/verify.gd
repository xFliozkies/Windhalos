extends SceneTree
const Atlas=preload("atlas.gd")
const Batch=preload("batch.gd")
const PROFILES=["Windgrass Plains","Amber Savanna","Redglass Desert","Moonbloom Reach"]
var failures=0
func check(ok,label):
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _init():
	var a=Atlas.new(74)
	var b=Atlas.new(74)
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
	quit(failures)
