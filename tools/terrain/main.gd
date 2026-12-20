extends SceneTree
const Highlands=preload("res://world/highlands.gd")
const Atlas=preload("res://world/atlas.gd")
const Batch=preload("res://world/batch.gd")
var lab=OS.get_environment("WINDHALOS_LAB")+"/"
var out=OS.get_environment("WINDHALOS_OUTPUT")+"/"
var measure=load(lab+"measure.gd")
const rings=preload("res://world/rings.gd")
const fold=preload("res://world/fold.gd")
var args=OS.get_cmdline_user_args()
var s={"version":"atlas","seed":74,"x":88.,"z":-329.,"step":1.,"layer":0,"radius":100,"width":10,"a":[88.,-329.],"b":[188.,-329.],"yaw":-PI/2,"pitch":-.24,"material":0,"plants":false}
var f
var ui=Control.new()
var entry=LineEdit.new()
var font=ThemeDB.fallback_font
const FIELDS=["province","age","hard","lift","spine","spur","pass","erosion"]
var layers=["Shade","Height","Contours","Slope","Relief","Sites"]
var texture
var displayed_step=0.
var job=Thread.new()
var generation=0
var pitch=4
var pending=true
var line
var site
var info
var world
var cam
var ground
var plants
var catalog
var serial=0
const INK=Color("13232d")
const PAPER=Color("ede9da")
const GOLD=Color("ffd07b")
const MAP=Rect2(0,74,1120,700)

func _initialize():
	call_deferred("start")

func field(state):
	if state.version==Highlands.GENERATOR:return Highlands.new(int(state.seed))
	if state.version=="fold-1":return fold.new(int(state.seed))
	return Atlas.new(int(state.seed))

func save_json(name,data):
	var file=FileAccess.open(out+name+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"  ",true,true))

func start():
	if args[0] in ["check","scan"]:
		ui.free()
		entry.free()
		survey()
		return
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.draw.connect(draw)
	root.window_input.connect(on_input)
	ui.add_child(entry)
	entry.position=Vector2(330,14)
	entry.size=Vector2(470,44)
	entry.text_submitted.connect(go)
	if args.size()>1 and args[1]!="":restore(args[1])
	refresh()
	if args[0]=="plates":plates()
	elif args[0]=="bench":benchmark()
	elif args[0]=="travel":travel_check()
	elif s.has("camera"):stand(s.camera)

func restore(path):
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if !(data is Dictionary) or !data.has_all(s.keys().filter(func(k):return k!="camera")) or data.version not in ["atlas","fold-1",Highlands.GENERATOR]:
		printerr("Unsupported terrain bookmark")
		return
	s=data
	for key in ["seed","layer","radius","width","material"]:s[key]=int(s[key])

func survey():
	load(lab+"scan.gd").new().routes(self)
	if args[0]=="scan":load(lab+"scan.gd").new().stats(self)
	load(lab+"check.gd").new().run(fold)
	load(lab+"check.gd").new().geometry(fold,rings)
	f=field(s)
	for p in [[88.,-329.],[-99999988.,-99999329.]]:
		var h=f.height(p[0],p[1])
		var row={"height":h,"profiles":[],"sites":[]}
		for d in [[100,0],[0,100]]:
			row.profiles.append(measure.profile(f,p,[p[0]+d[0],p[1]+d[1]]))
		for w in [5,10,30]:row.sites.append(measure.site(f,p[0],p[1],w))
		print("SCAN ",p," ",h," east/south ",row.profiles[0].steep," ",row.profiles[1].steep)
		save_json(str(p[0]),row)
		assert(sample(f,p[0],p[1],1)==h)
		if p[0]==88:
			assert(absf(h-128.583007)<.001)
			var best=[h,88.,-329.]
			for i in range(-50,51):
				for j in range(-50,51):
					var y=f.height(88+i*.1,-329+j*.1)
					if y>best[0]:best=[y,88+i*.1,-329+j*.1]
			print("SCAN local max ",best)
	print("SCAN complete")
	quit()

