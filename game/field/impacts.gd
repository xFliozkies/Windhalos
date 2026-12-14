extends SceneTree
# Advance a replica of the traveler's hull through isolated, rotated rocks.
# These are swept shape queries, independent of pilot steering and frame pacing.
const Solid=preload("../world/solid.gd")
var capsule=CharacterBody3D.new()
var fails=0
var cases=0
func _initialize():
	run.call_deferred()
func run():
	var lib=preload("../catalog.gd").new()
	var hull=CollisionShape3D.new()
	hull.shape=CapsuleShape3D.new()
	hull.shape.radius=.282
	hull.shape.height=1.74
	hull.position.y=.87
	capsule.add_child(hull)
	capsule.collision_mask=3
	root.add_child(capsule)
	var tests=[]
	for i in 12:
		for s in [.57,1.,3.45]:
			var t=Transform3D(Basis(Vector3.UP,.91*i+.3*s).scaled(Vector3.ONE*s),Vector3(i*26.,0,23.*tests.size()))
			Solid.attach(root,lib.mesh("Stone",i),t)
			tests.append([i,s,t.origin])
	await physics_frame
	await physics_frame
	for trial in tests:
		var before=fails
		var center=trial[2]
		var scale_factor=trial[1]
		for j in 8:
			var forward=Vector3.FORWARD.rotated(Vector3.UP,j*PI/4.)
			var goal=center+forward.cross(Vector3.UP)*.14*scale_factor
			for hz in [30,60,120]:
				for velocity in [Vector3(2.6,0,0),Vector3(6.8,0,0),Vector3(6.8,4,0),Vector3(21,-7,0),Vector3(25,0,0)]:
					var path=(forward*velocity.x+Vector3.UP*velocity.y)
					var dt=path/hz
					var start=goal-path*(3.*scale_factor/velocity.x)
					expect_blocked(start,dt,ceili(3.*scale_factor/velocity.x*hz)+1)
		expect_blocked(center+Vector3.UP*16.,Vector3.DOWN*.6,28)
		print("stone ",trial[0]," scale ",scale_factor," 121 sweeps, misses ",fails-before)
	print("TOTAL ",cases," misses ",fails)
	quit(fails)
func expect_blocked(start:Vector3,step:Vector3,n:int):
	cases+=1
	var t=Transform3D(Basis.IDENTITY,start)
	for frame in n:
		if capsule.test_move(t,step,null,.004):return
		t.origin+=step
	fails+=1
