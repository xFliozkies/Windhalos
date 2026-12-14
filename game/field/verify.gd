extends SceneTree
const Pack=preload("pack.gd")
var failures=0
func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _init():
	var b=Pack.new({})
	for i in 35:b.bag[i]=b.stack("stone",64)
	b.bag[35]=b.stack("reeds",62)
	check(b.add(b.stack("reeds",7))==5 and b.count("reeds")==64,"full pack 62 + 7 = 64 + 5 uncollected")
	check(not b.craft("binding") and b.count("reeds")==64,"full craft rollback 64 reeds")
	b.chest=Pack.slots(18)
	b.click(35,true)
	b.click(36)
	check(b.count("reeds")==32 and b.chest[0].n==32,"split 64 into 32 + 32")
	b.click(36,false,true)
	check(b.count("reeds")==64 and b.chest[0].is_empty(),"merge across cache 32 + 32")
	b.click(1,false,true)
	check(b.craft("binding") and b.count("binding")==1 and b.count("reeds")==62,"crafted after making space")
	b.bag[0]=b.stack("bucket",1,3)
	b.chest[3]=b.stack("bucket",1,2)
	b.click(0,true)
	b.click(39)
	check(b.bag[0].water==1 and b.chest[3].water==4,"vessel transfer 3 + 2 = 1 + 4")
	b.click(0)
	b.click(39,true)
	check(b.bag[0].water==1 and b.chest[3].water==4,"full vessel unchanged")
	b.bag[2]=b.stack("poppy",2)
	check(b.craft("coral dye") and b.count("water")==0 and b.count("poppy")==0,"spent 2 poppies and one water")
	check(not b.craft("coral dye") and b.count("coral dye")==1,"second craft cannot duplicate")
	var lib=preload("../catalog.gd").new()
	for i in 12:
		var m=lib.mesh("Stone",i)
		var solid=m.create_trimesh_shape()
		var faces=solid.get_faces()
		check(faces==m.get_faces(),"stone %d bounds %s  triangles %d identical"%[i,str(m.get_aabb()),faces.size()/3])
	var atlas=preload("../world/atlas.gd").new(74)
	var chunks={}
	var batch=preload("../world/batch.gd")
	for i in [-1,0,1]:
		var a=batch.new(atlas,48.*i,0.)
		atlas.populate(a,0,.45)
		chunks[i]=a.objects
	for i in [1,0,-1]:
		var a=batch.new(atlas,48.*i,0.)
		atlas.populate(a,0,1.12)
		var equal=true
		for k in chunks[i]:
			if k[0]!="Meadow" and chunks[i][k]!=a.objects.get(k):equal=false
		check(equal,"reverse generation High-density vs Low, cell %d interactive transforms"%i)
	quit(failures)
