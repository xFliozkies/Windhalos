extends SceneTree

const TreeFall = preload("res://field/tree_fall.gd")
var catalog = preload("res://catalog.gd").new()
var pilot := CharacterBody3D.new()
var sky := {"wind":Vector2.ZERO,"quality":1}
var prefs := {"still":false}
var cues := []
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func play(sound, _volume, _pitch, _at):
	cues.append(sound)

func box(size: Vector3, center: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	body.collision_layer = layer
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	root.add_child(body)
	return body

func start(id := 0, size := 1., detail := 0) -> TreeFall:
	cues.clear()
	var fall := TreeFall.new()
	root.add_child(fall)
	fall.begin({"pilot":pilot,"sky":sky,"prefs":prefs,"music":self},
		catalog.mesh("Trees",id,detail),id,id*.7,size,null)
	return fall

func run():
	root.add_child(pilot)
	pilot.position = Vector3.LEFT*2.
	var ground := box(Vector3(100,.05,100),Vector3.DOWN*.025,2)
	await physics_frame
	for id in catalog.groups.Trees.size():
		for detail in 2:
			var f := start(id,1.,detail)
			f.advance(f.impact_at-.1)
			check(f.trunk.basis.y.x>0 and f.pieces.is_empty() and cues.front()=="creak" and not cues.has("thud"),"lean away %d/%d"%[id,detail])
			f.advance(.15)
			var expected := ["creak","thud"] if is_inf(f.brush_at) else ["creak","brush","thud"]
			check(f.shake(pilot.position).length()>0 and cues==expected,"impact %d/%d"%[id,detail])
			f.advance(.57)
			check(f.pieces.size()==5 and f.advance(.65) and cues==expected,"split once %d/%d"%[id,detail])
			f.free()
	var small := start(0,.7)
	var large := start(0,1.35)
	check(small.impact_at<large.impact_at,"heavier tree takes longer")
	small.free()
	large.free()
	var level := start()
	var flat := level.limit
	var interval := (level.impact_at-.7)/4.
	level.advance(.7+interval)
	var early := level.trunk.basis.y.angle_to(Vector3.UP)
	level.advance(interval)
	var middle := level.trunk.basis.y.angle_to(Vector3.UP)
	level.advance(interval)
	check(level.trunk.basis.y.angle_to(Vector3.UP)-middle>middle-early,"gravity accelerates the swing")
	level.advance(interval+.001)
	check(cues==["creak","brush","thud"],"branches brush the ground before the trunk hits")
	check(level.trunk.basis.y.normalized().y<.18,"trunk continues past first leaf contact")
	level.advance(.72)
	var ahead := true
	for piece in level.pieces:
		var center: Vector3 = piece.transform*piece.mesh.get_aabb().get_center()
		ahead = ahead and center.x>0. and center.y<.95
	check(ahead and level.pieces.size()==5,"logs stay low on the far side of the cut")
	level.advance(.48)
	var centers := PackedVector3Array()
	var settled := true
	for piece in level.pieces:
		var center: Vector3 = piece.transform*piece.mesh.get_aabb().get_center()
		settled = settled and center.x>0. and absf(piece.basis.y.normalized().y)<.01 and center.y<.45
		for other in centers: settled = settled and center.distance_to(other)>.38
		centers.append(center)
	check(settled,"five separate logs rest on the ground")
	level.free()
	var fast := start()
	var slow := start()
	for frame in 180: fast.advance(1./120.)
	for frame in 45: slow.advance(1./30.)
	check(fast.trunk.transform.is_equal_approx(slow.trunk.transform),"same swing at 30 and 120 Hz")
	fast.free()
	slow.free()
	sky.wind = Vector2(0,2)
	var windy := start()
	windy.advance(windy.impact_at)
	check(windy.trunk.basis.y.z>0 and windy.trunk.basis.y.x>windy.trunk.basis.y.z,"crosswind bends fall away from traveler")
	windy.free()
	sky.wind = Vector2.ZERO
	for slope in [.23,-.23]:
		ground.rotation.z = slope
		await physics_frame
		var hill := start()
		check((flat-hill.limit)*slope>0 and hill.contact.y*slope>0,"slope %.2f"%slope)
		var normal := ground.basis.y
		check(hill.resting_logs.all(func(pose):return absf(pose.basis.y.dot(normal))<.002),"logs align to slope %.2f"%slope)
		hill.free()
	ground.rotation.z = 0
	var wall := box(Vector3(.4,9,10),Vector3(3,4,0),1)
	await physics_frame
	var blocked := start()
	check(blocked.limit<flat and absf(blocked.contact.x-2.8)<.01,"solid prop stops rotation")
	blocked.advance(blocked.impact_at+1.2)
	check(blocked.pieces.all(func(piece):return (piece.transform*piece.mesh.get_aabb()).end.x<2.8),"wood stays on near side of wall")
	blocked.free()
	wall.free()
	prefs.still = true
	var still := start()
	still.advance(.05)
	check(still.trunk.basis.is_equal_approx(Basis.IDENTITY),"reduced motion skips recoil")
	still.advance(still.impact_at)
	var landed := still.trunk.basis
	still.advance(.15)
	check(still.shake(pilot.position)==Vector3.ZERO and landed.is_equal_approx(still.trunk.basis),"reduced motion skips shake and bounce")
	still.free()
	print("FELLING failures=",failures)
	quit(failures)
