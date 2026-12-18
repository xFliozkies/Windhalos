extends SceneTree
const Highlands=preload("res://world/highlands.gd")
# Use the same entry path as Continue. Never create a slot in player data.
func _initialize():
	var temp=OS.get_environment("WINDHALOS_TEST_HOME")
	if temp.is_empty() or OS.get_environment("XDG_DATA_HOME")!=temp or !OS.get_user_data_dir().begins_with(temp+"/") or !FileAccess.file_exists(temp.path_join(".windhalos-test")):
		quit(2)
		return
	var shots=load(OS.get_environment("WINDHALOS_LAB")+"/mountains.gd").SHOTS
	for row in shots:
		if row[0]==OS.get_environment("WINDHALOS_VIEW"):
			start.call_deferred(row)
			return
	printerr("Unknown mountain study. See ./dev help")
	quit(2)

func start(row):
	var slot="user://Living/valley-74.dat"
	DirAccess.make_dir_recursive_absolute("user://Living")
	var file=FileAccess.open(slot,FileAccess.WRITE)
	file.store_var({"version":2,"generator":Highlands.GENERATOR,
		"time":row[6],"location":[float(row[1]),float(row[2]),row[4],row[3]],
		"bells":[],"pins":[],"areas":["Sunlake Grove"]})
	file.close()
	var game=preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.enter(74)
	game.weather=0
	while game.ui.state=="loading":await process_frame
	assert(game.ui.state=="play" and game.world.field is Highlands)
	print("HIGHLANDS playing ",row[0]," ",game.mx()," ",game.mz())