func go(t):
	var v=t.split(" ",false)
	if v.size()==4 and v[0].is_valid_int() and v[1].is_valid_float() and v[2].is_valid_float() and v[3].is_valid_float():
		s.seed=clampi(int(v[0]),-2147483648,2147483647)
		s.x=float(v[1])
		s.z=-float(v[2])
		s.step=clampf(float(v[3]),.05,5000.)
		s.x=clampf(s.x,-1e9,1e9)
		s.z=clampf(s.z,-1e9,1e9)
		s.a=[s.x,s.z]
		s.b=[s.x+100*s.step,s.z]
		entry.release_focus()
		refresh()

func refresh():
	s.x=clampf(s.x,-1e9,1e9)
	s.z=clampf(s.z,-1e9,1e9)
	entry.text="%d  %.6f  %.6f  %.6f"%[s.seed,s.x,-s.z,s.step]
	f=field(s)
	line=measure.profile(f,s.a,s.b)
	site=measure.site(f,s.x,s.z,s.width)
	info="Atlas   natural %.2f m   •   %s"%[f.natural(s.x,s.z),f.region(s.x,s.z)]
	if s.version!="atlas":
		var r={}
		f.evaluate(s.x,s.z,r)
		info="%s   •   owner %s   lift %.3f\nProvince %s   weights %s\nAge %.2f   resistance %.2f   erosion %.2f\nSpine %.2f   branch %.2f   pass %.2f\nBase %.1f + uplift %.1f + detail %.2f m\nAfter compression %.3f m   •   rock 27+ snow 55+"%[r.form,r.get("owner","—"),r.lift,r.province.cell,"%.2f %.2f %.2f %.2f"%r.province.weights,r.province.age,r.province.hard,r.erosion,r.spine,r.spur,r.pass,r.base,r.uplift_m,r.detail,r.height]
		if f is Highlands:
			info=info.get_slice("   •   rock",0)+"\nJourney surface %.3f m   •   %s"%[f.height(s.x,s.z),f.region(s.x,s.z)]
	generation+=1
	texture=null
	pitch=4
	pending=true
	ui.queue_redraw()

func sample(field_ref,x,z,d):
	var h=field_ref.height(x,z)
	if d>=100:
		for offset in [[-.25,.25],[.25,-.25],[.25,.25],[-.25,-.25]]:
			h=maxf(h,field_ref.height(x+offset[0]*d,z+offset[1]*d))
	return h

func raster(state,id,k):
	var terrain=field(state)
	var d=state.step*k
	var w=280/k
	var h=ceili(175./k)
	var pixels=PackedByteArray()
	var rows=[]
	for j in range(-1,h+1):
		if generation!=id:return null
		var row=PackedFloat64Array()
		for i in range(-1,w+1):
			row.append(sample(terrain,state.x+(i*k-140)*state.step,state.z+(j*k-87)*state.step,d))
		rows.append(row)
	for j in h:
		if generation!=id:return null
		for i in w:
			var y=rows[j+1][i+1]
			var n=Vector3(rows[j+1][i]-rows[j+1][i+2],2*d,rows[j][i+1]-rows[j+2][i+1]).normalized()
			var g=rad_to_deg(acos(n.y))
			var shade_normal=Vector3(n.x,n.y*.24,n.z).normalized() if d>10 else n
			var light=.49+.49*shade_normal.dot(Vector3(-.6,.55,-.58))
			var c=Color("21586a").lerp(Color("97ad77"),smoothstep(-20,35,y)).lerp(Color("dbc494"),smoothstep(35,150,y)).lerp(Color.WHITE,smoothstep(150,4000,y))
			match state.layer:
				0:c=Color("e2dcc8")*light
				2:
					c*=light
					if fposmod(y,10 if d<5 else 100)<minf(5,d*.55):c=INK
				3:c=Color("408b88").lerp(Color("ffd980"),smoothstep(0,12,g)).lerp(Color("a3373e"),smoothstep(12,50,g))
				4:c=Color("1c4258").lerp(GOLD,smoothstep(0,state.radius,measure.relief(terrain,state.x+(i*k-140)*state.step,state.z+(j*k-87)*state.step,state.radius)))
				5:c=Color("7cb775") if g<=5 else (GOLD if g<=12 else Color("594f55"))
				_:
					var r={}
					terrain.evaluate(state.x+(i*k-140)*state.step,state.z+(j*k-87)*state.step,r)
					var key=FIELDS[state.layer-6]
					var value=r.get(key,r.province.get(key,0))
					if key=="province":value=r.province.weights.max()
					c=INK.lerp(GOLD,value)
			pixels.append(c.r8)
			pixels.append(c.g8)
			pixels.append(c.b8)
	return [id,k,w,h,pixels]

