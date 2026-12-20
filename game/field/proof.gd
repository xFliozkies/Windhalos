extends RefCounted
var g
var w
var b
var p
var failures=0
var away=false
var shore=Vector3.ZERO
func check(label,ok):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run(game,which):
	g=game
	away="alt" in g.args
	while g.ui.state=="loading":await g.get_tree().process_frame
	await delay(10)
	w=g.work
	p=g.pilot
	b=w.pack
	print("BEGIN ",Engine.get_process_frames())
	if which=="soar":await soar()
	if which=="outing":await outing()
	if which=="orchid":await orchid()
	if which=="profile":await profile()
	if which=="proof":await durable()
	if which=="rocks":await rocks()
	if which=="journey":await journey()
	if which=="safety":await safety()
	print("END ",Engine.get_process_frames()," failures=",failures)
	g.shutdown()
func delay(n):
	for j in n:await g.get_tree().process_frame
func press(key):
	g.automate(key,true)
	await delay(1)
	g.automate(key,false)
func mouse_button(button):
	var pos=g.get_viewport().get_visible_rect().size*.5
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=button
		ev.pressed=down
		ev.position=pos
		ev.global_position=pos
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		if down:await delay(1)
func mouse_motion(delta):
	var pos=g.get_viewport().get_visible_rect().size*.5
	var ev=InputEventMouseMotion.new()
	ev.position=pos
	ev.global_position=pos
	ev.relative=delta
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func soar():
	await press(KEY_F5) # Keep the wing demonstration in third person.
	g.ui.show_hud=false
	var tracking
	if "side" in g.args:
		tracking=Camera3D.new()
		g.add_child(tracking)
		tracking.fov=58
		tracking.current=true
	g.cam.rotation.x=-.19
	g.weather=0
	for i in 535:
		if i==21:g.automate(KEY_W,true)
		if i==69:g.automate(KEY_SHIFT,true)
		if i==101:g.automate(KEY_F,true)
		if i==102:g.automate(KEY_F,false)
		if i==124:g.automate(KEY_SHIFT,false)
		if i==128:g.automate(KEY_E,true)
		if i==165:g.automate(KEY_E,false)
		if i==273 or i==296 or i==326:g.automate(KEY_F,true)
		if i==274 or i==297 or i==327:g.automate(KEY_F,false)
		if i==484:g.automate(KEY_W,false)
		if i==496 or i==528:g.automate(KEY_F5,true)
		if i==497 or i==529:g.automate(KEY_F5,false)
		g.cam.rotation.y=.77*smoothstep(54.,125.,i)-2.02*smoothstep(162.,267.,i)-1.92*smoothstep(275.,379.,i)
		g.cam.rotation.x=-.21-.19*smoothstep(62.,88.,i)+.21*smoothstep(113.,146.,i)-.15*smoothstep(160.,244.,i)
		if "side" in g.args:
			var signum=1.
			tracking.position=p.position+p.model.basis.x*5.25*signum+Vector3.UP*1.59-p.model.basis.z*1.52
			tracking.look_at(p.position+Vector3.UP)
		if i%15==0:print(i," pos ",p.position," floor ",p.grounded," flight ",g.glide," landing ",p.landing," swim ",p.water," wing ",p.model.spread)
		await delay(1)
func find_item(id):
	if id=="bucket":
		for i in b.bag.size():
			if b.bag[i].get("water",0)>=2:return i
	for i in b.bag.size():
		if b.bag[i].get("id")==id:return i
	return -1
func select(id):
	var i=find_item(id)
	if i<0:
		check("missing "+id,false)
		return
	if i>8:
		b.click(i)
		b.click(8)
		i=8
	w.select(i)
