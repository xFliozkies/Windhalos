extends Node3D
const Pack=preload("pack.gd")
const Gear=preload("gear.gd")
const TreeFall=preload("tree_fall.gd")
var game
var p
var pack
var r
var objects={}
var target={}
var prompt=""
var preview
var rotation_step=0
var valid=""
var held
var highlight
var next_scan=0.
var waiting={}
var timer=0.
var previous=""
var tracked=Vector3.INF
var falls:Array[TreeFall]=[]
var placed={}
var last_pos=Vector3.INF
var ghost=false
var marks={}
func setup(g,fresh):
	game=g
	p=g.pilot
	r=g.record
	pack=Pack.new(r,fresh)
	r.merge({"scars":{}})
	highlight=MeshInstance3D.new()
	highlight.mesh=TorusMesh.new()
	highlight.mesh.inner_radius=.138
	highlight.mesh.outer_radius=.152
	var glow=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color(1.9,1.3,.51)
	highlight.material_override=glow
	highlight.cast_shadow=0
	add_child(highlight)
	highlight.hide()
	p.model.mat.set_shader_parameter("trim",Color(r.tint))
func at(site):
	return Vector3(site.x-game.mx()+p.position.x,site.y,site.z-game.mz()+p.position.z)
func ground(v):
	var x=game.mx()+v.x-p.position.x
	var z=game.mz()+v.z-p.position.z
	return Vector3(v.x,game.world.field.height(x,z),v.z)
func spawn(kind,v,item={},rot=0.):
	r.serial+=1
	var key="made"+str(r.serial)
	var a={"kind":kind,"x":game.mx()+v.x-p.position.x,"z":game.mz()+v.z-p.position.z,"y":v.y,"rot":rot,"item":item,"plant":"","moist":0,"since":r.elapsed}
	if kind=="chest":a.slots=Pack.slots(18)
	r.sites[key]=a
	next_scan=0.
	return key
func refresh(key):
	if placed.has(key):
		placed[key].queue_free()
		placed.erase(key)
	next_scan=0.
