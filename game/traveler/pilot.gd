extends CharacterBody3D
var game
var model=preload("sola.gd").new()
var first=true
var distance=3.65
var boom=3.65
var launch=0.
var landing=false
var airborne=0.
var water=false
var impact=0.
var action=0.
var recover=0.
var height=1.35
var look=0.
var airspeed=0.
var camera_lift=0.
var abort=0.
var grounded=false
var surface_distance=0.
var wing_target=0.
func _ready():
	var hull=CollisionShape3D.new()
	hull.shape=CapsuleShape3D.new()
	hull.shape.height=1.74
	hull.shape.radius=.282
	hull.position.y=.87
	add_child(hull)
	add_child(model)
	collision_mask=3
	floor_snap_length=.29
	floor_max_angle=.94
	floor_constant_speed=true
	max_slides=7
	safe_margin=.004
	floor_stop_on_slope=true
func reset(p,yaw):
	position=p
	surface_distance=0.
	velocity=Vector3.ZERO
	model.rotation.y=yaw+PI
	landing=false
	water=false
	launch=0.
	airborne=0.
	impact=0.
	game.glide=false
	model.spread=0.
	model.lean=0.
	model.air=0.
	action=0.
	recover=0.
	boom=distance
	grounded=false
	abort=0.
	camera_lift=0.
func ray(a,b,mask=3):
	var query=PhysicsRayQueryParameters3D.create(a,b,mask,[get_rid()])
	query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query)
func clear_wings():
	var p=position+Vector3.UP*1.4
	for d in [Vector3.UP*1.85,model.basis.x*1.78,-model.basis.x*1.78]:
		if ray(p,p+d+Vector3.UP*.35):return false
	return true
func flight():
	if launch>0.:
		launch=0.
		return
	if game.glide:
		landing=not landing
		if not landing:abort=.78
		game.ui.say("Landing   ·   F to resume" if landing else "Gliding",1.4)
		return
	if not clear_wings():
		game.ui.say("Move clear of the branches or stone",2.)
		return
	landing=false
	game.music.play("halo",.32,1.75)
	if grounded or water:
		launch=.39
		model.stroke=-.18
	else:
		game.glide=true
		airborne=.5
func jump():
	if grounded and not game.glide and not water and launch<=0:
		velocity.y=6.5
		grounded=false