func harvest(kind,n=1):
	var remaining=n
	w.gather_near()
	var possible=w.objects.values().filter(func(o):return o.kind==kind)
	possible.sort_custom(func(a,c):return a.v.distance_to(p.position)<c.v.distance_to(p.position))
	if away and kind!="drop":
		possible=[]
		for tile in g.world.active.values():
			for o in tile.resources.values():
				if o.kind==kind and not g.record.changes.has(o.key):
					o.v=tile.node.position+o.t.origin
					if Vector2(o.v.x,o.v.z).length()>110.:possible.append(o)
		possible.sort_custom(func(a,c):return a.v.distance_to(p.position)<c.v.distance_to(p.position))
	for o in possible:
		if not is_instance_valid(o.root if not o.has("site") else w):continue
		var v=o.v
		if v.y<-.22:continue
		for j in 14:
			var yaw=(j*2.4)
			var dest=w.ground(v+Vector3.BACK.rotated(Vector3.UP,yaw)*(1.46 if kind!="tree" else 2.02))
			if dest.y<.05 or absf(dest.y-v.y)>1.15:continue
			if p.ray(dest+Vector3.UP*1.8,dest,1):continue
			p.reset(dest+Vector3.UP*.025,yaw)
			g.cam.rotation=Vector3(-.43,yaw,0.)
			p.camera(.25)
			if away:w.gather_near()
			w.aim()
			if w.target.get("key","")==o.key:break
		if w.target.get("key","")!=o.key:continue
		await delay(4)
		for repeat in (3 if kind in ["tree","boulder"] else 1):
			w.start("use")
			await delay(19)
		if not g.record.changes.has(o.key) and (not o.has("site") or g.record.sites.has(o.key)):continue
		if kind=="reeds":shore=p.position
		print("collected ",kind," ",p.position)
		remaining-=1
		if not remaining:break
	check("harvest "+kind+" x"+str(n)+" remaining="+str(remaining),remaining==0)
func craft(items):
	g.ui.page("pack")
	for id in items:
		var found=g.ui.matches().find(id)
		var click=InputEventMouseButton.new()
		click.pressed=true
		click.button_index=1
		click.position=(Vector2(972+269*(found%2),202+51*(found/2))+g.ui.margin)*g.ui.zoom
		g.ui.pack_input(click)
		await delay(4)
		click.position=(Vector2(1003,724)+g.ui.margin)*g.ui.zoom
		g.ui.pack_input(click)
		check(id+" "+b.status,b.status.begins_with("Made"))
		await delay(5)
	g.ui.page("play")
func use(verb="use"):
	w.start(verb)
	await delay(19)
func place(kind):
	select(kind)
	w.start("alt")
	for i in 24:
		g.cam.rotation.y=i*TAU/24
		w.placement()
		if w.valid=="":break
	await delay(9)
	await use()
	check("place "+kind+" "+w.valid,not w.ghost and find_item(kind)<0)
	w.cancel()
