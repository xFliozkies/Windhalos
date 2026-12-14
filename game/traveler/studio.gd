extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://gallery.gd").new()
	g.lib=load("res://catalog.gd").new()
	root.add_child(g)
	g.model.hide()
	g.panel.hide()
	g.capturing=true
	var a=load("res://traveler/sola.gd").new()
	g.add_child(a)
	for v in [["face",0,1.61,.48],["front",0,.916,2.84],["profile",1.57,.91,2.84],["angle",.66,.91,2.84],["back",PI,.91,2.84],["hand",-.83,.73,.47],["shade",.39,.91,2.84],["rim",2.65,.91,2.84],["wings",3.36,1.,7.3],["flare",.5,1.,6.6]]:
		g.light_angle=2.85 if v[0]=="shade" else -.65
		g.yaw=v[1]
		g.distance=v[3]
		g.focus=Vector3(0,v[2],0)
		if v[0]=="hand":g.focus.x=-.29
		g.pitch=0 if v[0]=="face" else -.095
		a.spread=float(v[3]>5)
		a.animate(0.,0.)
		for i in 12:await RenderingServer.frame_post_draw
		preload("../output.gd").png(root, "studio/"+v[0]+".png")
	if "movie" in OS.get_cmdline_user_args():
		g.light_angle=-.63
		g.focus=Vector3.UP*.935
		g.pitch=-.07
		for i in 420:
			g.yaw=TAU*minf(1.,i/175.)+.4
			g.distance=3.09+4.14*smoothstep(241.,289.,i)
			a.spread=smoothstep(257.,319.,i)*(1.-smoothstep(349.,418.,i))
			a.brace=.5-.5*cos(TAU*clampf((i-186.)/66.,0,1))
			a.animate(1./30.,1.55 if i<170 else 0.)
			await RenderingServer.frame_post_draw
	quit()
