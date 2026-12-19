extends Node3D

const Wood = preload("../canopy/wood.gd")
const STRIKE := .2
const BREAK := .7
const BOUNCE := .4
const HARVEST := .8
const UP := Vector3.UP
const STEP := 1./120.
const GRAVITY := 9.81

var game
var drops: Array
var trunk := MeshInstance3D.new()
var canopy: ShaderMaterial
var leaf_cutoff: float
var collision := StaticBody3D.new()
var wood: int
var rest: Basis
var axis: Vector3
var hinge: Vector3
var contact: Vector3
var crown_contact: Vector3
var brush_at := INF
var ground_normal := UP
var log_space := INF
var slip := Vector3.ZERO
var limit: float
var height: float
var radius: float
var time := 0.
var impact_at: float
var angles := PackedFloat32Array()
var rebound: float
var resting_logs: Array[Transform3D] = []
var pieces: Array[MeshInstance3D] = []

func begin(owner_game, mesh: Mesh, tree: int, yaw: float, size: float, body):
	game = owner_game
	wood = tree
	height = mesh.get_aabb().end.y*size
	radius = mesh.get_meta("cut_radius")*size
	var cut: float = mesh.get_meta("cut_rim")[0].y
	rest = Basis(UP,yaw).scaled(Vector3.ONE*size)
	trunk.mesh = mesh
	trunk.basis = rest
	add_child(trunk)
	trunk.set_instance_shader_parameter("felled_cut",Vector2(cut,radius/size))
	if mesh.get_surface_count()>1:
		canopy = mesh.surface_get_material(1).duplicate()
		leaf_cutoff = canopy.get_shader_parameter("cutoff")
		trunk.set_surface_override_material(1,canopy)
	var away: Vector3 = (position-game.pilot.position).slide(UP).normalized()
	if away.is_zero_approx(): away = Vector3.FORWARD
	var wind: Vector2 = game.sky.wind.limit_length(2.)
	var direction := (away+Vector3(wind.x,0,wind.y)*.115).normalized()
	axis = UP.cross(direction)
	hinge = UP*cut*size+direction*radius
	plan_landing(direction,body)
	plan_logs(direction)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius/size*.77
	cylinder.height = height/size*.58
	shape.shape = cylinder
	shape.position.y = cut+cylinder.height*.5
	collision.add_child(shape)
	trunk.add_child(collision)
	scatter(UP*cut*size,"chips")

func plan_landing(direction: Vector3, body):
	var query := PhysicsRayQueryParameters3D.new()
	var exclude: Array[RID] = [game.pilot.get_rid()]
	if is_instance_valid(body): exclude.append(body.get_rid())
	query.exclude = exclude
	var space := get_world_3d().direct_space_state
	var reach := height*.72
	var flat := PI*.48
	# Project the upper canopy onto the actual fall plane.
	for cluster in trunk.mesh.get_meta("fall_crown",PackedVector4Array()):
		var center := rest*Vector3(cluster.x,cluster.y,cluster.z)-hinge
		var offset := Vector2(center.dot(direction),center.y)
		var spread := asin(clampf(cluster.w*rest.y.length()/offset.length(),0.,1.))
		var angle := offset.angle()-spread
		if angle<flat:
			flat = angle
			reach = offset.length()*cos(spread)
	var tip := hinge+direction*reach
	query.collision_mask = 2
	query.from = position+tip+UP*height
	query.to = position+tip-UP*height
	var ground := space.intersect_ray(query)
	crown_contact = ground.position-position if ground else tip
	var slope := atan2(crown_contact.y-hinge.y,reach)
	ground_normal = UP.rotated(axis,-atan2(crown_contact.y,reach+radius))
	var brush := maxf(.12,flat-slope)
	# The leafy crown yields. Only the trunk and solid obstacles arrest the swing.
	limit = clampf(PI*.5-slope,.12,PI*.64)
	contact = crown_contact
	query.collision_mask = 3
	var clear := 0.
	for i in range(1,25):
		var angle := limit*i/24.
		var hit := stem_hit(space,query,direction,angle)
		if hit.is_empty():
			clear = angle
			continue
		for refinement in 6:
			var mid := (clear+angle)*.5
			var closer := stem_hit(space,query,direction,mid)
			if closer.is_empty(): clear = mid
			else:
				angle = mid
				hit = closer
		limit = clear
		contact = hit.position-position
		if hit.collider.collision_layer & 1:
			log_space = maxf(0.,contact.dot(direction)-radius)
		break
	if limit>1.1:
		# As the last fibres part, the butt slips off the lip of the stump.
		var base := direction*(radius+.16)
		query.collision_mask = 2
		query.from = position+base+UP*2.
		query.to = position+base-UP*2.
		var floor_hit := space.intersect_ray(query)
		if floor_hit:
			var gap := clampf(position.y+hinge.y-floor_hit.position.y,0.,.65)
			slip = direction*.16-UP*gap
			limit -= atan2(gap,maxf(1.,contact.dot(direction)))
	plan_swing(brush)