func outing():
	check("empty pack",b.bag.count({})==36)
	if away:
		g.pose(148.,112.,-.25,0)
		await delay(180)
		while g.world.queue.size() and g.world.queue[0].d<95.:await delay(2)
	await harvest("lupine")
	await harvest("branch",3)
	await harvest("flint",3)
	await harvest("pebble")
	if away:
		g.pose(106.,58.,-.31,0.)
		await delay(30)
		while not g.world.active.has(Vector2i(2,1)) or g.world.active[Vector2i(2,1)].lod!=0:await delay(2)
	else:g.pose(-2.,-6.,-.28,0)
	await delay(12)
	await harvest("reeds",5)
	await craft(["binding","binding","binding","binding","binding","binding","binding","axe","shears","hammer"])
	select("shears")
	await harvest("lupine")
	if not away:g.pose(-5.,3.,-.28,0)
	await delay(16)
	select("axe")
	await harvest("tree")
	await delay(40)
	await harvest("drop")
	if find_item("log")<0:await harvest("drop")
	select("axe")
	await craft(["timber","timber","timber","timber","bucket","bucket","chest","planter"])
	select("bucket")
	if away:
		g.pose(shore.x,shore.z,-.34,.97)
		await delay(110)
	else:g.pose(-2.,-6.,-.34,.97)
	await delay(18)
	for j in 220:
		if w.near_water():break
		var dest=w.ground(shore+Vector3.RIGHT.rotated(Vector3.UP,j*2.4)*(.22+.061*j)) if away else w.ground(p.position-Vector3.RIGHT*.18)
		if away and (dest.y<0. or dest.y>.6):continue
		p.position=dest+Vector3.UP*.018
		await delay(2)
	print("scoop ",p.position," ",w.near_water()," ",b.held())
	await use()
	check("full bucket",b.count("water")==4)
	g.ui.page("pack")
	var src=find_item("bucket")
	var dest=src+1
	while dest<36 and b.bag[dest].get("id")!="bucket":dest+=1
	if dest<36:
		b.click(src)
		b.click(dest,true)
		await delay(16)
		check("partial vessel transfer",b.bag[src].water==3 and b.bag[dest].water==1)
	g.ui.page("play")
	if away:
		for j in 80:
			var v=w.ground(shore+Vector3.BACK.rotated(Vector3.UP,j*2.4)*(4+j*.18))
			if v.y>.4 and g.world.field.slope(v.x,v.z).y>.994 and not p.ray(v+Vector3.UP*2.,v,1):
				p.reset(v+Vector3.UP*.12,0.)
				break
	else:
		g.cam.rotation=Vector3(-.23,-2.9,0.)
		await press(KEY_F)
		await delay(34)
		await press(KEY_F)
		await delay(68)
		print("shore flight ",p.position," grounded ",p.grounded)
		g.pose(0.,9.,-.32,-.41)
	await delay(19)
	await place("planter")
	select("lupine cutting")
	await use()
	select("bucket")
	await use()
	check("watered",b.count("water")==3)
	await place("chest")
	await use("context")
	check("opened",b.chest.size()==18)
	if b.chest.size():
		for id in ["timber","bucket"]:
			if find_item(id)>=0:b.click(find_item(id),false,true)
		await delay(26)
		check("stored water",b.count("water",b.chest)==2)
		g.ui.page("play")
		b.chest=[]
	if not away:
		select("hammer")
		await harvest("boulder")
		g.pose(0.,9.,-.32,0.)
		await delay(8)
	print("SAVED ",g.record)
	g.save()
	g.args.append("reload")
	g.enter(g.code)
	print("REENTER ",g.ui.state,g.args)
	while g.ui.state=="loading":await delay(1)
	await delay(25)
	print("LOAD ",g.record)
	check("persisted cache",g.record.sites.values().any(func(a):return a.kind=="chest" and g.work.pack.count("water",a.slots)==2))
	check("persisted garden",g.record.sites.values().any(func(a):return a.moist==1))
	check("no bells",g.record.bells.is_empty())
func profile():
	for v in [[0,9,"grove"],[148,112,"forest"],[138,-21,"rainforest"],[17,-6,"stone"],[84,61,"flight"]]:
		g.pose(v[0],v[1],-.22,1.7 if v[0]>0 else 0.)
		if v[2]=="flight":
			p.position.y=68.
			g.cam.rotation.x=.135
			p.airborne=2.
			g.glide=true
			g.automate(KEY_W,true)
			g.automate(KEY_SHIFT,true)
		await delay(90)
		var a=[]
		var start=Time.get_ticks_usec()
		var t=start
		var mem=0.
		var late=0
		var max_stream=0.
		var jobs=g.world.jobs
		for j in (1800 if g.glide else 320):
			g.cam.rotation.y+=.001
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			a.append(.001*(now-t))
			if a.back()>33.333:late+=1
			if jobs!=g.world.jobs:max_stream=maxf(max_stream,a.back())
			jobs=g.world.jobs
			t=now
			mem=maxf(mem,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.)
		a.sort()
		print("PERF ",v[2]," ",g.get_window().size," frames ",a.size()," fps ",a.size()*1e6/(t-start)," p50 ",a[a.size()/2]," p95 ",a[int(a.size()*.95)]," p99 ",a[int(a.size()*.99)]," worst ",a.back()," VRAM ",mem," pos ",g.mx()," ",g.mz()," tiles ",g.world.jobs," removed ",g.world.removed," frames>33ms ",late," worst frame with attachment ",max_stream," flight ",g.glide)
func load_seed(seed_id):
	g.enter(seed_id)
	while g.ui.state=="loading":await delay(2)
	await delay(14)
	w=g.work
	b=w.pack
func ready_at(x,z):
	g.pose(x,z,-.2,.45)
	var k=Vector2i(roundi(x/48.),roundi(z/48.))
	await delay(5)
	while not g.world.active.has(k) or g.world.active[k].lod>0:await delay(1)
	await delay(14)
	w.gather_near()
