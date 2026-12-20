extends SceneTree
# Exercise real title and Living paths exclusively in a disposable profile.
const SLOT="user://Living/valley-74.dat"
const Geology=preload("res://world/geology.gd")
const Highlands=preload("res://world/highlands.gd")
var game

class TestJourney extends "res://main.gd":
	func capture_play_mouse():
		return false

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
	game=TestJourney.new()
	game.name="Windhalos"
	root.add_child(game)
	await settle()
	if game.ui.state=="identity":
		game.ui.identity_name.text="Rowan"
		game.ui.identity_tag.text="AB1234"
		game.ui.confirm_identity()
	assert(game.ui.state=="title" and !game.has_save())
	game.ui.activate()
	await settle()
	assert(game.world.field is Geology and game.pilot.first)
	assert(game.world.field.height(20.,-32.)==game.world.field.grove.height(20.,-32.))
	assert(game.cam.far==1500 and game.world.horizon.get_child_count()==1)
	assert(is_equal_approx(game.sky.env.fog_depth_end,1500.))
	game.ui.page("settings")
	game.ui.index=game.ui.rows.find("Render distance")
	game.ui.activate()
	game.ui.activate()
	game.ui.index=game.ui.rows.find("Sunlight strength")
	game.ui.activate(-1)
	assert(game.cam.far==1700 and game.sky.env.fog_depth_end==1700)
	assert(is_equal_approx(game.sky.sunlight,.95))
	var prefs=game.lan.Worlds.read("user://Living/options.dat").prefs
	assert(prefs.view_distance==1700 and prefs.sunlight==95)
	game.ui.page("play")
	print("PASS new slot, grove and display settings")
	game.save()
	var r=FileAccess.open(SLOT,FileAccess.READ).get_var()
	assert(r.generator==Geology.GEOLOGY_ID)
	# Reload a legacy Highlands record for the existing location fixtures.
	r.generator=Highlands.GENERATOR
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
		var meadow=game.catalog.sources.Stone.meadow
		assert(meadow.get_shader_parameter("origin_offset")==game.world.mat.get_shader_parameter("world_offset"))
		assert(meadow.get_shader_parameter("meadow_map")==game.world.mat.get_shader_parameter("meadow_map"))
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
	assert(saved.generator==Highlands.GENERATOR and saved.flying)
	game.enter(74)
	await settle()
	assert(game.glide and game.world.field is Highlands)
	print("PASS highland flight and reload")
	print("HIGHLANDS complete")
	game.shutdown()
