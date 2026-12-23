extends SceneTree
# Exercise real title and Living paths exclusively in a disposable profile.
const SLOT="user://Living/valley-74.dat"
const Highlands=preload("res://world/highlands.gd")
const Settlements=preload("res://world/settlements.gd")
var game

func _initialize():
	var temp=OS.get_environment("WINDHALOS_TEST_HOME")
	if temp.is_empty() or OS.get_environment("XDG_DATA_HOME")!=temp or !OS.get_user_data_dir().begins_with(temp+"/") or !FileAccess.file_exists(temp.path_join(".windhalos-test")):
		quit(2)
		return
	run.call_deferred()

func settle():
	while game.ui.state=="loading":await process_frame
	for i in 10:await process_frame

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	assert(game.ui.state=="title" and !game.has_save())
	game.ui.activate()
	await settle()
	assert(game.world.field is Highlands and game.pilot.first)
	assert(game.world.field.height(88.,-329.)==game.world.field.grove.height(88.,-329.))
	assert(game.cam.far==95000 and game.world.horizon.get_child_count()==8)
	print("PASS new slot and grove")
	game.save()
	var r=FileAccess.open(SLOT,FileAccess.READ).get_var()
	assert(r.generator==Settlements.ID)
	for row in [["cone",905618.,-1012880.,-1.78,114.],["shelf",60887.,56047.,-1.57,695.]]:
		r.location=[row[1],row[2],.10,row[3]]
		r.time=.63
		r.erase("altitude")
		FileAccess.open(SLOT,FileAccess.WRITE).store_var(r)
		game.enter(74)
		game.weather=0
		await settle()
		assert(game.world.field is Highlands and absf(game.pilot.position.y-row[4])<6.)
		assert(absf(game.mx()-row[1])<.2 and absf(game.mz()-row[2])<.2)
		assert(game.world.active[game.world.anchor].lod==0)
		if DisplayServer.get_name()!="headless":
			game.ui.hide()
			for i in 24:await RenderingServer.frame_post_draw
			preload("res://output.gd").png(root,row[0]+".png")
			game.ui.show()
		print("PASS ",row[0]," ",game.pilot.position.y)
	# Above the old absolute ceiling the pilot must still be able to climb.
	game.glide=true
	game.pilot.airborne=2.
	game.pilot.position.y+=12.
	game.automate(KEY_E,true)
	var h=game.pilot.position.y
	for i in 18:await physics_frame
	game.automate(KEY_E,false)
	assert(game.pilot.position.y>h)
	game.save()
	var saved=FileAccess.open(SLOT,FileAccess.READ).get_var()
	assert(saved.generator==Settlements.ID and saved.flying)
	game.enter(74)
	await settle()
	assert(game.glide and game.world.field is Highlands)
	print("PASS highland flight and reload")
	print("HIGHLANDS complete")
	game.shutdown()