func _process(dt):
	if job.is_started() and !job.is_alive():
		var result=job.wait_to_finish()
		if result is Array and result[0]==generation:
			texture=ImageTexture.create_from_image(Image.create_from_data(result[2],result[3],false,Image.FORMAT_RGB8,result[4]))
			displayed_step=s.step*result[1]
			pending=result[1]>1
			pitch=1
			ui.queue_redraw()
	if pending and !job.is_started() and !world:
		job.start(raster.bind(s.duplicate(true),generation,pitch))
	if args[0]=="inspect" and world and !loading:move(dt)
	return false

func _finalize():
	cancel_stream()
	generation+=1
	if job.is_started():job.wait_to_finish()
	if mesh_job.is_started():mesh_job.wait_to_finish()

func label(x,y,t,size=19,color=PAPER):
	ui.draw_string(font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func project(p):
	return Vector2(562+(p[0]-s.x)*4/s.step,424+(p[1]-s.z)*4/s.step)

func locate(p):
	return [s.x+(p.x-562)*s.step/4,s.z+(p.y-424)*s.step/4]

func draw():
	ui.draw_rect(Rect2(0,0,1800,1000) if !world or loading else Rect2(0,0,1600,74),INK)
	label(22,46,"WINDHALOS   /   "+s.version,24,GOLD)
	label(820,44,"E %.2f   N %.2f    •    %.3f m    •    %s"%[s.x,-s.z,f.height(s.x,s.z),["Clay","Land","Grade"][s.material] if world else "seed   east   north   m/sample"],20)
	if world:
		if loading:label(600,445,"Sampling terrain…",30,GOLD)
		if !loading:
			var pose=pose_at_camera()
			label(330,44,"%s   E %.1f   N %.1f   Y %.2f"%["Walk" if walking else "Free",pose[0],-pose[2],pose[1]],16,GOLD)
		ui.draw_rect(Rect2(0,843,1600,57),INK)
		label(25,880,"Esc map    WASD move    G walk/free    E/Q rise/fall    Shift fast    M surface    V plants    B compare    P export",20)
		return
	if texture:ui.draw_texture_rect(texture,MAP,false)
	var a=project(s.a)
	var b=project(s.b)
	if MAP.has_point(a) or MAP.has_point(b):
		ui.draw_line(a.limit_length(100000),b.limit_length(100000),Color("bc3740"),3)
	ui.draw_circle(Vector2(562,424),8,INK,false,3)
	ui.draw_rect(Rect2(1120,74,480,850),INK)
	ui.draw_rect(Rect2(0,774,1120,126),INK)
	ui.draw_rect(Rect2(14,93,245,47),INK)
	label(26,124,"↑ N    %.2f m"%[s.step*32],20)
	ui.draw_line(Vector2(18,143),Vector2(146,143),Color.WHITE,5)
	label(1140,110,(layers[s.layer] if s.layer<6 else FIELDS[s.layer-6])+("   …" if pending else ""),25,GOLD)
	label(1140,139,"Weight 0–1   •   dark to gold" if s.layer>=6 else ["NW light   •   4.17× VE above 10 m","Sea / 35 / 150 / 4000 m","Bands every %d m"%[10 if s.step<5 else 100],"0° teal   12° gold   50° red","0–%d m   ±%d m square   5×5"%[s.radius,s.radius],"Green ≤5°   gold ≤12°   dark >12°"][s.layer],18)
	label(1140,166,"Peak of 5 samples per pixel" if displayed_step>=100 else "Point samples   •   %.3f m grid"%displayed_step,17)
	label(1140,205,"Site estimate   /   %d m square"%s.width,23,GOLD)
	label(1140,235,"%.2f m² connected ≤5°   •   %.1f° max"%[site.gentle_m2,site.max_deg])
	label(1140,262,"Δ %.3f m   twist %.3f m   %s"%[site.span,site.twist,"STEEP EDGE" if site.steep_edge else "edge ≤12°"])
	label(1140,290,"0.5 m grid   •   terrain only",17)
	label(1140,328,"Section   /   %.2f m"%line.length,23,GOLD)
	label(1140,356,"E %.1f N %.1f   →   E %.1f N %.1f"%[s.a[0],-s.a[1],s.b[0],-s.b[1]],17)
	var low=line.h.min()
	var high=line.h.max()
	var span=maxf(.001,high-low)
	var pts=PackedVector2Array()
	for i in line.h.size():pts.append(Vector2(1140+424.*i/(line.h.size()-1),505-110*(line.h[i]-low)/span))
	ui.draw_polyline(pts,GOLD,2,true)
	label(1140,385,"%.2f–%.2f m    VE %.2f×"%[low,high,line.length*110/(424*span)])
	label(1140,535,"↑ %.1f   ↓ %.1f m   max %.1f°   Δx %.2f m"%[line.up,line.down,line.steep,line.step])
	label(1140,562,"Straight section only   •   compare routes",17)
	var mouse=ui.get_local_mouse_position()
	if Rect2(1140,390,424,120).has_point(mouse):
		var u=(mouse.x-1140)/424
		ui.draw_circle(pts[roundi(u*(pts.size()-1))],6,PAPER)
		ui.draw_circle(a.lerp(b,u),7,Color.RED)
		label(1140,590,"%.2f m along   /   %.2f m high"%[u*line.length,line.h[roundi(u*(pts.size()-1))]])
	for i in info.split("\n").size():label(1140,622+i*24,info.split("\n")[i],17)
	label(22,818,"Drag pan   •   Wheel zoom   •   Click center   •   Right drag section   •   L layer   •   R radius   •   F footprint",19)
	label(22,862,"Enter stand here   /   B compare   /   H journey   /   P export PNG + JSON   /   O reopen last   /   Home summit",20,GOLD)
	label(1140,854,"Exports this session   %d"%serial)

var pressed
var origin
func on_input(e):
	if args[0]!="inspect" or !f or loading:return
	if entry.has_focus():
		if e is InputEventKey and e.keycode==KEY_ESCAPE:entry.release_focus()
		if e is InputEventMouseButton and MAP.has_point(e.position):entry.release_focus()
		else:return
	if e is InputEventKey and e.pressed and !e.echo:
		match e.keycode:
			KEY_B,KEY_H:
				var pose=pose_at_camera() if world else []
				var active=world!=null
				if active:leave()
				s.version="fold-1" if s.version=="atlas" else "atlas"
				if e.keycode==KEY_H:s.version=Highlands.GENERATOR
				s.layer=mini(5,s.layer)
				refresh()
				if active:stand(pose)
			KEY_G:
				if world:
					walking=!walking
					ui.queue_redraw()
			KEY_P:
				if world or !pending:export_view()
			KEY_ESCAPE:
				if world:leave()
			KEY_M:
				if world:
					s.material=(s.material+1)%3
					shade()
			KEY_V:
				if world:
					s.plants=!s.plants
					plants.visible=s.plants
			KEY_ENTER:
				if !world:stand()
			KEY_O:
				if serial and !world:
					restore(out+str(serial)+".json")
					refresh()
			KEY_HOME:
				if !world:go("74 88 329 1")
			KEY_L,KEY_R,KEY_F:
				if world:return
				if e.keycode==KEY_L:s.layer=(s.layer+1)%(layers.size()+(FIELDS.size() if s.version!="atlas" else 0))
				if e.keycode==KEY_R:s.radius={10:100,100:1000,1000:10}[s.radius]
				if e.keycode==KEY_F:s.width={5:10,10:30,30:5}[s.width]
				refresh()
	if world:
		if e is InputEventMouseMotion:
			s.yaw-=e.relative.x*.003
			s.pitch=clampf(s.pitch-e.relative.y*.003,-1.55,1.55)
		return
	if e is InputEventMouseMotion:
		ui.queue_redraw()
		if pressed!=null and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
			s.x=origin[0]-(e.position.x-pressed.x)*s.step/4
			s.z=origin[1]-(e.position.y-pressed.y)*s.step/4
			refresh()
	if e is InputEventMouseButton:
		if !e.pressed:
			if pressed!=null and MAP.has_point(e.position):
				var p=locate(e.position)
				if e.button_index==2:
					s.a=locate(pressed)
					s.b=p
				elif pressed.distance_to(e.position)<3:
					s.x=p[0]
					s.z=p[1]
				refresh()
			pressed=null
		elif MAP.has_point(e.position):
			if e.button_index in [1,2]:
				pressed=e.position
				origin=[s.x,s.z]
			elif e.button_index in [4,5]:
				var p=locate(e.position)
				s.step=clampf(s.step*(.5 if e.button_index==4 else 2.),.05,5000.)
				var q=locate(e.position)
				s.x+=p[0]-q[0]
				s.z+=p[1]-q[1]
				refresh()

func export_view():
	serial+=1
	var name=str(serial)
	var bookmark=s.duplicate(true)
	bookmark.erase("camera")
	if world:bookmark.camera=pose_at_camera()
	save_json(name,bookmark)
	var explanation={}
	if s.version!="atlas":f.evaluate(s.x,s.z,explanation)
	save_json(name+"-survey",{"state":bookmark,"formation":explanation,"site":site,"section":line,"height":f.height(s.x,s.z),"info":info})
	ui.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+name+".png")