func durable():
	var landscape=[]
	var points=[Vector2(-3,4),Vector2(-6.8,2),Vector2(4,2),Vector2(6,-7),Vector2(19,-9),Vector2(20,3)]
	for v in points:landscape.append(g.world.field.height(v.x,v.y))
	check("empty before test",b.bag.count({})==36)
	await harvest("lupine")
	var flower=g.record.changes.keys()[0]
	var bloom=w.objects.size()
	b.add(b.stack("axe"))
	b.add(b.stack("hammer"))
	b.add(b.stack("bucket",1,3))
	select("axe")
	await harvest("tree")
	check("felled tree starts a physical fall",not w.falls.is_empty())
	await delay(48)
	await harvest("stump")
	await ready_at(0.,9.)
	select("hammer")
	await harvest("boulder")
	var gone=g.record.changes.keys()
	print("depleted ",gone)
	check("3 removed and stump cleared",gone.size()==3 and not g.record.sites.values().any(func(a):return a.kind=="stump"))
	select("bucket")
	w.drop(g.record.slot)
	await delay(8)
	check("dropped vessel",b.count("water")==0 and g.record.sites.values().any(func(a):return a.item.get("water")==3))
	select("hammer")
	await ready_at(15.,3.)
	var cliff=p.ray(Vector3(20,32,3),Vector3(20,-3,3),1)
	var cliff_key=cliff.collider.get_meta("key","") if cliff else ""
	check("cliff has solid, excluded from hammer targets "+cliff_key,cliff_key!="" and not w.objects.has(cliff_key))
	await use()
	check("cliff remains solid",not g.record.changes.has(cliff_key) and p.ray(Vector3(20,32,3),Vector3(20,-3,3),1).size()>0)
	await ready_at(0.,9.)
	g.save()
	var start=g.world.anchor
	await ready_at(889.,52.)
	check("origin shifted and home evicted",g.world.anchor!=start and not g.world.active.has(Vector2i.ZERO))
	await ready_at(0.,9.)
	check("returned across rebase",g.world.anchor==start)
	g.save()
	g.args.append("reload")
	await load_seed(614)
	await ready_at(139.,112.)
	check("separate seed has no harvest",g.record.changes.is_empty() and b.bag.count({})==36)
	print("seed 614 upland ",g.mx()," ",g.mz()," region ",g.area)
	g.prefs.quality=0
	await load_seed(74)
	print("reloaded ",g.code," ",g.record.changes," ",g.record.sites.keys()," ",g.record.elapsed,g.world.quality)
	check("reload in Low",g.world.quality==0 and g.record.changes.keys()==gone)
	var active=g.world.active[Vector2i.ZERO]
	for key in gone:
		var obj=active.resources[key]
		var scale=obj.mm.get_instance_transform(obj.index).basis.x.length()
		print("rendered basis ",scale," body ",is_instance_valid(obj.body))
		check("hidden and no body "+key,scale<.001 and not is_instance_valid(obj.body))
	var heights=[]
	for v in points:heights.append(g.world.field.height(v.x,v.y))
	check("unchanged heights "+str(heights),heights==landscape)
	for key in gone:
		var v=active.resources[key].t.origin
		await ready_at(v.x,v.z)
		var hit=p.ray(v+Vector3.UP*2.,v-Vector3.UP*2.)
		check("exposed ground "+key+" y="+str(p.position.y),hit and hit.collider.collision_layer==2 and p.is_on_floor())
		g.automate(KEY_W,true)
		await delay(12)
		g.automate(KEY_W,false)
		check("walked on surface",p.position.distance_to(v)>.22)
	g.record.elapsed+=361.
	await ready_at(0.,9.)
	check("timed regrowth only",not g.record.changes.has(flower) and g.record.changes.size()==2)
	check("stored drop survives",g.record.sites.values().any(func(a):return a.item.get("water")==3))
