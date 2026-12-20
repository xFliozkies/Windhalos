extends SceneTree
const Atlas=preload("atlas.gd")
const Batch=preload("batch.gd")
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
	var bed=[]
	bed.resize(Mesh.ARRAY_MAX)
	bed[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(0,-1,0),Vector3(2,1,0),Vector3(0,1,2),Vector3(2,1,2),Vector3(2,-2,2)])
	bed[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,2,1,3,2,3,4])
	var water=Batch.new(a).water_surface(bed)
	check(water==PackedVector3Array([Vector3(0,0,1),Vector3.ZERO,Vector3(1,0,0)]),"water clips mixed banks and skips dry ground and skirts")
	quit(failures)