func sync():
	tracked=Vector3.INF
	for key in r.sites.keys():
		var a=r.sites[key]
		var v=at(a)
		if key==r.track:tracked=v
		if v.distance_squared_to(p.position)>12544.:
			if placed.has(key):refresh(key)
			continue
		var kind=a.kind
		if kind=="drop" and not falls.is_empty() and falls.any(func(f):return key in f.drops):continue
		var item=a.item
		if kind=="drop" and a.has("timber"):
			if not placed.has(key):
				var pile=Node3D.new()
				var mesh=TreeFall.Wood.new().make("log",Pack.species(item))
				var centers=PackedVector3Array()
				for i in mini(item.n,a.timber.size()):
					var log_piece=MeshInstance3D.new()
					log_piece.mesh=mesh
					log_piece.transform=a.timber[i]
					centers.append(a.timber[i]*mesh.get_aabb().get_center())
					pile.add_child(log_piece)
				pile.set_meta("centers",centers)
				add_child(pile)
				placed[key]=pile
			placed[key].position=v
			objects[key]={"key":key,"kind":kind,"v":v,"size":1.,"site":a,"centers":placed[key].get_meta("centers")}
			continue
		var id=item.id if kind=="drop" else kind
		var growth=clampf((r.elapsed-a.since)/65.,0.,1.) if a.moist else 0.
		if not placed.has(key):
			var species=Pack.species(item if kind=="drop" else a)
			var detail=1 if a.get("planted",true) else 0
			var node=Gear.new().make(id,game.catalog,item.get("water",0),species,detail)
			node.rotation.y=a.rot
			add_child(node)
			placed[key]=node
			if kind=="drop":
				node.scale=Vector3.ONE*.78
				if id=="log":
					node.rotation.z=PI*.5
					node.get_child(0).position.y=-node.get_child(0).mesh.get_aabb().size.y*.5
					node.scale=Vector3.ONE*.94
			else:
				var b=StaticBody3D.new()
				var c=CollisionShape3D.new()
				if kind=="stump":
					var trunk=game.catalog.mesh("Trees",species,detail)
					var scale_factor=a.get("tree_scale",1.)
					node.get_child(0).scale=Vector3.ONE*scale_factor
					var cylinder=CylinderShape3D.new()
					cylinder.radius=trunk.get_meta("cut_radius")*scale_factor
					cylinder.height=trunk.get_meta("cut_rim")[0].y*scale_factor
					c.shape=cylinder
					c.position.y=cylinder.height*.5
				else:
					var box=BoxShape3D.new()
					box.size=Vector3(.99,.61,.66) if kind=="chest" else Vector3(.74,.45,.74)
					c.shape=box
					c.position.y=box.size.y*.5
				b.set_meta("key",key)
				b.add_child(c)
				node.add_child(b)
			if a.plant!="":
				var bloom=Gear.new().make(a.plant,game.catalog)
				node.add_child(bloom)
				bloom.position.y=.36
				bloom.name="Bloom"
		var node=placed[key]
		node.position=v
		if v.distance_squared_to(p.position)<1600.:
			var floor_hit=p.ray(v+Vector3.UP*.65,v-Vector3.UP*.65,2)
			if floor_hit:node.position.y=floor_hit.position.y
		if kind=="drop":
			node.position.y+={"log":.16,"flint":.034,"pebble":.024,"bucket":.085,"stone":.06,"axe":.18,"hammer":.18}.get(id,.01)
		if a.plant!="":
			node.get_node("Bloom").scale=Vector3.ONE*(.27+.85*growth if a.plant.ends_with("cutting") else .87)
			if a.plant=="mistbell orchid cutting" and growth>=1.:
				var flower=node.get_node("Bloom")
				if not flower.has_node("Pearl"):
					var glow=OmniLight3D.new()
					glow.name="Pearl"
					glow.position.y=.62
					glow.omni_range=1.65
					glow.light_color=Color("fff2ce")
					flower.add_child(glow)
				light_orchid(flower)
		if kind.ends_with("sapling"):
			grow_tree(node,Pack.species(a),clampf((r.elapsed-a.since)/220.,0.,1.))
		objects[key]={"key":key,"kind":kind,"v":node.position,"size":1.,"site":a}

func grow_tree(node,tree,age):
	var young=node.get_child(0)
	var hull=node.get_child(1).get_child(0)
	var blend=smoothstep(.22,.34,age)
	var height=young.mesh.get_aabb().end.y
	var target=height*(1.+age*4.)
	young.visible=blend<1.
	young.transparency=blend
	young.scale=Vector3.ONE*(target/height)
	if blend>0.:
		var adult=node.get_node_or_null("Crown")
		if not adult:
			adult=MeshInstance3D.new()
			adult.name="Crown"
			adult.mesh=game.catalog.mesh("Trees",tree,1)
			node.add_child(adult)
		var full=adult.mesh.get_aabb().end.y
		target=lerpf(target,full*.66,smoothstep(.28,1.,age))
		adult.scale=Vector3.ONE*(target/full)
		adult.transparency=1.-blend
	var size=lerpf(.16,.96,age)
	hull.shape.size=Vector3(size,minf(target,.85+4.25*age),size)
	hull.position.y=hull.shape.size.y*.5
func light_orchid(flower: Node3D):
	var dusk=smoothstep(.66,.735,game.sky.phase)*(1.-smoothstep(.88,.99,game.sky.phase))
	var width=flower.scale.y*(.42+.58*dusk)
	flower.scale=Vector3(width,flower.scale.y,width)
	flower.get_node("Pearl").light_energy=dusk*1.4

func update_orchid_lighting():
	for node in placed.values():
		var flower=node.get_node_or_null("Bloom")
		if flower and flower.has_node("Pearl"):light_orchid(flower)