func rocks():
	g.ui.hide()
	g.filming=true
	var tile=g.world.active[Vector2i.ZERO]
	for a in [[4.,2.,4.1],[6.,-7.,5.2],[19.,-9.,11.],[20.,3.,14.]]:
		var pos=Vector3(a[0],g.world.field.height(a[0],a[1]),a[1])
		if a[0]==4.:pos=Vector3(4.93,g.world.field.height(4.93,.94),.94)
		var hit=p.ray(pos+Vector3.UP*38.,pos-Vector3.UP*1.8,1)
		if not hit:continue
		var body=hit.collider
		var points=body.get_child(0).shape.get_faces()
		var lines=PackedVector3Array()
		for j in range(0,points.size(),3):
			for idx in [0,1,1,2,2,0]:lines.append(points[j+idx])
		var wire=MeshInstance3D.new()
		wire.mesh=ArrayMesh.new()
		var ar=[]
		ar.resize(Mesh.ARRAY_MAX)
		ar[0]=lines
		wire.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,ar)
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("56ffd6")
		wire.material_override=mat
		wire.cast_shadow=0
		body.add_child(wire)
		wire.scale=Vector3.ONE*1.004
		for j in 3:
			wire.visible=j==1
			if a[0]>10:
				var d=Vector3(-.78,.08,.22 if j<2 else -.24)
				if a[0]==20.:d=Vector3(-.59,-.075,.02 if j<2 else -.18)
				g.cam.position=pos+d*a[2]
				g.cam.look_at(pos+Vector3.UP*1.58)
			else:
				g.cam.position=pos+Vector3(-.68,.44,.72 if j<2 else -.72)*a[2]
				g.cam.look_at(pos+Vector3.UP*.15*a[2])
			for n in 12:await RenderingServer.frame_post_draw
			preload("../output.gd").png(g.get_viewport(), "rocks/Rock%d-%d.png"%[a[0],j])
		wire.queue_free()
		print("collision overlay ",a," ",body.get_meta("key")," triangles ",points.size()/3)
