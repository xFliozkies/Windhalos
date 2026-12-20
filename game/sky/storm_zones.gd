extends RefCounted

# A staggered field of storm cells moves with the integrated cloud drift.
# World coordinates stay fixed when the traveler turns or the origin shifts.
const SPACING := 840.
const RADIUS := 300.
const BASE := 280.
const DRIFT_SCALE := BASE / .057
const REACH := 1130.

var phase: Vector2
var previous := Vector4.INF # last target XZ and its cell's column and row

func _init(world_seed: int):
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	phase = Vector2(rng.randf(),rng.randf())*SPACING

func offset(drift: Vector2) -> Vector2:
	return phase + drift*DRIFT_SCALE

func center(cell: Vector2i, drift: Vector2) -> Vector2:
	return offset(drift) + Vector2(cell.x + .5*(cell.y & 1),cell.y)*SPACING

func nearby(observer: Vector2, drift: Vector2, rng: RandomNumberGenerator) -> Vector2i:
	var local := (observer-offset(drift))/SPACING
	var candidates: Array[Vector2i] = []
	var row := roundi(local.y)
	for z in range(row-1,row+2):
		var column := roundi(local.x-.5*(z & 1))
		for x in range(column-1,column+2):
			var cell := Vector2i(x,z)
			if center(cell,drift).distance_to(observer) <= REACH:
				candidates.append(cell)
	return candidates[rng.randi_range(0,candidates.size()-1)]

func scatter(rng: RandomNumberGenerator, radius: float) -> Vector2:
	return Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*radius

func elevation(field, p: Vector2) -> float:
	return maxf(0.,field.height(p.x,p.y)) if field else 0.

func discharge(draw: float, drift: Vector2, observer: Vector2, field) -> Dictionary:
	# Reuse the single weather draw. Terrain sampling and branches have their
	# own stream, so changing the view or quality cannot reroll the forecast.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(draw*2147483647.)
	var cell := nearby(observer,drift,rng)
	var ground := draw < .50 or draw >= .95
	var internal := draw >= .85 and draw < .95
	var repeat := false
	var target: Vector2
	if draw >= .95 and previous.is_finite():
		var last_cell := Vector2i(int(previous.z),int(previous.w))
		var moved := center(last_cell,drift)
		var last := Vector2(previous.x,previous.y)
		if moved.distance_to(observer) <= REACH and moved.distance_to(last) < RADIUS+80.:
			cell = last_cell
			target = moved+(last+scatter(rng,32.)-moved).limit_length(RADIUS)
			repeat = true
	var core := center(cell,drift)
	if not repeat:
		target = core+scatter(rng,RADIUS if ground else RADIUS*.4)
		if ground:
			# Favor exposed points, but keep the random samples inside this cell.
			var best := elevation(field,target)
			for i in 3:
				var candidate := core+scatter(rng,RADIUS)
				var height := elevation(field,candidate)
				if height > best:
					best = height
					target = candidate
	previous = Vector4(target.x,target.y,cell.x,cell.y)
	var start := target
	var end := target
	if ground:
		start = core+(target-core)*.6+scatter(rng,RADIUS*.4)
	else:
		var half_span := Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(100.,RADIUS*.6)
		start -= half_span
		end += half_span
	var floor_y := elevation(field,end)
	var cloud_y := maxf(floor_y,maxf(elevation(field,start),elevation(field,core)))+BASE
	var top := cloud_y+rng.randf_range(-24.,38.)
	var bolt := {"seed":rng.seed,"ground":ground,
		"start":Vector3(start.x,top,start.y),
		"end":Vector3(end.x,floor_y if ground else cloud_y,end.y)}
	if internal: bolt.internal = true
	return bolt