func gather_near():
	objects.clear()
	sync()
	for chunk in game.world.active.values():
		if chunk.lod!=0:continue
		var base=chunk.node.position
		if absf(base.x-p.position.x)>39 or absf(base.z-p.position.z)>45:continue
		for ob in chunk.resources.values():
			var v=base+ob.t.origin
			if v.distance_squared_to(p.position)>144:continue
			if r.changes.has(ob.key):
				if r.changes[ob.key]>r.elapsed:continue
				r.changes.erase(ob.key)
				ob.mm.set_instance_transform(ob.index,ob.t)
				if ob.has("far_mesh"):ob.far_mesh.set_instance_transform(ob.index,ob.t)
			ob.v=v
			objects[ob.key]=ob
	for key in marks.keys():
		if not objects.has(key):
			for node in marks[key]:node.queue_free()
			marks.erase(key)
	for key in r.scars:
		if objects.has(key):restore_scars(objects[key])
func equip():
	var id=pack.held()
	var water=pack.bag[r.slot].get("water",0)
	var tree=Pack.species(pack.bag[r.slot])
	var signature=id+str(water)+":"+str(tree)
	if signature!=previous:
		p.model.tool=id
		p.model.draw_amount=1. if id!="" else 0.
		if is_instance_valid(held):held.queue_free()
		held=null
		if id!="":
			held=Gear.new().make(id,game.catalog,water,tree)
			p.model.hand.add_child(held)
			if id=="bucket":held.position.y=-.45
			elif id not in Pack.tools:held.scale=Vector3.ONE*.36
		previous=signature
	p.model.grasp=held!=null and not game.glide and not p.water
	if held:
		held.visible=p.model.grasp
		if held.surface:held.surface.rotation.x=sin(r.elapsed*4.)*.045
func mature_tree(ob):
	return ob.kind.ends_with("sapling") and r.elapsed-ob.site.since>=220.

func aim():
	target={}
	highlight.hide()
	prompt=""
	if game.glide or p.launch>0:return
	var id=pack.held()
	var best=INF
	var origin=p.position+Vector3.UP*1.07
	var forward=Vector3.FORWARD.rotated(Vector3.UP,game.cam.rotation.y)
	var hit=p.ray(origin,origin+forward*2.64)
	var straight=hit.collider.get_meta("key","") if hit else ""
	for ob in objects.values():
		if not is_instance_valid(ob.get("root",self)):continue
		var big=ob.kind in ["tree","boulder"] or mature_tree(ob)
		var v=ob.v+Vector3.UP*(.92 if big else .26)
		if ob.has("centers"):
			var reach=origin+forward*1.7
			v=ob.v+ob.centers[0]
			for offset in ob.centers:
				var center=ob.v+offset
				if center.distance_squared_to(reach)<v.distance_squared_to(reach):v=center
		var d=v-origin
		var along=forward.dot(d)
		if along<-.25 or d.length()>2.57:
			if straight!=ob.key:continue
		var screen=game.cam.unproject_position(v)/get_viewport().get_visible_rect().size
		var cost=screen.distance_to(Vector2(.5,.58))*7.+d.length()*.14+maxf(0.,1.-along)*.22
		if straight==ob.key:
			cost=.04
			v=hit.position
		elif absf(forward.cross(d).y)>1.07:continue
		if ob.has("site"):cost-=1.25 if absf(forward.cross(d).y)<.62 else .28
		if id=="axe" and ob.kind in ["tree","stump"] or id=="hammer" and ob.kind=="boulder":cost-=.55
		if cost>=best:continue
		var line=p.ray(origin,v)
		if line and line.collider.get_meta("key","")!=ob.key and line.position.distance_to(v)>.09:continue
		best=cost
		target=ob
		highlight.position=v+Vector3.UP*.065
		highlight.show()
	if not target.is_empty():
		var k=target.kind
		var site=target.get("site",{})
		prompt="Pick "+k
		if k=="drop":
			var fits=mini(site.item.n,pack.room(site.item.id,Pack.species(site.item)))
			prompt="Collect %s × %d"%[Pack.label(site.item,game.catalog),site.item.n]
			if fits<site.item.n:prompt+="   ·   %d fit"%fits
		if k=="tree":
			var variety=game.catalog.groups.Trees[target.get("variant",int(target.key.split(":")[3]))]
			prompt=("Chop "+variety.to_lower()) if id=="axe" else variety+"   ·   needs axe"
		if k=="boulder":prompt="Break rock" if id=="hammer" else "Boulder   ·   needs hammer"
		if k=="stump":prompt="Clear stump with axe"
		if k in Pack.blooms and id=="shears":prompt="Take "+k+" cutting"
		if k=="chest":prompt="Open cache   ·   X   Recover"
		if k.ends_with("sapling"):
			var species=game.catalog.groups.Trees[Pack.species(site)]
			prompt="Lift "+species+" sapling" if r.elapsed-site.since<220 else "Chop "+species+" with axe"
		if k in Pack.vessels:
			prompt="Plant bloom or cutting   ·   X   Recover"
			if site.plant!="":
				prompt=site.plant.capitalize()+("   ·   Water with bucket" if not site.moist else ("   ·   Growing" if r.elapsed-site.since<65 else "   ·   Harvest"))
				if not site.plant.ends_with("cutting"):prompt="Collect "+site.plant
		if r.damage.has(target.key):prompt+="   %d / 3"%r.damage[target.key]
	if id=="bucket" and near_water() and (target.is_empty() or target.kind not in Pack.vessels):prompt="Fill bucket   ·   Right click to pour"
	if game.nearest.distance_to(p.position)<6.:prompt="Ring bell   ·   Click to gather"
