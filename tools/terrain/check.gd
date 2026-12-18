extends RefCounted

func series(gen,points):
	var f=gen.new(74)
	var result=[]
	for p in points:result.append(f.height(p[0],p[1]))
	return result

func run(gen):
	var f=gen.new(74)
	var points=[]
	var plain=[]
	var a=f.owner(0,0)
	print("SCAN anchor ",a)
	for i in range(-60,61):
		var t=i*1000.
		var q=f.center(a,t)
		points.append([a.x+t*a.c-q*a.s,a.z+t*a.s+q*a.c])
	for x in [-1e9,-320000,-96000,-4096,0,4096,96000,320000,1e9]:
		for z in [-1e9,-96000,0,96000,1e9]:
			points.append([x,z])
			assert(absf(f.height(x-.001,z)-f.height(x+.001,z))<.15)
	for i in 1001:plain.append(f.height(-5000+i*10,230000))
	assert(plain.max()-plain.min()<4 and plain.max()>plain.min()+3)
	assert(absf(f.height(60887.2186815152,56046.5113099994)-694.915034)<.001)
	print("SCAN lowland 10km ",plain.min()," .. ",plain.max())
	var thread=Thread.new()
	thread.start(series.bind(gen,points.duplicate(true)))
	var ys=series(gen,points)
	for i in 300:f.owner(i,-i)
	for i in range(points.size()-1,-1,-1):
		assert(ys[i]==f.height(points[i][0],points[i][1]))
	assert(thread.wait_to_finish()==ys)
	print("SCAN reverse + parallel ",ys.size()," samples range ",ys.min()," .. ",ys.max())
	for raw_height in [10000.,30000.,60000.,1e9]:assert(f.compress(raw_height)<=15000)
	for key in [Vector2i(0,0),Vector2i(-30,34)]:
		a=f.owner(key.x,key.y)
		for q in [0.,3200.]:
			var x=a.x-(f.center(a,0)+q)*a.s
			var z=a.z+(f.center(a,0)+q)*a.c
			var r={}
			f.evaluate(x,z,r)
			print("SCAN probe ",x," ",z," ",r)
			if key.x==-30 and q==0:assert(r.height>14500 and r.height<15000)
	a=f.owner(0,0)
	var peak=[0]
	var pass_point=[90]
	var cliff=[0]
	for i in range(-400,401):
		var t=i*100.
		var q=f.center(a,t)
		var x=a.x+a.c*t-a.s*q
		var z=a.z+a.s*t+a.c*q
		var r={}
		f.evaluate(x,z,r)
		if r.height>peak[0]:peak=[r.height,x,z]
		if r.pass>.93:
			var worst=0.
			for k in range(-30,31):
				var u=k*20.
				var dy=f.height(x-a.s*(u+1),z+a.c*(u+1))-f.height(x-a.s*u,z+a.c*u)
				worst=maxf(worst,rad_to_deg(atan(absf(dy))))
			if worst<pass_point[0]:pass_point=[worst,x,z]
		for k in range(-22,9):
			var xx=x-k*100*a.s
			var zz=z+k*100*a.c
			var g=rad_to_deg(atan(absf(f.height(xx+1,zz)-f.height(xx,zz))))
			if g>cliff[0]:cliff=[g,xx,zz]
	assert(peak[0]>1500 and pass_point[0]<6 and cliff[0]>74)
	print("SCAN peak/pass/cliff ",peak," ",pass_point," ",cliff)

func geometry(gen,rings):
	var f=gen.new(74)
	var batch=preload("res://world/batch.gd")
	for center in [-96000,0,96000,999999984]:
		var a=batch.new(f,center,0).ground(24,80)
		var b=batch.new(f,center+48,0).ground(24,80)
		for j in 81:
			var k=j*81
			assert(a[Mesh.ARRAY_VERTEX][k+80].y==b[Mesh.ARRAY_VERTEX][k].y)
			assert(a[Mesh.ARRAY_NORMAL][k+80]==b[Mesh.ARRAY_NORMAL][k])
	var fine=rings.ring(f,60912,56064,0)
	for level in range(1,13):
		var coarse=rings.ring(f,60912,56064,level)
		for j in 41:
			var k=2*j
			for pair in [[k,20*81+20+j],[6480+k,60*81+20+j],[81*k,(20+j)*81+20],[81*k+80,(20+j)*81+60]]:
				assert(fine[Mesh.ARRAY_VERTEX][pair[0]]==coarse[Mesh.ARRAY_VERTEX][pair[1]])
				assert(fine[Mesh.ARRAY_NORMAL][pair[0]]==coarse[Mesh.ARRAY_NORMAL][pair[1]])
		fine=coarse
	print("SCAN 324 edge heights/normals and 1968 nested vertices matched")
	# Cross a negative grid boundary diagonally. The moving inner window
	# leaves an off-centre hole in the stationary coarse grid.
	var cx=-96000.
	var cz=-4096.
	var old=rings.ring(f,cx,cz,0)
	var before=old[Mesh.ARRAY_VERTEX].duplicate()
	var shift=Vector2i(-16,16)
	var moved=rings.ring(f,cx-9.6,cz+9.6,0,Vector2i.ZERO,old,shift)
	var fresh=rings.ring(f,cx-9.6,cz+9.6,0)
	assert(old[Mesh.ARRAY_VERTEX]==before)
	for k in 81*81:
		assert(absf(moved[Mesh.ARRAY_VERTEX][k].y-fresh[Mesh.ARRAY_VERTEX][k].y)<.001)
	var outer=rings.ring(f,cx,cz,1,shift/2)
	for i in 41:
		var k=28*81+12+i
		assert(absf(moved[Mesh.ARRAY_VERTEX][2*i].y-outer[Mesh.ARRAY_VERTEX][k].y)<.001)
		assert(moved[Mesh.ARRAY_NORMAL][2*i].is_equal_approx(outer[Mesh.ARRAY_NORMAL][k]))
	print("SCAN scrolled heights and shifted seam matched")
