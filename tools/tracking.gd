extends SceneTree
# External study camera. The 'soar' replay still controls the regular player and view.
var game
var lens=Camera3D.new()
func _initialize():
	if "soar" not in OS.get_cmdline_user_args():
		push_error("Missing replay argument")
		quit(2)
		return
	begin.call_deferred()
func begin():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.add_child(lens)
	lens.current=true
	lens.fov=58.
	process_frame.connect(track)
func track():
	var p=game.pilot
	var offset=Vector3(-4.71,2.74,-1.29)
	if p.position.z< -29.:
		offset=p.model.basis.x*5.25+Vector3.UP*1.59-p.model.basis.z*1.52
	lens.position=p.position+offset
	lens.look_at(p.position+Vector3.UP)