func near_water():
	if game.world.has_method("water_at"):
		var surface=game.world.water_at(game.mx(),game.mz(),1.75)
		if surface and absf(surface[0]-p.position.y)<1.5:return true
	if p.position.y>1.45:return false
	for i in 12:
		var q=ground(p.position+Vector3.FORWARD.rotated(Vector3.UP,i*TAU/12.)*1.78)
		if q.y<=.06 and not p.ray(p.position+Vector3.UP,Vector3(q.x,.09,q.z),1):return true
	return false
func placement():
	if not ghost:return
	var id=pack.held()
	if id not in Pack.sites or game.glide or p.launch>0.:
		cancel()
		return
	var tree=Pack.species(pack.bag[r.slot])
	if is_instance_valid(preview) and (preview.item!=id or preview.get_meta("tree")!=tree):
		preview.queue_free()
		preview=null
	if not is_instance_valid(preview):
		preview=Gear.new().make(id,game.catalog,0,tree)
		preview.set_meta("tree",tree)
		add_child(preview)
	var v=ground(p.position+Vector3.FORWARD.rotated(Vector3.UP,game.cam.rotation.y)*1.97)
	preview.position=v
	preview.rotation.y=rotation_step*PI*.25
	var x=v.x-p.position.x+game.mx()
	var z=v.z-p.position.z+game.mz()
	valid=""
	if v.y<.12:valid="Choose dry ground"
	if game.world.field.path(x,z)>.56:valid="Keep the path clear"
	if not game.grounded or absf(v.y-p.position.y)>1.:valid="Stand closer to the site"
	for i in 8:
		var q=ground(v+Vector3.RIGHT.rotated(Vector3.UP,i*PI*.25)*.48)
		if absf(q.y-v.y)>.152 or q.y<.05:valid="Find a gentler slope"
		if p.ray(q+Vector3.UP*1.25,q-Vector3.UP*.04,1):valid="Site occupied"
	for a in r.sites.values():
		if v.distance_to(at(a))<1.12:valid="Site occupied"
	if p.ray(p.position+Vector3.UP,v+Vector3.UP*.39,1):valid="Site blocked"
	prompt="Place   ·   R rotate   ·   Esc cancel" if valid=="" else valid
	for child in preview.get_children():
		child.transparency=.33
		if child.material_override:child.material_override.albedo_color=Color("7dffcc" if valid=="" else "f05546")
func cancel():
	ghost=false
	if is_instance_valid(preview):preview.queue_free()
	preview=null
func select(i):
	cancel()
	r.slot=posmod(i,9)
	equip()
