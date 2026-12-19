extends SceneTree
var g
func _initialize():
	if OS.get_cmdline_user_args().is_empty() or OS.get_cmdline_user_args()[0] not in ["cross","flightpass","still"]:
		push_error("Missing replay argument")
		quit(2)
		return
	run.call_deferred()
func wait(n):
	for i in n:await process_frame
func shot(label):
	await RenderingServer.frame_post_draw
	print(label," ",g.area," ",g.mx()," ",g.mz()," ",g.pilot.position.y," landed ",g.pilot.grounded)
	preload("res://output.gd").png(root, label+".png")
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	while g.ui.state=="loading":await process_frame
	g.ui.hide()
	g.weather=0
	g.climate.clock.set_time(.49*24.)
	var mode=OS.get_cmdline_user_args()[0]
	if mode=="cross":
		g.pose(104,-21,-.09,-PI/2)
		await wait(90)
		await shot("Fringe")
		g.automate(KEY_W,true)
		for i in 355:
			if i%48==0:await shot("Trail"+str(i))
			if g.mx()>137:
				g.cam.rotation.y=lerp_angle(g.cam.rotation.y,-.98,.11)
				g.cam.rotation.x=lerpf(g.cam.rotation.x,-.32,.09)
			if g.mx()>140.4:break
			await process_frame
		g.automate(KEY_W,false)
		await wait(48)
		await shot("Orchid")
	elif mode=="flightpass":
		g.pose(78,-21,-.53,-1.57)
		g.pilot.position.y=47.
		g.pilot.airborne=2.
		g.glide=true
		await wait(10)
		g.automate(KEY_W,true)
		await wait(20)
		await shot("Sky")
		await wait(4)
		g.automate(KEY_W,false)
		g.automate(KEY_F,true)
		await wait(1)
		g.automate(KEY_F,false)
		await wait(212)
		await shot("Landing")
	else:
		for v in [["Jade",148,112,1.7],["Interior",125,-17,-2.34],["Stream",138,-21,-1.05],["Falls",133,-37,3.],["Gap",137,-18,1.9]]:
			g.pose(v[1],v[2],-.19,v[3])
			await wait(90)
			g.climate.clock.set_time(.49*24.)
			await shot(v[0])
			g.cam.rotation.x=1.06
			await wait(5)
			await shot(v[0]+"Up")
	print("TOUR COMPLETE ", mode)
	g.shutdown()
