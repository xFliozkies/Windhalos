extends SceneTree
# Start aloft west of Emerald. Let pilot.flight and normal physics finish the landing.
func _initialize():
	if not "landing" in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.ui.state == "loading":
		await process_frame
	# Let streaming attach the collision cell at the flight start before counting flight frames.
	var start = Vector2(78, -21)
	game.pose(start.x, start.y, -0.39, -1.57)
	var start_cell = Vector2i((start / 48.0).round())
	while not game.world.active.has(start_cell) or game.world.active[start_cell].lod != 0:
		await process_frame
	game.pose(start.x, start.y, -0.39, -1.57)
	game.pilot.position.y = 47.0
	game.pilot.airborne = 2.0
	game.glide = true
	game.automate(KEY_F5, true)
	await process_frame
	game.automate(KEY_F5, false)
	for i in 39:
		await process_frame
	var flying = game.glide and not game.pilot.first and game.pilot.model.spread > 0.9
	game.automate(KEY_F, true)
	await process_frame
	game.automate(KEY_F, false)
	for i in 360:
		if game.pilot.grounded and not game.glide:
			break
		await process_frame
	if flying and game.pilot.grounded and not game.glide and not game.pilot.water and game.mx() > 110:
		print("PASS landing ", game.pilot.position)
		print("LANDING COMPLETE")
	else:
		push_error("Failed third-person flight or landing")
	game.shutdown()