func start(verb):
	if p.action>0. or game.glide or p.launch>0 or timer>0:return
	aim()
	var id=pack.held()
	if ghost:
		placement()
		if not ghost or valid!="":return
		verb="place"
	elif verb=="alt" and id in Pack.sites:
		ghost=true
		placement()
		return
	elif verb=="context" and p.position.distance_to(game.nearest)<6.:
		game.ring()
		return
	elif id in Pack.dyes:
		r.tint=Pack.dyes[id]
		p.model.mat.set_shader_parameter("trim",Color(r.tint))
		pack.consume()
		return
	elif id=="bucket" and verb=="alt":verb="pour"
	elif id=="bucket" and near_water() and (target.is_empty() or target.kind not in Pack.vessels):verb="fill"
	elif target.is_empty():return
	var tall=not target.is_empty() and (target.kind in ["tree","boulder"] or mature_tree(target))
	p.model.gather_low=float(not tall or verb in ["fill","place","pour"])
	waiting={"key":target.get("key",""),"id":id,"verb":verb,"origin":p.position}
	p.action=.55
	timer=.28
func rebase(delta):
	for fall in falls:fall.position-=delta
	for list in marks.values():
		for node in list:node.position-=delta
	next_scan=0.
func tick(dt):
	next_scan-=dt
	if next_scan<=0. or last_pos.distance_to(p.position)>1.:
		gather_near()
		next_scan=.24
		last_pos=p.position
	equip()
	aim()
	placement()
	if timer>0:
		timer-=dt
		if timer<=0 and not game.glide and p.launch<=0 and pack.held()==waiting.id and p.position.distance_to(waiting.origin)<.86:
			if waiting.verb in ["place","pour","fill"] or target.get("key","")==waiting.key:
				apply(waiting.verb)
				next_scan=0.
				equip()
				game.save()
	for i in range(falls.size()-1,-1,-1):
		if falls[i].advance(dt):
			falls[i].queue_free()
			falls.remove_at(i)
			next_scan=0.
func burst(v,c):
	var b=CPUParticles3D.new()
	b.mesh=BoxMesh.new()
	b.mesh.size=Vector3(.044,.017,.067)
	b.mesh.material=StandardMaterial3D.new()
	b.mesh.material.albedo_color=Color(c)
	b.one_shot=true
	b.amount=28
	b.explosiveness=.94
	b.lifetime=.67
	b.spread=62
	b.initial_velocity_min=1.
	b.initial_velocity_max=2.6
	b.position=v
	add_child(b)
	b.finished.connect(b.queue_free)