func approach(dt):
	var m=model
	var turn=game.cam.rotation.y
	var forward=Vector3.FORWARD.rotated(Vector3.UP,turn)
	var dir=Vector3(game.key(KEY_D)-game.key(KEY_A),0,game.key(KEY_S)-game.key(KEY_W)).normalized().rotated(Vector3.UP,turn)
	var speed=Vector2(get_real_velocity().x,get_real_velocity().z).length()
	var height_ray=ray(position+Vector3.UP*.28,position-Vector3.UP*28.)
	var y=maxf(-.95,height_ray.position.y if height_ray else -100.)
	# Rain hits the water surface, above the swimming height used for landing.
	surface_distance=maxf(0.,position.y-maxf(0.,y))
	var gap=position.y-y
	var safe=not height_ray or height_ray.normal.y>.61 or y<=-.94
	var close=1.-smoothstep(.08,3.95,gap)
	var horizontal=Vector3(velocity.x,0,velocity.z)
	var running=game.key(KEY_SHIFT)
	var goal=dir*(2.6+running*4.2)
	var force=25.
	var flap=0.
	var steer=0.
	var room=true
	var push=false
	impact=move_toward(impact,0.,dt*3.1)
	action=move_toward(action,0.,dt)
	recover=move_toward(recover,0.,dt)
	if launch>0.:
		launch=maxf(0,launch-dt)
		if launch==0.:
			if not clear_wings():
				game.ui.say("No room to lift")
			else:
				game.glide=true
				velocity.y=7.65
				airborne=0.
				grounded=false
				water=false
				push=true
				m.stroke=PI*.54
				game.work.ripple(position,1.9)
	if game.glide:
		airborne+=dt
		var climb=game.key(KEY_E)
		var dive=game.key(KEY_Q)
		var brake=close if landing or dive>0 else 0.
		room=clear_wings()
		if not room:brake=maxf(.74,brake)
		if dir==Vector3.ZERO:dir=forward
		var angle=wrapf(atan2(dir.x,dir.z)-m.rotation.y,-PI,PI)
		steer=clampf(-angle,-.85,.85)
		var target_speed=12.+running*9.-climb*2.6+dive*4.-game.cam.rotation.x*3.
		goal=dir*lerpf(target_speed,1.6 if landing else 4.,brake)
		if landing:goal*=.73
		var pilot_y=-.77+climb*8.4-dive*7.+clampf(game.cam.rotation.x*5.,-5.,4.)
		if not landing:
			for a in game.record.bells:
				var flat=Vector2(game.mx()-a[0],game.mz()-a[1]).length()
				var above=position.y-game.world.field.height(a[0],a[1]) if flat<7 else 99.
				if flat<6. and above<23.:
					pilot_y+=5.7*(1.-smoothstep(1.6,6.,flat))
		if landing:pilot_y=-lerpf(7.6,1.09,close)
		if not safe and gap<2.:pilot_y=3.4
		var ceiling=252.
		if game.sky.mountains:ceiling+=maxf(0.,game.world.field.height(game.mx(),game.mz()))
		if position.y>ceiling:pilot_y=-3.
		if abort>0.:
			abort-=dt
			pilot_y=maxf(5.,pilot_y)
			climb=1.
		flap=maxf(climb,1.-smoothstep(.45,1.48,airborne))
		if airborne>.27:
			velocity.y=move_toward(velocity.y,pilot_y,dt*(12.+brake*15.+17.*float(abort>0)))
		force=19.+brake*19.
		if gap<.13 and velocity.y<=0. and y<=-.94:water=true
	else:
		if water:
			goal=dir*2.85
			velocity.y=clampf((-.95-position.y)*8.,-2.,3.)
		else:
			velocity.y=maxf(-36.,velocity.y-19.6*dt)
			if not grounded:force=8.
		if recover>0.:force=13.
	horizontal=horizontal.move_toward(goal,force*dt)
	velocity.x=horizontal.x
	velocity.z=horizontal.z
	var before=velocity.y
	if not game.benchmark:
		var k=game.world.anchor+Vector2i(roundi((position.x+velocity.x*dt)/48.),roundi((position.z+velocity.z*dt)/48.))
		if not game.world.active.has(k) or game.world.active[k].lod>0:return
	move_and_slide()
	if "trace" in game.args and Engine.get_physics_frames()%10==0:print("trace ",position," ",velocity," ",is_on_floor()," ",height_ray.get("normal")," ",height_ray.get("position"))
	if game.benchmark:
		position.x=clampf(position.x,-29.,29.)
		position.z=clampf(position.z,-37.,23.)
	else:
		var delta=game.world.rebase(position)
		if delta!=Vector3.ZERO:
			position-=delta
			game.cam.position-=delta
			game.bird_center-=delta
			if game.storm.flash_left>0.:game.storm.bolt.position-=delta
			game.catalog.sources.Stone.meadow.set_shader_parameter("origin_offset",Vector2(game.world.anchor)*48.)
			game.work.rebase(delta)
			game.marker_dirty=true
			game.world.tick(position,velocity)
	if position.y<=-.95 and before<=0.:
		position.y=-.95
		water=true
		velocity.y=0
	elif is_on_floor() or position.y>-.87:water=false
	var contact=(is_on_floor() or water) and before<=0.
	if contact and (not grounded or game.glide):
		impact=clampf(-before*.075+.41*float(game.glide),.13,.95)
		if game.glide:
			recover=.58
			game.work.ripple(position,1.22)
			game.music.play("wade" if water else "grass",.55,.74)
			game.glide=false
			landing=false
	grounded=contact
	var desired=turn+PI if first or action>0 else (atan2(horizontal.x,horizontal.z) if horizontal.length()>.28 else m.rotation.y)
	m.rotation.y=lerp_angle(m.rotation.y,desired,1.-exp(-dt*(17. if not game.glide else 6.)))
	var anticipating=sin(PI*launch/.39)
	m.brace=lerpf(m.brace,impact+.74*anticipating+(.37+.39*m.gather_low)*sin(action*PI/.55),1.-exp(-dt*17.))
	m.draw_amount=move_toward(m.draw_amount,0.,dt*4.6)
	var heavy=m.tool in ["axe","hammer"] and m.gather_low==0.
	m.windup=sin(clampf((.55-action)/.225,0.,1.)*PI) if heavy else 0.
	m.use=smoothstep(0.,.25,action)*(1.-smoothstep(.27,.46,action)) if heavy else sin(action*PI/.55)
	m.swim=move_toward(m.swim,float(water),dt*3.)
	m.air=move_toward(m.air,float(not contact or water),dt*4.)
	m.power=move_toward(m.power,flap if game.glide else float(launch>0),dt*4.)
	m.bank=lerpf(m.bank,steer*.72,1.-exp(-dt*4.))
	m.tilt=game.cam.rotation.x
	m.lean=move_toward(m.lean,(1.-close*.91) if game.glide else 0.,dt*2.4)
	wing_target=(1. if room else .43) if game.glide else (.92 if launch>0. else recover*1.55)
	m.spread=move_toward(m.spread,wing_target,dt*(2.65 if wing_target>m.spread else 1.39))
	for i in 2:
		var p=position+m.basis*Vector3((2*i-1)*.111,0,m.contact_offset(i).x)
		var foot=ray(p+Vector3.UP*.42,p-Vector3.UP*.45)
		m.feet[i]=lerpf(m.feet[i],clampf(foot.position.y-position.y,-.23,.24) if contact and foot else 0.,minf(1.,dt*22.))
		m.slopes[i]=lerpf(m.slopes[i],clampf(foot.normal.dot(m.basis.z),-.62,.62) if contact and foot else 0.,minf(1.,dt*18.))
	m.animate(dt,speed)
	if m.step_event and grounded:
		game.music.play("wade" if position.y<.29 or (game.world.has_method("water_at") and not game.world.water_at(game.mx(),game.mz()).is_empty()) else ("grit" if game.world.field.path(game.mx(),game.mz())>.51 else "grass"),.31,randf_range(.82,1.16))
	game.grounded=contact
	game.vel=velocity
	game.catalog.sources.Stone.meadow.set_shader_parameter("traveler",Vector4(position.x,position.y,position.z,.56+minf(speed*.052,.32)+anticipating+float(push)))
