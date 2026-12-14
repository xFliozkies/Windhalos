extends SceneTree
var failed=0
func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failed+=1
func generate(coords,density):
	var result={}
	var field=load("res://world/atlas.gd").new(74)
	for v in coords:
		var batch=load("res://world/batch.gd").new(field,v.x,v.y)
		field.populate(batch,0,density)
		var fixed={}
		for key in batch.objects:
			if key[0]!="Meadow":fixed[key]=batch.objects[key]
		result[v]=[fixed,batch.channels]
	return result
func _initialize():
	var pack=load("res://field/pack.gd").new({})
	for j in 36:pack.bag[j]=pack.stack("stone",64)
	check(pack.add(pack.stack("mistbell orchid cutting"))==1 and pack.count("stone")==2304,"full inventory retains contents and rejects cutting")
	var cells=[Vector2(96,0),Vector2(144,0),Vector2(144,-48),Vector2(96,-48)]
	var expected=generate(cells,.83)
	cells.reverse()
	for density in [.45,.62,.83,1.,1.12]:
		check(generate(cells,density)==expected,"same transforms and channels at density "+str(density))
	var seen={}
	var seams=0
	for cell in expected:
		for line in expected[cell][1]:
			check(not seen.has(line[0]),"unique source "+str(line[0]))
			seen[line[0]]=1
			var down=true
			for i in range(1,line.size()):
				if line[i].y>=line[i-1].y:down=false
				if roundi(line[i].z/48.)!=roundi(line[i-1].z/48.):seams+=1
			check(down and line[-1].y<0,"downhill into lake")
	check(seams>0,"channel crosses chunk seam")
	quit(failed)