func apply(verb):
	var id=pack.held()
	var slot=pack.bag[r.slot]
	if verb=="place":
		if ghost and id in Pack.sites and valid=="":
			var placed_key=spawn(id,preview.position,{},preview.rotation.y)
			if id.ends_with("sapling"):r.sites[placed_key].tree=Pack.species(slot)
			pack.consume()
			cancel()
			game.music.play("grit",.74,.66)
		return
	if verb=="fill" or verb=="pour":
		if id!="bucket":return
		if verb=="fill" and near_water():slot.water=4
		elif verb=="pour" and slot.water:slot.water-=1
		else:return
		game.music.play("wade",.71,1.23)
		ripple(p.position+Vector3.FORWARD.rotated(Vector3.UP,game.cam.rotation.y)*.97,.98)
		burst(p.position+Vector3.UP*.55,"36cadb")
		game.ui.say("Water   %d / 4"%slot.water,1.5)
		return
	if target.is_empty():return
	var o=target
	var k=o.kind
	var key=o.key
	var a=o.get("site",{})
	if k=="chest" and verb!="lift":
		p.action=0.
		pack.chest=a.slots
		pack.status="Cache "+key.trim_prefix("made")
		game.ui.page("pack")
		return
	if k in Pack.vessels and verb!="lift":
		if a.plant=="":
			if id in Pack.blooms or id.ends_with(" cutting"):
				a.plant=id
				pack.consume()
			else:return
		elif id=="bucket" and not a.moist and slot.water and a.plant.ends_with(" cutting"):
			slot.water-=1
			a.moist=1
			a.since=r.elapsed
			game.music.play("wade",.72,1.)
		elif not a.plant.ends_with(" cutting") or a.moist and r.elapsed-a.since>=65:
			var crop=pack.stack(a.plant.trim_suffix(" cutting"),3 if a.moist else 1)
			if pack.add(crop,pack.bag.duplicate(true)):
				game.ui.say("Free space first")
				return
			pack.add(crop)
			a.plant=""
			a.moist=0
		else:return
		refresh(key)
		game.music.play("lyre",.67,1.29)
		return
	if k=="chest" and a.slots.any(func(i):return not i.is_empty()) or k in Pack.vessels and a.plant!="":
		game.ui.say("Empty it first")
		return
	var mature=mature_tree(o)
	if k in ["tree","boulder","stump"] or mature:
		if id!=("hammer" if k=="boulder" else "axe"):return
		r.damage[key]=r.damage.get(key,0)+1
		game.music.play("grit",1.,.63)
		burst(highlight.position,"fbc47b" if id=="axe" else "939ba1")
		if r.damage[key]<3 and k!="stump":
			scar(o)
			return
		r.scars.erase(key)
		r.damage.erase(key)
		for node in marks.get(key,[]):node.queue_free()
		marks.erase(key)
		if k=="tree" or mature:
			var stump=ground(o.v)
			var tree=Pack.species(a) if mature else o.variant
			var crown=placed[key].get_node("Crown") if mature else null
			var mesh=crown.mesh if mature else o.mm.mesh
			var yaw=a.rot if mature else o.t.basis.get_euler().y
			var size=crown.scale.x if mature else o.size
			var stump_key=spawn("stump",stump,{},yaw)
			r.sites[stump_key].merge({"tree":tree,"tree_scale":size,"planted":mature})
			var clearance=mesh.get_meta("cut_radius")*size*1.81+.38
			var toward=stump.direction_to(p.position).slide(Vector3.UP).normalized()
			if toward.is_zero_approx():toward=Vector3.FORWARD
			var fall=TreeFall.new()
			add_child(fall)
			falls.append(fall)
			fall.position=o.v
			var body=placed[key].get_child(1) if mature else o.body
			fall.begin(game,mesh,tree,yaw,size,body)
			var stack=ground(o.v+fall.resting_logs[0].origin)
			var logs=spawn("drop",stack,pack.stack("log",5,0,tree))
			# Store the settled pieces relative to their shared pickup for saves and origin shifts.
			r.sites[logs].timber=fall.resting_logs.map(func(pose):return pose.translated(o.v-stack))
			var across=toward.rotated(Vector3.UP,PI*.5)
			var seed=spawn("drop",ground(stump+across*maxf(1.11,clearance)),pack.stack(Pack.sapling(tree),1,0,tree))
			fall.drops=[logs,seed]
		elif k=="boulder":spawn("drop",ground(p.position.lerp(o.v,.45)),pack.stack("stone",6))
	elif k=="drop":
		var left=pack.add(a.item)
		if left:
			a.item.n=left
			if a.has("timber"):refresh(key)
			game.ui.say("Pack full   ·   %d left"%left)
			return
	else:
		var item=k
		if k in Pack.blooms and id=="shears":item+=" cutting"
		var q=pack.stack(item,3 if k=="reeds" else 1,0,Pack.species(a))
		if pack.add(q,pack.bag.duplicate(true)):
			game.ui.say("Pack full")
			return
		pack.add(q)
		game.ui.say("+ %d   %s"%[q.n,item],1.16)
		burst(o.v+Vector3.UP*.23,"d4df65")
	if o.has("site"):
		if key==r.track:r.track=""
		r.sites.erase(key)
		refresh(key)
	else:
		o.mm.set_instance_transform(o.index,Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),o.t.origin))
		if o.has("far_mesh"):o.far_mesh.set_instance_transform(o.index,Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),o.t.origin))
		if is_instance_valid(o.body):o.body.queue_free()
		r.changes[key]=INF if k in ["tree","boulder"] else r.elapsed+360.
	objects.erase(key)
	if k!="tree" and not mature:game.music.play("lyre",.49,1.65)