func camera(dt):
	var cam=game.cam
	var spread=model.spread
	model.first=first
	var focus=position+Vector3.UP*(1.27+.29*spread)
	if first:
		cam.position=position+Vector3.UP*1.58-cam.basis.z*.14+model.basis.z*.085
	else:
		var desired=distance+spread*1.36
		var target=focus+cam.basis.z*desired
		var floor_hit=ray(target+Vector3.UP*4.,target-Vector3.UP*1.35,2)
		var raise_by=maxf(0.,floor_hit.position.y+1.07-target.y) if floor_hit else 0.
		camera_lift=lerpf(camera_lift,raise_by,1.-exp(-dt*14.))
		target.y+=maxf(raise_by-.16,camera_lift)
		var hit=ray(focus,target)
		var limit=maxf(.13,focus.distance_to(hit.position)-.22) if hit else desired
		boom=minf(limit,lerpf(boom,limit,1.-exp(-dt*5.5)))
		cam.position=focus+(target-focus)*(boom/desired)
		cam.position.y=maxf(.16,cam.position.y)
		# Keep framing on steep descents by compensating screen center.
		cam.frustum_offset=Vector2.ZERO
	cam.fov=lerpf(cam.fov,game.prefs.fov+(0. if game.prefs.still else spread*5.),1.-exp(-dt*4.))