func stem_hit(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, direction: Vector3, angle: float) -> Dictionary:
	var turn := Basis(axis,angle)
	query.from = position+hinge+turn*UP*.18
	query.to = position+hinge+turn*(UP*height*.78-direction*radius*.62)
	return space.intersect_ray(query)

func plan_swing(brush: float):
	# Integrate the torque on a hinged stem once, at a fixed step independent of frame rate.
	var angle := minf(.088,limit*.18)
	var speed := 2.*angle/(BREAK-STRIKE)
	var length := maxf(height*.79,1.)
	angles.append(angle)
	while angle<limit:
		var drag := .06
		if canopy and angle>=brush:
			if is_inf(brush_at): brush_at = BREAK+(angles.size()-1)*STEP
			drag = 1.55
		speed += (1.5*GRAVITY*sin(angle)/length-drag*speed)*STEP
		angle = minf(limit,angle+speed*STEP)
		angles.append(angle)
	impact_at = BREAK+(angles.size()-1)*STEP
	rebound = minf(limit*.06,speed*.029)

func plan_logs(direction: Vector3):
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 2
	var mesh := Wood.new().make("log",wood)
	var bounds := mesh.get_aabb()
	var width := clampf(radius*.68,.18,.36)
	var length := clampf(height*.092,.76,1.12)
	var across := log_space<length*5.
	var lateral := direction.cross(UP)
	var spacing := width*2.4
	# Keep all five cuts together when a wall limits the available ground.
	for i in 5:
		var side: float = [.08,-.27,.12,.38,-.08][i]
		var along := length*(.71+i)
		if across:
			along = minf(log_space*.5,length*.65)
			side = (i-2)*spacing
		var center := direction*(radius+along)+lateral*side
		query.from = position+center+UP*height
		query.to = position+center-UP*height
		var hit := space.intersect_ray(query)
		var normal: Vector3 = hit.normal if hit else UP
		if hit: center.y = hit.position.y-position.y
		var forward := direction.rotated(UP,[.08,-.17,.04,.14,-.13][i]).slide(normal).normalized()
		if across and log_space<length:
			forward = lateral.slide(normal).normalized()
		var roll := Basis(Vector3.UP,i*1.74)
		var scale_by := Vector3(2.*width/bounds.size.x,length*.91/bounds.size.y,2.*width/bounds.size.x)
		var basis_end := Basis(forward.cross(normal),forward,normal)*roll*Basis.from_scale(scale_by)
		resting_logs.append(Transform3D(basis_end,center+UP*(width/maxf(.65,normal.y))-basis_end*bounds.get_center()))
		width *= .94

func advance(dt: float) -> bool:
	var last := time
	time += dt
	if last<STRIKE and time>=STRIKE:
		game.music.play("creak",.95,1.,position+hinge)
	if last<BREAK and time>=BREAK:
		scatter(hinge,"chips")
		scatter(UP*height*.66,"leaves")
	if last<brush_at and time>=brush_at:
		game.music.play("brush",.56,clampf(1.12-height*.012,.88,1.08),position+crown_contact)
		scatter(crown_contact+UP*.7,"leaves")
	var landed := time-impact_at
	var angle := 0.
	if time<STRIKE:
		if not game.prefs.still: angle = .014*sin(TAU*time/STRIKE)*(1.-time/STRIKE)
	elif time<BREAK:
		angle = angles[0]*pow((time-STRIKE)/(BREAK-STRIKE),2.)
	elif landed<0.:
		var index := (time-BREAK)/STEP
		var frame := mini(int(index),angles.size()-2)
		angle = lerpf(angles[frame],angles[frame+1],index-frame)
	else:
		if last<impact_at:
			game.music.play("thud",1.25,clampf(1.28-height*.028,.74,1.13),position+contact)
			scatter(contact,"dust")
			scatter(hinge.lerp(contact,.32),"dust")
		var t := minf(landed/BOUNCE,1.)
		angle = limit
		if not game.prefs.still: angle -= rebound*absf(sin(TAU*t))*exp(-3.6*t)
		if canopy:
			canopy.set_shader_parameter("cutoff",lerpf(leaf_cutoff,1.01,smoothstep(.16,.56,landed)))
	var turn := Basis(axis,angle)
	var release := smoothstep(-.16,.17,landed)
	trunk.transform = Transform3D(turn*rest,hinge-turn*hinge+slip*release)
	if time>=brush_at:
		var normal := trunk.basis.orthonormalized().transposed()*ground_normal
		var offset := (trunk.position-crown_contact).dot(ground_normal)/rest.y.length()
		trunk.set_instance_shader_parameter("landing_plane",Vector4(normal.x,normal.y,normal.z,offset))
	if landed>=BOUNCE: split_logs(clampf((landed-BOUNCE)/HARVEST,0.,1.))
	return landed>=BOUNCE+HARVEST

