extends SceneTree
const Atlas=preload("atlas.gd")
const Batch=preload("batch.gd")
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
	quit(failures)