func leave():
	cancel_stream()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	world.free()
	world=null
	entry.show()
	ui.queue_redraw()

var walking=false
var mesh_job=Thread.new()
var loading=false
var anchor_x
var anchor_z

func pose_at_camera():
	return [anchor_x+cam.position.x,cam.position.y,anchor_z+cam.position.z]

# Streaming jobs own independent fields. Only the main thread touches nodes.
var grid_x
var grid_z
var offsets=[]
var samples=[]
var patches=[]
var jobs=[]
var targets=[]
var plant_cell
var surface

func cancel_stream():
	for part in jobs:
		if part.task!=-1:WorkerThreadPool.wait_for_task_completion(part.task)
		if part.has("node"):part.node.free()
	jobs.clear()
	patches.clear()
	samples.clear()

func sample_patch(part):
	var terrain=field(part.state)
	var level=part.level
	if level==-1:
		var batch=Batch.new(terrain,part.x,part.z)
		terrain.populate(batch,0,.45)
		part.batch=batch
	else:
		part.arrays=rings.ring(terrain,part.x,part.z,level,part.hole,part.old,part.shift)

func schedule_stream(offset):
	targets=rings.centres(offset)
	for level in targets.size():
		var delta=targets[level]-offsets[level]
		if delta==Vector2i.ZERO and (!level or targets[level-1]==offsets[level-1]):continue
		var hole=(targets[level-1]-targets[level])/(1<<level) if level else Vector2i.ZERO
		var part={"level":level,"state":s.duplicate(true),"old":samples[level],"shift":delta/(1<<level),
			"x":grid_x+targets[level].x*.6,"z":grid_z+targets[level].y*.6,"hole":hole,"task":-1}
		jobs.append(part)
	var cell=Vector2i((offset/48.).round())
	if s.plants and cell!=plant_cell:
		jobs.append({"level":-1,"state":s.duplicate(true),"x":grid_x+cell.x*48,"z":grid_z+cell.y*48,"cell":cell,"task":-1})
	for part in jobs:
		part.task=WorkerThreadPool.add_task(sample_patch.bind(part))