func shake(viewer: Vector3) -> Vector3:
	var t := (time-impact_at)/BOUNCE
	if game.prefs.still or t<=0. or t>=1.: return Vector3.ZERO
	var distance := minf(viewer.distance_to(position),viewer.distance_to(position+contact))
	var strength := (1.-smoothstep(2.,24.,distance))*minf(.047,height*.0035)
	return UP*strength*sin(TAU*3.*t)*(1.-t)*(1.-t)

func split_logs(t: float):
	if pieces.is_empty():
		collision.collision_layer = 0
		var log_mesh := Wood.new().make("log",wood)
		for i in 5:
			var piece := MeshInstance3D.new()
			piece.mesh = log_mesh
			add_child(piece)
			pieces.append(piece)
	trunk.transparency = smoothstep(.05,.54,t)
	trunk.visible = t<.54
	for i in pieces.size():
		var piece := pieces[i]
		var pose := resting_logs[i]
		var local_center := piece.mesh.get_aabb().get_center()
		var center := pose*local_center
		var elapsed := maxf(0.,t*HARVEST-.035*i)
		var drop := minf(.24,radius*.31)
		var flight := sqrt(2.*drop/GRAVITY)
		var after := elapsed-flight
		var lift := maxf(0.,drop-.5*GRAVITY*elapsed*elapsed)
		if after>0. and not game.prefs.still:
			lift = maxf(0.,after*(.21*GRAVITY*flight-.5*GRAVITY*after))
		var roll := (1.-smoothstep(.0,.54,elapsed))*clampf(center.dot(axis),-.23,.23)
		var roll_axis := pose.basis.y.normalized()
		var roll_radius := pose.basis.x.length()*piece.mesh.get_aabb().size.x*.5
		piece.basis = Basis(roll_axis,roll/roll_radius)*pose.basis
		piece.position = center+UP*lift-axis*roll-piece.basis*local_center
		piece.transparency = 1.-smoothstep(.0,.15,elapsed)

func scatter(at: Vector3, kind: String):
	var leaves := kind=="leaves"
	if leaves and not canopy: return
	var dust := kind=="dust"
	var fx := CPUParticles3D.new()
	fx.emitting = false
	fx.one_shot = true
	fx.local_coords = true
	fx.position = at
	fx.amount = 14 if game.sky.quality<2 else (36 if leaves else 22)
	fx.explosiveness = .84
	fx.lifetime = 1.17 if leaves else .69
	fx.direction = UP
	fx.spread = 85. if leaves else 63.
	fx.initial_velocity_min = 1.1
	fx.initial_velocity_max = 3.8 if not dust else 1.9
	fx.angular_velocity_min = -380.
	fx.angular_velocity_max = 380.
	fx.scale_amount_min = .45
	fx.scale_amount_max = 1.35
	fx.gravity = Vector3.DOWN*(2.2 if dust else (4.2 if leaves else 10.))
	if leaves or dust:
		fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fx.emission_sphere_radius = 1.35 if leaves else .36
		fx.gravity += Vector3(game.sky.wind.x,0,game.sky.wind.y)*2.
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	if dust:
		var puff := SphereMesh.new()
		puff.radius = .24
		puff.height = .38
		puff.radial_segments = 6
		puff.rings = 3
		fx.mesh = puff
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color("d8ad76")
		fx.color_ramp = Gradient.new()
		fx.color_ramp.colors = PackedColorArray([Color(1,1,1,.35),Color(1,1,1,0)])
	else:
		var shard := PrismMesh.new()
		shard.size = Vector3(.12,.034,.21) if leaves else Vector3(.045,.027,.14)
		fx.mesh = shard
		mat.albedo_color = Color(Wood.traits[wood][2 if leaves else 1])
	fx.mesh.material = mat
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	fx.emitting = true