func drop(i):
	if i<0 or i>=36 or pack.bag[i].is_empty() or game.glide:return
	var v=ground(p.position+Vector3.FORWARD.rotated(Vector3.UP,game.cam.rotation.y)*1.25)
	if v.y<-.25 or absf(v.y-p.position.y)>.77 or p.ray(p.position+Vector3.UP,v+Vector3.UP*.26,1):
		pack.status="Choose open, dry ground"
		return
	spawn("drop",v,pack.bag[i])
	pack.bag[i]={}
	pack.selected=-1
func _exit_tree():
	if is_instance_valid(held):held.queue_free()
func ripple(pos,radius):
	var circle=Gear.new()
	add_child(circle)
	circle.position=pos
	circle.position.y=maxf(.049,circle.position.y+.19)
	var rim=circle.loop(Vector3.ZERO,.72,.014,"fdf3c8")
	var mat=rim.material_override
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color.a=.51
	var move=circle.create_tween()
	circle.scale=Vector3.ONE*.21
	move.tween_property(circle,"scale",Vector3.ONE*radius,.61).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	move.parallel().tween_property(mat,"albedo_color:a",0.,.61)
	move.tween_callback(circle.queue_free)

# Project a tapered notch or a forked fissure onto the actual hit triangles.
# Store local points, so the mark survives a save, cell eviction or origin shift.
func scar(o):
	var origin=p.position+Vector3.UP*1.07
	var hit=p.ray(origin,highlight.position-Vector3.UP*.065+(highlight.position-origin).normalized()*.3,1)
	if not hit or hit.collider.get_meta("key","")!=o.key:
		hit=p.ray(origin,o.v+Vector3.UP*.37,1)
	if not hit or hit.collider.get_meta("key","")!=o.key:return
	var normal=hit.normal
	var side=normal.cross(Vector3.UP)
	if side.length()<.1:side=normal.cross(Vector3.RIGHT)
	side=side.normalized()
	var up=side.cross(normal)
	var points=PackedVector3Array()
	var mine=o.kind=="boulder"
	for k in (4 if mine else 2):
		var angle=k*1.57+.47*r.damage[o.key] if mine else k*PI+.12
		var tangent=side*cos(angle)+up*sin(angle)
		var crosswise=normal.cross(tangent)
		var last=hit.position-o.v+normal*.009+up*.055*(r.damage[o.key]-1)
		for j in range(1,7):
			var goal=last+o.v+tangent*(.063 if mine else .051)
			if mine:goal+=crosswise*.044*sin(j*7.49+k*4.)
			var ray=p.ray(goal+normal*.19,goal-normal*.27,1)
			if not ray or ray.collider.get_meta("key","")!=o.key:break
			var a=ray.position-o.v+ray.normal*.009
			if a.distance_to(last)>.135:break
			var span=crosswise*(.014 if mine else .03)
			var dx=span*(7.-j)/6.
			var dy=span*(6.15-j)/6.
			points.append_array(PackedVector3Array([last-dx,last+dx,a-dy,a-dy,last+dx,a+dy]))
			last=a
	if points.size():
		if not r.scars.has(o.key):r.scars[o.key]=[]
		r.scars[o.key].append(points)
		restore_scars(o)
func restore_scars(o):
	if not marks.has(o.key):marks[o.key]=[]
	var strokes=r.scars[o.key]
	for i in range(marks[o.key].size(),strokes.size()):
		var mark=MeshInstance3D.new()
		var mesh=ImmediateMesh.new()
		var mat=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("273146" if o.kind=="boulder" else "f0a45d")
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
		for v in strokes[i]:mesh.surface_add_vertex(v)
		mesh.surface_end()
		mark.mesh=mesh
		mark.cast_shadow=0
		mark.position=o.v
		add_child(mark)
		marks[o.key].append(mark)