func stream(velocity):
	# Keep camera coordinates small without changing global sample positions.
	if maxf(absf(cam.position.x),absf(cam.position.z))>=384:
		var shift=Vector3(round(cam.position.x/48)*48,0,round(cam.position.z/48)*48)
		anchor_x+=shift.x
		anchor_z+=shift.z
		update_material_origin()
		cam.position-=shift
		ground.position-=shift
		plants.position-=shift
	var offset=Vector2(anchor_x-grid_x+cam.position.x,anchor_z-grid_z+cam.position.z)
	if jobs.is_empty():
		var lead=Vector2(velocity.x,velocity.z).limit_length(90)*.10
		var predicted=offset+lead
		if rings.centres(predicted)!=offsets or (s.plants and Vector2i((predicted/48.).round())!=plant_cell):
			schedule_stream(predicted)
		return
	# Stage one replacement per frame, then publish all matching edges together.
	for part in jobs:
		if part.task==-1:continue
		if !WorkerThreadPool.is_task_completed(part.task):return
		WorkerThreadPool.wait_for_task_completion(part.task)
		part.task=-1
		var node=Node3D.new()
		part.node=node
		if part.level==-1:
			part.batch.add_models(node,catalog,false)
		else:
			Batch.new(f).add_ground(node,part.arrays,null,part.level<=1)
		return
	for part in jobs:
		var level=part.level
		if level==-1:
			plants.free()
			plants=part.node
			plants.position=Vector3(part.x-anchor_x,0,part.z-anchor_z)
			plants.visible=s.plants
			world.add_child(plants)
			plant_cell=part.cell
		else:
			patches[level].free()
			patches[level]=part.node
			part.node.position=Vector3(targets[level].x*.6,0,targets[level].y*.6)
			part.node.get_child(0).material_override=surface
			ground.add_child(part.node)
			samples[level]=part.arrays
	offsets=targets
	jobs.clear()