func journey():
	check("starts in first person",p.first and p.model.first and g.cam.position.distance_to(p.position+Vector3.UP*1.58)<.3)
	await press(KEY_F5)
	await delay(2)
	check("F5 switches to third person",not p.first and not p.model.first and g.cam.position.distance_to(p.position)>2.)
	await press(KEY_F5)
	await delay(2)
	check("F5 returns to first person",p.first and p.model.first)
	g.cam.rotation=Vector3(-.2,0.,0.)
	await delay(2)
	w.gather_near()
	w.aim()
	var slot=g.record.slot
	var rot=g.cam.rotation
	await press(KEY_QUOTELEFT)
	check("play pointer unlock",g.pointer_free and not g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and g.ui.message=="Pointer unlocked")
	mouse_motion(Vector2(80.,-40.))
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	await mouse_button(MOUSE_BUTTON_LEFT)
	await mouse_button(MOUSE_BUTTON_RIGHT)
	await delay(1)
	check("play pointer suppresses mouse input",g.cam.rotation==rot and g.record.slot==slot and w.timer==0. and p.action==0.)
	await press(KEY_QUOTELEFT)
	check("play pointer relock",not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and g.ui.message=="Pointer locked")
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	check("play wheel works when locked",g.record.slot==posmod(slot+1,9))
	w.select(slot)
	await press(KEY_QUOTELEFT)
	await press(KEY_I)
	check("pack resets pointer",g.ui.state=="pack" and not g.pointer_free and not g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	await press(KEY_ESCAPE)
	check("pack exit restores capture",g.ui.state=="play" and not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	await press(KEY_QUOTELEFT)
	await press(KEY_J)
	check("journal resets pointer",g.ui.state=="journal" and not g.pointer_free and not g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	await press(KEY_ESCAPE)
	check("journal exit restores capture",g.ui.state=="play" and not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	g.pose(0.,7.,-.12,0.)
	await delay(14)
	await press(KEY_B)
	await delay(19)
	check("placed light",g.record.pins.has([0,5]))
	g.pose(6.,-21.,.1,0.)
	await delay(18)
	await press(KEY_E)
	await delay(18)
	check("bell record",g.record.bells.has([6,-23]))
	g.pose(-9.,-10.,-.4,.7)
	await delay(19)
	check("surface swim",p.water)
	await press(KEY_F)
	await delay(27)
	check("water departure",g.glide and p.position.y>0.)
	var holder=p.position
	var live_phase=g.sky.phase
	var live_weather=g.weather
	await press(KEY_P)
	var pos=p.position
	var speed=p.velocity
	var phase=p.model.stroke
	await press(KEY_O)
	await delay(14)
	check("photo freezes motion",pos==p.position and speed==p.velocity and phase==p.model.stroke)
	for preset in [["Morning",.32],["Afternoon",.57],["Sunset",.72],["Night",.99],["Morning",.32]]:
		await press(KEY_T)
		check("photo time: "+preset[0],g.sky.phase==preset[1] and g.ui.message==preset[0])
	await delay(14)
	check("photo time stays fixed",g.sky.phase==.32)
	for weather in ["Clear","Rain","Mist"]:
		await press(KEY_V)
		await delay(48)
		var raining=weather=="Rain"
		check("photo precipitation: "+weather,g.life.rain.visible==raining and g.sky.water.get_shader_parameter("storm")==float(raining))
	await press(KEY_V)
	await delay(50)
	check("storm downpour",g.photo_storm.active and g.life.rain.amount_ratio>.9)
	var shelter=g.shelter
	var maple=Vector2(-6.8,2.)-shelter.center
	var pixel=Vector2i(maple*shelter.SCALE)+Vector2i.ONE*(shelter.RESOLUTION/2)
	check("maple shelters ground",shelter.image.get_pixelv(pixel).g>0.)
	var eye=g.cam.position
	g.cam.position.x+=4.
	shelter.update(g,0.)
	check("maple shelter stays in place",shelter.image.get_pixelv(pixel-Vector2i(16,0)).g>0.)
	g.cam.position=eye
	shelter.update(g,0.)
	g.photo_storm.next_strike=0.
	await delay(1)
	check("sky flashes first",g.photo_storm.flash.light_energy>0. and not g.photo_storm.bolt.visible)
	await delay(4)
	check("lightning before thunder",g.photo_storm.bolt.visible and g.photo_storm.flash.light_energy>0. and g.photo_storm.thunder_left>0.)
	await delay(16)
	check("lightning fades before distant thunder",not g.photo_storm.bolt.visible)
	var wait_for_thunder=ceili(g.photo_storm.thunder_left*30.)+3
	await delay(wait_for_thunder)
	check("distance-based thunder expires",g.photo_storm.thunder_left<=0.)
	await press(KEY_V)
	check("clear cancels storm",not g.photo_storm.active and not g.photo_storm.bolt.visible and g.photo_storm.thunder_left==0. and g.photo_storm.flash.light_energy==0.)
	var photo_fov=g.cam.fov
	var photo_rot=g.cam.rotation
	await press(KEY_G)
	var panel=g.ui.meadow
	check("grass controls release pointer",panel.visible and not g.want_mouse_captured())
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	check("grass controls keep lens fixed",g.cam.fov==photo_fov)
	var pattern=panel.sliders.meadow_ground
	var initial=pattern.value
	# Use viewport coordinates so the click is independent of the OS window position.
	for down in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		click.position=pattern.get_global_transform_with_canvas()*Vector2(2.,pattern.size.y*.5)
		click.global_position=click.position
		g.get_viewport().push_input(click,true)
		await delay(1)
	check("grass slider accepts pointer",pattern.value==0. and panel.status.text.begins_with("Live preview"))
	panel.save_settings()
	panel.defaults()
	check("grass defaults restored",pattern.value==initial)
	panel.restore()
	check("grass saved locally",pattern.value==0.)
	panel.defaults()
	await press(KEY_ESCAPE)
	check("grass controls return to photo",g.ui.state=="photo" and not panel.visible and g.want_mouse_captured())
	await press(KEY_QUOTELEFT)
	check("photo pointer unlock",g.pointer_free and not g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and g.ui.message=="Pointer unlocked")
	mouse_motion(Vector2(80.,-40.))
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	await delay(1)
	check("photo pointer suppresses mouse input",g.cam.fov==photo_fov and g.cam.rotation==photo_rot)
	await press(KEY_QUOTELEFT)
	check("photo pointer relock",not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and g.ui.message=="Pointer locked")
	await mouse_button(MOUSE_BUTTON_WHEEL_DOWN)
	check("photo wheel zooms when locked",g.cam.fov!=photo_fov)
	await press(KEY_QUOTELEFT)
	await press(KEY_ESCAPE)
	await delay(5)
	check("photo exit resets pointer",g.ui.state=="play" and not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	check("photo restores live time and weather",absf(g.sky.phase-live_phase)<.005 and g.weather==live_weather and g.photo_storm==null)
	check("resumed flight",g.glide and p.position!=pos)
	check("photo restores first person",p.first and p.model.first)
	await press(KEY_F5)
	check("F5 third person during flight",not p.first and g.glide)
	await press(KEY_F5)
	check("F5 first person during flight",p.first and g.glide)
	await press(KEY_ENTER)
	var chat_position=p.position
	var chat_time=g.world.elapsed
	g.automate(KEY_W,true)
	await delay(5)
	check("chat ignores movement keys",g.ui.chat.visible and Input.is_key_pressed(KEY_W) and g.key(KEY_W)==0.)
	check("flight and time continue in chat",g.glide and p.position!=chat_position and g.world.elapsed>chat_time)
	await press(KEY_QUOTELEFT)
	check("chat ignores pointer toggle",g.ui.chat.visible and not g.pointer_free and g.want_mouse_captured())
	g.automate(KEY_W,false)
	await press(KEY_ESCAPE)
	check("closing chat stays in play",not g.ui.chat.visible and g.ui.state=="play")
	await press(KEY_QUOTELEFT)
	await press(KEY_ESCAPE)
	var old=p.position
	await delay(6)
	check("pause",g.ui.state=="pause" and old==p.position)
	check("pause resets pointer",not g.pointer_free and not g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	await press(KEY_ESCAPE)
	await delay(8)
	check("resume restores capture",g.ui.state=="play" and not g.pointer_free and g.want_mouse_captured() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	g.pose(0.,9.,-.22,0.)
	await delay(10)
	await press(KEY_SPACE)
	await delay(5)
	await press(KEY_F)
	await delay(8)
	check("jump to glide",g.glide and p.launch==0.)
	await press(KEY_F)
	await delay(4)
	await press(KEY_F)
	check("abort flare",g.glide and not p.landing)
	await press(KEY_F8)
	check("F8 opens sky controls",g.ui.state=="devtool")
	var phase_before_adjust=g.sky.phase
	await press(KEY_RIGHT)
	check("sky controls adjust live time",g.sky.phase>phase_before_adjust+.015)
	g.ui.index=g.ui.rows.find("Reset to natural")
	await press(KEY_ENTER)
	g.ui.index=g.ui.rows.find("Weather")
	await press(KEY_RIGHT)
	check("sky controls select clear",g.weather==0)
	await press(KEY_RIGHT)
	check("sky controls select rain",g.weather==1)
	g.ui.index=g.ui.rows.find("Shooting star")
	await press(KEY_ENTER)
	check("sky controls launch shooting star",not g.life.meteors.is_empty())
	if not g.life.meteors.is_empty():
		var star=g.life.meteors[0].node
		var viewport=g.cam.get_viewport().get_visible_rect()
		check("shooting star starts inside the camera frame",g.cam.is_position_in_frustum(star.global_position) and viewport.has_point(g.cam.unproject_position(star.global_position)))
	g.ui.index=g.ui.rows.find("Meteor shower")
	await press(KEY_ENTER)
	var shower_stars={}
	for frame in 35:
		await delay(1)
		for meteor in g.life.meteors:
			shower_stars[meteor.node.get_instance_id()]=true
	check("meteor shower spawns successive stars",g.life.meteor_shower and shower_stars.size()>=3)
	g.ui.index=g.ui.rows.find("Reset to natural")
	await press(KEY_ENTER)
	check("sky reset clears overrides",g.weather==-1 and g.time_speed==1. and g.life.meteors.is_empty())
	g.sky_world_phase=.5
	check("daylight permits post-rain rainbow",g.try_spawn_natural_rainbow(true,0.) and g.rainbow_natural_timer>0.)
	await press(KEY_ESCAPE)
	check("sky controls return to play",g.ui.state=="play")
	g.save()

func safety():
	await ready_at(0.,9.)
	g.cam.rotation.y=0.
	await delay(4)
	w.aim()
	var key=w.target.get("key","")
	var kind=w.target.get("kind","")
	check("starter reachable",key!="" and kind in ["flint","branch","pebble","lupine"])
	w.start("use")
	var uncommitted=g.record.changes.duplicate()
	g.save()
	check("pre-contact save does not consume target",not uncommitted.has(key))
	p.position.z+=1.04
	await delay(20)
	check("interrupted action preserved resource",not g.record.changes.has(key) and b.bag.count({})==36)
	await ready_at(0.,9.)
	g.cam.rotation.y=0.
	await delay(4)
	for i in 30:w.start("use")
	await delay(19)
	print("attempt ",key," committed ",g.record.changes.keys()," total ",b.count(kind))
	check("30 presses, one pickup",g.record.changes.has(key) and b.count(kind)==1 and g.record.changes.size()==1)
	b.add(b.stack("chest",2))
	select("chest")
	await ready_at(-9.,-10.)
	w.start("alt")
	await delay(2)
	check("underwater site rejected",w.ghost and w.valid!="")
	await use()
	check("rejected preview retains both chests",b.count("chest")==2 and g.record.sites.is_empty())
	await press(KEY_ESCAPE)
	check("cancel preview in play",not w.ghost and g.ui.state=="play")
	await ready_at(0.,9.)
	g.cam.rotation.y=0.
	await delay(4)
	w.start("alt")
	for i in 20:
		g.cam.rotation.y=i*PI*.1
		w.placement()
		if w.valid=="":break
	await use()
	check("one chest placed",b.count("chest")==1 and g.record.sites.size()==1)
	w.start("alt")
	check("duplicate site rejected",w.ghost and w.valid!="")
	w.cancel()
	w.aim()
	if w.target.get("kind")=="chest":
		var id=w.target.key
		g.record.sites[id].slots[3]=b.stack("bucket",1,3)
		await use("lift")
		check("nonempty cache protected",g.record.sites.has(id) and g.record.sites[id].slots[3].water==3)
		await use("context")
		if b.chest.size()==18:
			b.click(39,false,true)
			b.click(39,false,true)
			check("double transfer preserves one bucket",b.count("bucket")==1 and b.count("water")==3 and b.chest[3]=={})
			await press(KEY_ESCAPE)
			await use("lift")
			check("recovered empty chest",b.count("chest")==2 and g.record.sites.is_empty())
		else:check("cache opens",false)
	else:check("cache reachable",false)
	await ready_at(0.,9.)
	await press(KEY_F)
	await press(KEY_F)
	await delay(18)
	check("second press during anticipation cancels",p.grounded and not g.glide)
	await press(KEY_F)
	await delay(19)
	check("standing launch",g.glide and not p.grounded)
	for j in 3:
		await press(KEY_F)
		await delay(2)
		await press(KEY_F)
	check("repeat landing cancellation",g.glide and not p.landing)

func orchid():
	g.weather=0
	g.sky.phase=.49
	for id in ["shears","bucket","planter"]:b.add(b.stack(id))
	await ready_at(141,-23)
	await delay(80)
	select("shears")
	await harvest("mistbell orchid")
	check("wild cutting",b.count("mistbell orchid cutting")==1)
	select("bucket")
	await use()
	check("spring water",b.count("water")==4)
	await ready_at(0,9)
	g.pose(0.,9.,-.32,-.41)
	await delay(35)
	await place("planter")
	select("mistbell orchid cutting")
	await use()
	select("bucket")
	await use()
	check("one measure",b.count("water")==3)
	g.record.elapsed+=67.
	g.save()
	if "reload" not in g.args:g.args.append("reload")
	await load_seed(74)
	check("garden reload",g.record.sites.values().any(func(a):return a.moist==1 and a.plant=="mistbell orchid cutting"))
	g.ui.hide()
	var daytime_width=0.
	for phase in [.49,.75]:
		check("set live orchid phase",g.dev_set_time(phase))
		await delay(40)
		check("orchid sky follows live time",absf(g.sky.phase-phase)<.01)
		# Verify the live plant as well as the serialized record.
		var visible=false
		for key in g.record.sites:
			if g.record.sites[key].plant!="mistbell orchid cutting" or not w.placed.has(key):continue
			var bloom=w.placed[key].get_node_or_null("Bloom")
			if not bloom or not bloom.has_node("Pearl"):continue
			var light=bloom.get_node("Pearl").light_energy
			if phase<.5:
				daytime_width=bloom.scale.x
				visible=daytime_width>0. and light<.01
			else:visible=daytime_width>0. and bloom.scale.x>daytime_width and light>1.
		check("daylight cutting" if phase<.5 else "dusk spread and glow",visible)
		if not OS.has_feature("template"):preload("../output.gd").png(g.get_viewport(), "Garden"+str(phase)+".png")