func build(state,cx,cz):
	var terrain=field(state)
	var arrays=[]
	for level in 13:
		arrays.append(rings.ring(terrain,cx,cz,level))
	var batch=Batch.new(terrain,cx,cz)
	terrain.populate(batch,0,.45)
	return [batch,arrays]

func stand(pose=[]):
	if loading or world:return
	anchor_x=s.x if pose.is_empty() else pose[0]
	anchor_z=s.z if pose.is_empty() else pose[2]
	loading=true
	world=Node3D.new()
	root.add_child(world)
	entry.hide()
	cam=Camera3D.new()
	world.add_child(cam)
	cam.far=95000
	cam.near=.14
	cam.current=false
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("99c7e6")
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("869ac0")
	cam.environment.fog_enabled=true
	cam.environment.fog_density=.000022
	cam.environment.fog_light_color=Color("b5d4ed")
	var sun=DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation_degrees=Vector3(-23,-135,0)
	sun.shadow_enabled=true
	ground=Node3D.new()
	world.add_child(ground)
	plants=Node3D.new()
	world.add_child(plants)
	plants.visible=s.plants
	var cx=round(anchor_x/48)*48
	var cz=round(anchor_z/48)*48
	grid_x=cx
	grid_z=cz
	offsets=rings.centres(Vector2.ZERO)
	plant_cell=Vector2i.ZERO
	ground.position=Vector3(cx-anchor_x,0,cz-anchor_z)
	plants.position=ground.position
	mesh_job.start(build.bind(s.duplicate(true),cx,cz))
	while mesh_job.is_alive():await process_frame
	var result=mesh_job.wait_to_finish()
	var b=result[0]
	samples=result[1]
	for level in samples.size():
		var patch=Node3D.new()
		ground.add_child(patch)
		patches.append(patch)
		b.add_ground(patch,samples[level],null,level<=1)
		await process_frame
	if !catalog:catalog=preload("res://catalog.gd").new()
	catalog.sources.Stone.stone.set_shader_parameter("snow_band",Vector2(2664,3024) if f is Highlands else Vector2(58,72))
	b.add_models(plants,catalog,false)
	shade()
	cam.position=Vector3(0,f.height(anchor_x,anchor_z)+1.6,0)
	cam.rotation=Vector3(s.pitch,s.yaw,0)
	await physics_frame
	await physics_frame
	if !world:return
	var ray=PhysicsRayQueryParameters3D.create(Vector3.UP*16000,Vector3.DOWN*1000,2)
	var hit=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		push_error("Missing preview surface")
		loading=false
		leave()
		return
	print("SCAN collision minus direct ",hit.position.y-f.height(anchor_x,anchor_z))
	cam.position.y=hit.position.y+1.6 if pose.is_empty() else pose[1]
	cam.current=true
	loading=false
	if args[0]=="inspect":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ui.queue_redraw()

func update_material_origin():
	var offset=Vector2(anchor_x,anchor_z)
	catalog.sources.Stone.meadow.set_shader_parameter("origin_offset",offset)
	if s.material==1:surface.set_shader_parameter("world_offset",offset)

func shade():
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("aa937c")
	if s.material:
		mat=ShaderMaterial.new()
		if s.material==1 and f is Highlands:
			mat=preload("res://world/mountain_material.gd").make()
		elif s.material==1:
			mat.shader=preload("res://world/land.gdshader")
			mat.set_shader_parameter("gesso",preload("res://stone/gesso.png"))
			mat.set_shader_parameter("meadow_map",preload("res://stone/meadow.png"))
		else:
			mat.shader=Shader.new()
			mat.shader.code="shader_type spatial; varying float g; void vertex(){g=NORMAL.y;} void fragment(){ALBEDO=g>.9962?vec3(.2,.7,.3):g>.9781?vec3(.9,.6,.1):vec3(.7,.15,.1);}"
	surface=mat
	update_material_origin()
	for patch in patches:patch.get_child(0).material_override=mat
	ui.queue_redraw()

func move(dt):
	ui.queue_redraw()
	cam.rotation=Vector3(s.pitch,s.yaw,0)
	var v=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	travel(v,dt)

func travel(v,dt,fast=Input.is_key_pressed(KEY_SHIFT)):
	var before=cam.position
	if walking:
		v.y=0
		var dest=cam.position+v.normalized().rotated(Vector3.UP,s.yaw)*minf(.3,dt*(7 if fast else 4))
		var ray=PhysicsRayQueryParameters3D.create(dest+Vector3.UP,dest-Vector3.UP*3,2)
		var hit=cam.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.normal.y>cos(.94):
			cam.position=hit.position+Vector3.UP*1.6
	else:
		var direction=cam.basis*Vector3(v.x,0,v.z)+Vector3.UP*v.y
		cam.position+=direction*dt*(90 if fast else 6)
	stream((cam.position-before)/maxf(dt,.00001))

func plates():
	s.version="fold-1"
	for step in [1500,400,80]:
		for side in [-1,1]:
			go("74 %d -54000 %d"%[59000+side*140*step,step])
			while pending:await process_frame
			await export_view()
	for t in ["74 0 -230000 50","74 59565 -61214 50","74 85804 -31039 10","74 49910 -66868 8","74 60887 -56047 5","74 -2841754 -3318367 80","142 50756 -54414 50","614 39121 -58487 50","74 35000 -54000 100","74 81000 -54000 100","74 -2891754 -3323367 400","74 -2809754 -3340867 200"]:
		go(t)
		s.yaw=PI/2 if s.x>70000 or s.x==-2809754 else -PI/2
		s.pitch=.17 if s.x in [-2891754,-2809754] else -.065
		while pending:await process_frame
		await export_view()
		await process_frame
		stand()
		while loading:await process_frame
		await process_frame
		await export_view()
		leave()
	s.version="atlas"
	s.pitch=-.24
	s.yaw=-PI/2
	for t in ["74 88 329 1","74 -99999988 99999329 2"]:
		go(t)
		while pending:await process_frame
		await export_view()
		restore(out+str(serial)+".json")
		refresh()
		await process_frame
		stand()
		while loading:await process_frame
		for m in [0,1]:
			s.material=m
			shade()
			await process_frame
			await export_view()
		leave()
	await traverse()
	print("SCAN complete")
	quit()

func traverse():
	s.version="fold-1"
	s.material=0
	go("74 60887 -56047 1")
	await process_frame
	stand()
	while loading:await process_frame
	walking=true
	for i in 250:
		travel(Vector3.FORWARD,.06)
		assert(!loading)
		await physics_frame
	var pose=pose_at_camera()
	print("SCAN walk ",pose," grid offset ",offsets[0])
	assert(offsets[0].x>0 and pose[0]>60945)
	assert(absf(pose[1]-1.6-f.height(pose[0],pose[2]))<.1)
	await export_view()
	leave()
	restore(out+str(serial)+".json")
	refresh()
	await process_frame
	stand(s.camera)
	while loading:await process_frame
	assert(absf(pose_at_camera()[0]-pose[0])<.001)
	cam.position.y+=8500
	cam.rotation.x=-.91
	s.pitch=-.91
	await process_frame
	await export_view()
	leave()

func benchmark():
	print("SCAN device ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size)
	var rows=[]
	for version in ["atlas","fold-1"]:
		s.version=version
		go("74 0 -230000 2")
		generation+=1
		pending=false
		var terrain=field(s)
		for lap in 2:
			var start_time=Time.get_ticks_usec()
			var checksum=0.
			for i in 4096:checksum+=terrain.height(s.x+i*.6,s.z)
			print("SCAN ",version," lap ",lap," 4096 queries us ",Time.get_ticks_usec()-start_time," sum ",checksum)
		var frames=[]
		for chunk in 12:
			s.x=chunk*96.
			var begin=Time.get_ticks_msec()
			stand()
			while loading:await process_frame
			var ms=Time.get_ticks_msec()-begin
			for i in 20:await RenderingServer.frame_post_draw
			var prev=Time.get_ticks_usec()
			for i in 45:
				cam.position.x+=.12
				await RenderingServer.frame_post_draw
				var now=Time.get_ticks_usec()
				frames.append((now-prev)*.001)
				prev=now
			var mem=OS.get_static_memory_usage()
			rows.append([version,chunk,ms,mem])
			print("SCAN ",version," E ",s.x," build_ms ",ms," static_bytes ",mem)
			leave()
		frames.sort()
		print("SCAN ",version," 540 frames ms p50/95/99 ",frames[270]," ",frames[513]," ",frames[534])
	save_json("builds",rows)
	print("SCAN complete")
	quit()

func travel_check():
	await traverse()
	walking=false
	s.plants=false
	s.pitch=-.85
	s.yaw=-PI/2
	go("74 -2891754 -3323367 400")
	stand()
	while loading:await process_frame
	var start=pose_at_camera()
	var original=world
	var horizon=patches[-1]
	var camera=cam
	for direction in [Vector3.UP,Vector3.DOWN,Vector3.ZERO]:
		for i in 60:
			travel(direction,1./60,true)
			await process_frame
			assert(!loading and cam==camera and world==original)
		var p=pose_at_camera()
		assert(start[0]==p[0] and start[2]==p[2])
	assert(absf(start[1]-pose_at_camera()[1])<.01)
	print("SCAN pitched vertical movement fixed X/Z ",start)
	cam.rotation.x=0
	s.pitch=0
	cam.position.y+=180
	var worst=0.
	var swaps=0
	var last=offsets
	for i in 720:
		travel(Vector3.FORWARD,1./60,true)
		assert(!loading and cam==camera and world==original and patches[-1]==horizon)
		if last!=offsets:
			last=offsets
			swaps+=1
		var p=pose_at_camera()
		worst=maxf(worst,absf(p[0]-grid_x-offsets[0].x*.6))
		if i in [0,359,719]:
			await export_view()
		await create_timer(1./60).timeout
	print("SCAN fast flight metres ",pose_at_camera()[0]-start[0]," swaps ",swaps," max centre lag ",worst," anchor ",anchor_x)
	assert(swaps>10 and anchor_x>start[0]+700 and worst<48)
	leave()
	print("SCAN complete")
	quit()
