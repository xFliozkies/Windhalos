extends RefCounted
## Deterministic terrain-aware Highland Hamlet planner.
## Each macro-cell (576 m = 12 * 48 m) independently owns at most one village
## strictly inside its interior margin so height(), path(), and chunk population
## stay O(1), order-independent, and C1-continuous across every 48 m seam.

const VERSION = "village-1"
const CELL = 576.0
const HALF = 288.0
const CELL_MARGIN = 116.0
const MAX_RADIUS = 62.0
const MAX_CACHE = 96

# Building template catalog metadata:
# [id, half_x, half_z, pad_blend, weight, max_count, prefer_center]
const POOL = [
	[2, 3.6, 3.2, 6.2, 36, 6, false], # Highland cottage
	[3, 4.9, 3.5, 6.8, 18, 2, true],  # Gabled longhouse
	[4, 4.3, 3.4, 6.4, 16, 2, false], # Artisan workshop
	[5, 2.9, 2.9, 5.8, 12, 1, true],  # Bell watchtower
	[6, 2.6, 2.1, 4.8, 18, 2, true],  # Market canopy
	[7, 2.9, 2.2, 4.8, 20, 3, false], # Terraced garden
	[1, 2.5, 2.5, 4.6, 14, 1, true],  # Stone well
]

const FOOTPRINTS = [
	Vector2(4.3, 4.3), # 0 Bell pavilion
	Vector2(2.5, 2.5), # 1 Stone well
	Vector2(3.6, 3.2), # 2 Highland cottage
	Vector2(4.9, 3.5), # 3 Gabled longhouse
	Vector2(4.3, 3.4), # 4 Artisan workshop
	Vector2(2.9, 2.9), # 5 Bell watchtower
	Vector2(2.6, 2.1), # 6 Market canopy
	Vector2(2.9, 2.2), # 7 Terraced garden
	Vector2(0.75, 0.75), # 8 Lantern post
	Vector2(2.0, 0.65),  # 9 Stone wall
	Vector2(1.5, 0.75),  # 10 Plaza bench
	Vector2(1.06, 0.25), # 11 Field scarecrow
	Vector2(1.2, 4.8), # 12 Footbridge
	Vector2(3.0, 3.0), # 13 Lookout
	Vector2(1.2, 0.35), # 14 Field fence
	Vector2(1.2, 0.35), # 15 Broken fence
	Vector2(0.85, 0.85), # 16 Wheat sheaf
	Vector2(3.6, 3.2), # 17 Farmer cottage
	Vector2(3.6, 3.2), # 18 Fisher cottage
	Vector2(1.4, 4.2), # 19 Fishing dock
]

var _field_ref: WeakRef
var code: int
var cache = {}
var _last_ci: int = 2147483647
var _last_cj: int = 2147483647
var _last_plan: Dictionary = {}

func _init(owner_field, seed_code: int) -> void:
	_field_ref = weakref(owner_field)
	code = seed_code

func _field():
	return _field_ref.get_ref()

func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + HALF) / CELL), floori((z + HALF) / CELL))

func get_cell(ci: int, cj: int) -> Dictionary:
	if ci == _last_ci and cj == _last_cj:
		return _last_plan
	var key = Vector2i(ci, cj)
	if cache.has(key):
		_last_ci = ci
		_last_cj = cj
		_last_plan = cache[key]
		return _last_plan
	if cache.size() >= MAX_CACHE:
		cache.clear()
	var plan = _build_cell(ci, cj)
	cache[key] = plan
	_last_ci = ci
	_last_cj = cj
	_last_plan = plan
	return plan

func at(x: float, z: float) -> Dictionary:
	var ci = floori((x + HALF) / CELL)
	var cj = floori((z + HALF) / CELL)
	if ci == _last_ci and cj == _last_cj:
		return _last_plan
	return get_cell(ci, cj)

func _protected_point(x: float, z: float) -> bool:
	# Preserve Sunlake Grove, Emerald walk/spring, and highland verification checkpoints.
	if x * x + z * z < 325.0 * 325.0:
		return true
	if Vector2(x - 88.0, z + 329.0).length_squared() < 115.0 * 115.0:
		return true
	if Vector2(x - 768.0, z).length_squared() < 115.0 * 115.0:
		return true
	return false

func _site_ok(x: float, z: float) -> float:
	if _protected_point(x, z):
		return -1.0
	var f = _field()
	var cy: float = f.base_height(x, z)
	if cy < 2.6 or cy > 560.0:
		return -1.0
	var up: float = f.base_slope(x, z).y
	if up < 0.885:
		return -1.0
	var lo = cy
	var hi = cy
	for i in 8:
		var a = TAU * i / 8.0
		var h: float = f.base_height(x + sin(a) * 18.0, z + cos(a) * 18.0)
		if h < 0.9:
			return -1.0
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if hi - lo > 7.6:
		return -1.0
	var dry = 0
	var outer_spread = 0.0
	for i in 8:
		var a = TAU * (i + 0.5) / 8.0
		var h: float = f.base_height(x + sin(a) * 36.0, z + cos(a) * 36.0)
		if h > 0.85 and absf(h - cy) < 11.5:
			dry += 1
			outer_spread = maxf(outer_spread, absf(h - cy))
	if dry < 5:
		return -1.0
	return (up - 0.88) * 40.0 + float(dry) - (hi - lo) * 0.45 - outer_spread * 0.18

func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var l2 = ab.length_squared()
	if l2 < 1e-6:
		return p.distance_to(a)
	var t = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _seg_proj(p: Vector2, a: Vector2, b: Vector2) -> Vector3:
	var ab = b - a
	var l2 = ab.length_squared()
	if l2 < 1e-6:
		return Vector3(a.x, a.y, 0.0)
	var t = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	var q = a + ab * t
	return Vector3(q.x, q.y, t)

func _make_road(a: Vector2, b: Vector2, ya: float, yb: float, w: float) -> Dictionary:
	var abx = b.x - a.x
	var abz = b.y - a.y
	var l2 = abx * abx + abz * abz
	var pad = w * 0.55 + 4.2
	return {
		"a": a, "b": b, "ya": ya, "yb": yb, "w": w, "hw": w * 0.5,
		"ax": a.x, "az": a.y, "abx": abx, "abz": abz, "inv_l2": (1.0 / l2) if l2 > 1e-6 else 0.0,
		"x0": minf(a.x, b.x) - pad, "x1": maxf(a.x, b.x) + pad,
		"z0": minf(a.y, b.y) - pad, "z1": maxf(a.y, b.y) + pad
	}

func _make_entry(a: Vector2, b: Vector2, w: float) -> Dictionary:
	var abx = b.x - a.x
	var abz = b.y - a.y
	var l2 = abx * abx + abz * abz
	var pad = w * 0.5 + 2.4
	return {
		"a": a, "b": b, "w": w, "hw": w * 0.5,
		"ax": a.x, "az": a.y, "abx": abx, "abz": abz, "inv_l2": (1.0 / l2) if l2 > 1e-6 else 0.0,
		"x0": minf(a.x, b.x) - pad, "x1": maxf(a.x, b.x) + pad,
		"z0": minf(a.y, b.y) - pad, "z1": maxf(a.y, b.y) + pad
	}

func _make_pad(x: float, z: float, y: float, rx: float, rz: float, c: float, s: float, blend: float, circle: bool) -> Dictionary:
	var reach = (rx if circle else sqrt(rx * rx + rz * rz)) + blend
	return {
		"x": x, "z": z, "y": y,
		"rx": rx, "rz": rz, "cos": c, "sin": s,
		"blend": blend, "circle": circle,
		"x0": x - reach, "x1": x + reach,
		"z0": z - reach, "z1": z + reach
	}

func _build_cell(ci: int, cj: int) -> Dictionary:
	# Keep the central Sunlake Grove macro-cell completely natural.
	if ci == 0 and cj == 0:
		return {}
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([VERSION, code, ci, cj])
	var ring = maxi(absi(ci), absi(cj))
	var chance = 0.78 if ring == 1 else 0.40
	if rng.randf() > chance:
		return {}
	var base_x = float(ci) * CELL
	var base_z = float(cj) * CELL
	var span = HALF - CELL_MARGIN
	var tries = 10 if ring == 1 else 6
	var best_score = -1.0
	var vx = 0.0
	var vz = 0.0
	for t in tries:
		var ox = rng.randf_range(-span, span)
		var oz = rng.randf_range(-span, span)
		# Bias inner-ring searches gently closer to the starting valley so hamlets feel discoverable.
		if ring == 1 and t < 5:
			ox = lerpf(ox, -signf(float(ci)) * span * 0.65, 0.42)
			oz = lerpf(oz, -signf(float(cj)) * span * 0.65, 0.42)
		var cx = base_x + ox
		var cz = base_z + oz
		var sc = _site_ok(cx, cz)
		if sc > best_score:
			best_score = sc
			vx = cx
			vz = cz
	if best_score < 0.0:
		return {}

	var f = _field()
	var vy: float = f.base_height(vx, vz) + 0.12
	var center2 = Vector2(vx, vz)
	var pads: Array = []
	var roads: Array = []
	var entries: Array = []
	var items: Array = []
	var occupied: Array = [] # [Vector2 pos, float radius]

	# 1. Town Center: Plaza pad + Bell Pavilion
	var center_yaw = rng.randf() * TAU
	var plaza_r = 9.8
	pads.append(_make_pad(vx, vz, vy, plaza_r, plaza_r, 1.0, 0.0, 7.4, true))
	items.append({"id": 0, "x": vx, "y": vy, "z": vz, "yaw": center_yaw, "s": 1.0, "major": true})
	occupied.append([center2, 5.4])

	# 2. Organic terrain-following road network radiating from plaza
	var branch_count = 3 if rng.randf() < 0.45 else 4
	var branch_angles: Array[float] = []
	for b in branch_count:
		branch_angles.append(center_yaw + TAU * float(b) / float(branch_count) + rng.randf_range(-0.28, 0.28))

	var road_nodes: Array = [] # [Vector2 pos, float heading, int depth, float width]
	var max_ext = plaza_r + 8.0

	for b_idx in branch_angles.size():
		var ang = branch_angles[b_idx]
		var prev = center2 + Vector2(sin(ang), cos(ang)) * (plaza_r - 1.2)
		var prev_y: float = vy
		var segs = rng.randi_range(4, 6)
		var heading = ang
		for s in segs:
			var step_len = rng.randf_range(7.2, 8.6)
			var chosen = Vector2.ZERO
			var chosen_h = prev_y
			var chosen_ang = heading
			var best_step = -1e9
			for d_i in range(-2, 3):
				var try_ang = heading + float(d_i) * 0.22
				var cand = prev + Vector2(sin(try_ang), cos(try_ang)) * step_len
				var dist_c = cand.distance_to(center2)
				if dist_c > MAX_RADIUS - 6.0 or dist_c < plaza_r + 1.5:
					continue
				var ch: float = f.base_height(cand.x, cand.y)
				if ch < 1.35:
					continue
				var dh = absf(ch - prev_y)
				if dh > 2.85:
					continue
				var too_close = false
				for r in roads:
					if _seg_dist(cand, r.a, r.b) < 9.5 and cand.distance_to(r.b) > 1.5 and prev.distance_to(r.b) > 1.5:
						too_close = true
						break
				if too_close:
					continue
				var score = -dh * 2.4 - absf(float(d_i)) * 0.55 + (dist_c - prev.distance_to(center2)) * 0.16
				if score > best_step:
					best_step = score
					chosen = cand
					chosen_h = ch
					chosen_ang = try_ang
			if best_step < -1e8:
				break
			roads.append(_make_road(prev, chosen, prev_y, chosen_h, 2.35))
			road_nodes.append([chosen, chosen_ang, s, 2.35, chosen_h])
			max_ext = maxf(max_ext, chosen.distance_to(center2) + 7.0)
			prev = chosen
			prev_y = chosen_h
			heading = chosen_ang

	# Optional 1-2 short side lanes for organic T-junctions
	var side_lanes = 0
	for n_idx in road_nodes.size():
		if side_lanes >= 2:
			break
		var node = road_nodes[n_idx]
		if node[2] < 1 or node[2] > 3 or rng.randf() > 0.36:
			continue
		var side_sign = -1.0 if rng.randf() < 0.5 else 1.0
		var heading = node[1] + side_sign * rng.randf_range(1.22, 1.68)
		var prev: Vector2 = node[0]
		var prev_y: float = node[4]
		var added = false
		for s in rng.randi_range(2, 3):
			var cand = prev + Vector2(sin(heading), cos(heading)) * 7.6
			var dist_c = cand.distance_to(center2)
			if dist_c > MAX_RADIUS - 7.0 or dist_c < plaza_r + 5.0:
				break
			var ch: float = f.base_height(cand.x, cand.y)
			if ch < 1.4 or absf(ch - prev_y) > 2.6:
				break
			var clash = false
			for r in roads:
				if r.a.distance_to(prev) < 0.5 or r.b.distance_to(prev) < 0.5:
					continue
				if _seg_dist(cand, r.a, r.b) < 9.5:
					clash = true
					break
			if clash:
				break
			roads.append(_make_road(prev, cand, prev_y, ch, 1.85))
			max_ext = maxf(max_ext, dist_c + 6.5)
			prev = cand
			prev_y = ch
			heading += rng.randf_range(-0.18, 0.18)
			added = true
		if added:
			side_lanes += 1

	# 3. Generate Jigsaw Building Sockets (plaza perimeter + both sides of roads)
	var sockets: Array = [] # {pos, road_pt, yaw, near_center}
	# Plaza edge sockets between road exits
	for b_idx in branch_angles.size():
		var a0 = branch_angles[b_idx]
		var a1 = branch_angles[(b_idx + 1) % branch_angles.size()]
		var delta = wrapf(a1 - a0, 0.0, TAU)
		if delta < 0.85:
			continue
		var mid_a = a0 + delta * 0.5
		var dir = Vector2(sin(mid_a), cos(mid_a))
		sockets.append({
			"anchor": center2 + dir * (plaza_r + 1.0),
			"dir": dir,
			"yaw": atan2(-dir.x, -dir.y),
			"near_center": true,
			"road_half": 1.5
		})
	# Roadside sockets
	for r in roads:
		var seg = r.b - r.a
		var seg_len = seg.length()
		if seg_len < 4.0:
			continue
		var tan2 = seg / seg_len
		var perp = Vector2(-tan2.y, tan2.x)
		var mid = (r.a + r.b) * 0.5
		for side in [-1.0, 1.0]:
			var out = perp * side
			sockets.append({
				"anchor": mid,
				"dir": out,
				"yaw": atan2(-out.x, -out.y),
				"near_center": mid.distance_to(center2) < 24.0,
				"road_half": r.w * 0.5 + 1.4
			})

	# Deterministic Fisher-Yates shuffle of sockets (favoring near-center sockets slightly earlier)
	for i in range(sockets.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = sockets[i]
		sockets[i] = sockets[j]
		sockets[j] = tmp

	# 4. Weighted Template Pool Building Placement
	var counts = {}
	var target_buildings = rng.randi_range(7, 12)
	var placed_buildings = 0

	for sock in sockets:
		if placed_buildings >= target_buildings:
			break
		# Build eligible weighted candidates
		var total_w = 0
		var eligible: Array = []
		for tpl in POOL:
			var tid: int = tpl[0]
			var used: int = counts.get(tid, 0)
			if used >= tpl[5]:
				continue
			# Guarantee at least 2 cottages before placing second luxury pieces
			var w: int = tpl[4]
			if sock.near_center and tpl[6]:
				w = int(w * 1.6)
			if not sock.near_center and tid in [1, 6]:
				w = maxi(4, w / 2)
			eligible.append([tpl, w])
			total_w += w
		if total_w <= 0:
			continue
		var pick_roll = rng.randi_range(0, total_w - 1)
		var chosen_tpl = eligible[0][0]
		var acc = 0
		for pair in eligible:
			acc += pair[1]
			if pick_roll < acc:
				chosen_tpl = pair[0]
				break

		var tid: int = chosen_tpl[0]
		var hx: float = chosen_tpl[1]
		var hz: float = chosen_tpl[2]
		var blend: float = chosen_tpl[3]
		var plot_r = Vector2(hx, hz).length()
		var setback = sock.road_half + hz + rng.randf_range(1.1, 2.2)
		var pos2: Vector2 = sock.anchor + sock.dir * setback
		var dist_c = pos2.distance_to(center2)
		if dist_c + plot_r + blend > MAX_RADIUS + 14.0:
			continue
		if dist_c < plaza_r + hz - 0.6:
			continue

		# Terrain suitability across building footprint
		var py: float = f.base_height(pos2.x, pos2.y)
		if py < 1.65 or py > 580.0:
			continue
		var yaw: float = sock.yaw + rng.randf_range(-0.14, 0.14)
		var cyaw = cos(yaw)
		var syaw = sin(yaw)
		var lo = py
		var hi = py
		var dry_ok = true
		for cx_s in [-1.0, 1.0]:
			for cz_s in [-1.0, 1.0]:
				var wx = pos2.x + cyaw * (cx_s * hx) + syaw * (cz_s * hz)
				var wz = pos2.y - syaw * (cx_s * hx) + cyaw * (cz_s * hz)
				var ch: float = f.base_height(wx, wz)
				if ch < 0.75:
					dry_ok = false
					break
				lo = minf(lo, ch)
				hi = maxf(hi, ch)
			if not dry_ok:
				break
		if not dry_ok or hi - lo > 4.4:
			continue

		# Check overlap against existing buildings & roads
		var blocked = false
		for occ in occupied:
			if pos2.distance_to(occ[0]) < plot_r + occ[1] + 1.55:
				blocked = true
				break
		if blocked:
			continue
		for r in roads:
			if _seg_dist(pos2, r.a, r.b) < maxf(hx, hz) + r.w * 0.5 + 0.75:
				blocked = true
				break
		if blocked:
			continue

		# Commit building + level pad + porch entryway path
		var pad_y = py + 0.10
		items.append({"id": tid, "x": pos2.x, "y": pad_y, "z": pos2.y, "yaw": yaw, "s": 1.0, "major": true})
		occupied.append([pos2, plot_r])
		counts[tid] = counts.get(tid, 0) + 1
		placed_buildings += 1
		pads.append(_make_pad(pos2.x, pos2.y, pad_y, hx + 0.85, hz + 0.95, cyaw, syaw, blend, false))
		# Front doorstep connector path to the street
		var front_pt = pos2 + Vector2(syaw, cyaw) * (hz + 0.35)
		entries.append(_make_entry(front_pt, sock.anchor, 1.55))
		max_ext = maxf(max_ext, dist_c + plot_r + blend + 1.5)

	# Need at least 3 buildings + centerpiece to be a real hamlet
	if placed_buildings < 3:
		return {}

	# 5. Street Furniture: Plaza Benches, Roadside Lanterns, and Low Stone Walls
	var prop_occ: Array = occupied.duplicate()

	# Plaza benches facing the Bell Pavilion
	var bench_count = 0
	for b_idx in branch_angles.size():
		if bench_count >= 3:
			break
		var a0 = branch_angles[b_idx]
		var a1 = branch_angles[(b_idx + 1) % branch_angles.size()]
		var delta = wrapf(a1 - a0, 0.0, TAU)
		if delta < 1.0:
			continue
		var mid_a = a0 + delta * 0.5
		var dir = Vector2(sin(mid_a), cos(mid_a))
		var bp = center2 + dir * (plaza_r - 1.55)
		var clash = false
		for occ in prop_occ:
			if bp.distance_to(occ[0]) < occ[1] + 1.4:
				clash = true
				break
		if clash:
			continue
		items.append({"id": 10, "x": bp.x, "y": vy, "z": bp.y, "yaw": atan2(-dir.x, -dir.y), "s": 1.0, "major": false})
		prop_occ.append([bp, 1.35])
		bench_count += 1

	# Roadside lantern posts + rustic stone walls
	var lantern_count = 0
	var wall_count = 0
	for r_idx in roads.size():
		var r = roads[r_idx]
		var seg = r.b - r.a
		var seg_len = seg.length()
		if seg_len < 4.0:
			continue
		var tan2 = seg / seg_len
		var perp = Vector2(-tan2.y, tan2.x)
		# Alternating lantern posts along main & side lanes
		if r_idx % 2 == 0 and lantern_count < 10:
			var side = 1.0 if (r_idx / 2) % 2 == 0 else -1.0
			var lp = r.b + perp * (side * (r.w * 0.5 + 0.95))
			var ok = lp.distance_to(center2) > plaza_r + 1.0 and lp.distance_to(center2) < MAX_RADIUS
			if ok:
				for occ in prop_occ:
					if lp.distance_to(occ[0]) < occ[1] + 1.05:
						ok = false
						break
			if ok:
				for rr in roads:
					if _seg_dist(lp, rr.a, rr.b) < rr.w * 0.5 + 0.45:
						ok = false
						break
			if ok:
				var ly = _eval_height_raw(f.base_height(lp.x, lp.y), lp.x, lp.y, pads, roads)
				if ly > 1.2:
					var face = -perp * side
					items.append({"id": 8, "x": lp.x, "y": ly, "z": lp.y, "yaw": atan2(face.x, face.y), "s": 1.0, "major": false})
					prop_occ.append([lp, 0.9])
					lantern_count += 1
		# Occasional stone garden wall hugging a road curve
		if r_idx % 3 == 1 and wall_count < 7:
			var side = -1.0 if r_idx % 2 == 0 else 1.0
			var mid = (r.a + r.b) * 0.5
			var wp = mid + perp * (side * (r.w * 0.5 + 1.55))
			var ok = wp.distance_to(center2) > plaza_r + 2.5 and wp.distance_to(center2) < MAX_RADIUS - 2.0
			if ok:
				for occ in prop_occ:
					if wp.distance_to(occ[0]) < occ[1] + 2.15:
						ok = false
						break
			if ok:
				for rr in roads:
					if _seg_dist(wp, rr.a, rr.b) < rr.w * 0.5 + 1.0:
						ok = false
						break
			if ok:
				for e in entries:
					if _seg_dist(wp, e.a, e.b) < 2.2:
						ok = false
						break
			if ok:
				var wy = _eval_height_raw(f.base_height(wp.x, wp.y), wp.x, wp.y, pads, roads)
				if wy > 1.3:
					items.append({"id": 9, "x": wp.x, "y": wy, "z": wp.y, "yaw": atan2(perp.x, perp.y), "s": 1.0, "major": false})
					prop_occ.append([wp, 1.9])
					wall_count += 1

	var bound_r = minf(max_ext + 2.0, HALF - 28.0)
	var plan = {
		"cell": Vector2i(ci, cj),
		"x": vx, "y": vy, "z": vz,
		"plaza_r": plaza_r,
		"bound_r": bound_r,
		"bound_r2": bound_r * bound_r,
		"pads": pads,
		"roads": roads,
		"entries": entries,
		"items": items,
		"buildings": placed_buildings
	}
	# Choose the highest stable shoulder without moving existing plots or grading the hill.
	var lookout = {}
	var best_height = vy - 0.5
	for i in 32:
		var offset = Vector2.from_angle(i * TAU / 32.0) * (bound_r - 7.0)
		var point = center2 + offset
		var y = f.base_height(point.x, point.y)
		if y <= best_height or clears_point(plan, point.x, point.y, 2.5):
			continue
		if f.base_slope(point.x, point.y).y < 0.93:
			continue
		var stable = true
		for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var edge = point + side * 2.8
			if absf(f.base_height(edge.x, edge.y) - y) > 0.85:
				stable = false
				break
		if stable:
			best_height = y
			lookout = {"id": 13, "x": point.x, "y": y, "z": point.y, "yaw": atan2(-offset.x, -offset.y), "s": 1.0, "major": true}
	if not lookout.is_empty():
		items.append(lookout)
		occupied.append([Vector2(lookout.x, lookout.z), FOOTPRINTS[13].length()])
		plan.buildings += 1
	_plan_bridges(f, plan)
	_plan_roles_and_waterfront(f, plan, sockets, occupied)
	return plan

func _plan_height(f, plan: Dictionary, x: float, z: float) -> float:
	return _eval_height_raw(f.base_height(x, z), x, z, plan.pads, plan.roads)

func _wall_steep(f, plan: Dictionary, anchor_a: Vector2, dir: Vector2, t0: float, t1: float) -> bool:
	var span = t1 - t0
	if span < 0.25:
		return false
	var cnt = maxi(1, int(ceil(span * 2.0)))
	var step_d = span / float(cnt)
	var prev_h = _plan_height(f, plan, (anchor_a + dir * t0).x, (anchor_a + dir * t0).y)
	var max_s = 0.0
	for i in range(1, cnt + 1):
		var q = anchor_a + dir * (t0 + step_d * float(i))
		var h = _plan_height(f, plan, q.x, q.y)
		max_s = maxf(max_s, absf(h - prev_h) / step_d)
		prev_h = h
	return max_s >= 0.75

func _plan_bridges(f, plan: Dictionary) -> void:
	# Bridge basin water (Y <= 0) or steep dry ravines separating an outlying structure from the road network.
	var anchors: Array[Vector2] = [Vector2(plan.x, plan.z)]
	for r in plan.roads:
		anchors.append(r.a)
		anchors.append(r.b)
	var targets: Array = []
	for item in plan.items:
		if item.major and item.id != 0:
			targets.append(item)
	for target in targets:
		var t_pos = Vector2(target.x, target.z)
		var approach = 2.4 if target.id == 13 else FOOTPRINTS[target.id].y + 0.6
		var target_pt = t_pos + Vector2(sin(target.yaw), cos(target.yaw)) * approach
		if _plan_height(f, plan, target_pt.x, target_pt.y) < 0.35:
			target_pt = t_pos
		var dry_linked = false
		var ranked: Array = []
		for a in anchors:
			var d = a.distance_to(target_pt)
			if d < 32.0:
				var steps = maxi(2, int(ceil(d)))
				var step_len = d / float(steps)
				var ha_link = _plan_height(f, plan, a.x, a.y)
				var hb_link = _plan_height(f, plan, target_pt.x, target_pt.y)
				var prev_h = ha_link
				var min_h = INF
				var max_seg_slope = 0.0
				for k in range(1, steps):
					var p = a.lerp(target_pt, float(k) / float(steps))
					var h = _plan_height(f, plan, p.x, p.y)
					min_h = minf(min_h, h)
					max_seg_slope = maxf(max_seg_slope, absf(h - prev_h) / step_len)
					prev_h = h
					if min_h <= 0.15:
						break
				max_seg_slope = maxf(max_seg_slope, absf(hb_link - prev_h) / step_len)
				var ravine_blocked = minf(ha_link, hb_link) - min_h >= 2.0 and max_seg_slope >= 0.85
				if min_h > 0.15 and not ravine_blocked:
					dry_linked = true
					break
			if d >= 8.0 and d <= 56.0:
				ranked.append([d, a])
		if dry_linked or ranked.is_empty():
			continue
		ranked.sort_custom(func(x, y): return x[0] < y[0])
		var best = {}
		var best_score = INF
		for k_idx in mini(6, ranked.size()):
			var anchor_a: Vector2 = ranked[k_idx][1]
			var dist: float = ranked[k_idx][0]
			var dir = (target_pt - anchor_a) / dist
			var side = Vector2(-dir.y, dir.x)
			var n = int(ceil(dist * 2.0))
			var t_w0 = -1.0
			var t_w1 = -1.0
			var t_min = -1.0
			var min_h = INF
			var multi_water = false
			var exited = false
			for i in range(n + 1):
				var t = minf(dist, float(i) * 0.5)
				var p = anchor_a + dir * t
				var h = _plan_height(f, plan, p.x, p.y)
				if h < min_h:
					min_h = h
					t_min = t
				if h <= 0.0:
					if exited:
						multi_water = true
						break
					if t_w0 < 0.0:
						t_w0 = t
					t_w1 = t
				elif t_w0 >= 0.0 and h > 0.25:
					exited = true
			var is_water = t_w0 >= 0.0
			if is_water:
				if multi_water or not exited or t_w1 - t_w0 < 3.0 or t_w1 - t_w0 > 22.0 or min_h > -0.15:
					continue
			elif t_min <= 0.25 or t_min >= dist - 0.25:
				continue
			var ha = _plan_height(f, plan, anchor_a.x, anchor_a.y)
			var hb = _plan_height(f, plan, target_pt.x, target_pt.y)
			var top_deck = minf(ha, hb) - 0.1
			if not is_water and top_deck - min_h < 2.0:
				continue
			var gap_t0 = t_w0 if is_water else t_min
			var gap_t1 = t_w1 if is_water else t_min
			var deck_y = 1.2 if is_water else min_h + 1.8
			var deck_ref = 2.6 if is_water else minf(ha, hb)
			while deck_y <= top_deck + 0.01:
				var t_a = -1.0
				var scan = gap_t0
				while scan >= 0.25:
					var p = anchor_a + dir * scan
					if _plan_height(f, plan, p.x, p.y) >= deck_y - 0.12:
						t_a = scan
						break
					scan -= 0.25
				var t_b = -1.0
				scan = gap_t1
				while scan <= dist - 0.25:
					var p = anchor_a + dir * scan
					if _plan_height(f, plan, p.x, p.y) >= deck_y - 0.12:
						t_b = scan
						break
					scan += 0.25
				if t_a >= 0.25 and t_b > gap_t1 and t_b - t_a >= 5.0 and t_b - t_a <= 24.0:
					var span = t_b - t_a
					var sz = maxf(1.0, span / 6.0)
					var mid_t = (t_a + t_b) * 0.5
					var mid = anchor_a + dir * mid_t
					var mid_h = _plan_height(f, plan, mid.x, mid.y)
					var ok = mid_h <= 0.0 if is_water else mid_h <= deck_y - 1.5
					if ok and not is_water:
						ok = _wall_steep(f, plan, anchor_a, dir, t_a, t_min) and _wall_steep(f, plan, anchor_a, dir, t_min, t_b)
					if ok:
						for end in [-1.0, 1.0]:
							var lip = mid + dir * (end * 3.0 * sz)
							var toe = mid + dir * (end * 4.8 * sz)
							var hl = _plan_height(f, plan, lip.x, lip.y)
							var ht = _plan_height(f, plan, toe.x, toe.y)
							if ht < deck_y - 0.78 or hl > deck_y + 0.22:
								ok = false
								break
					if ok:
						for frac in [-0.75, -0.4, 0.0, 0.4, 0.75]:
							for lat in [-1.1, 0.0, 1.1]:
								var q = mid + dir * (frac * 3.0 * sz) + side * lat
								if _plan_height(f, plan, q.x, q.y) > deck_y - 0.05:
									ok = false
									break
							if not ok:
								break
					if ok:
						for item in plan.items:
							if item == target or not item.major:
								continue
							var ip = Vector2(item.x, item.z)
							if _seg_dist(ip, anchor_a + dir * t_a, anchor_a + dir * t_b) < FOOTPRINTS[item.id].length() + 1.4:
								ok = false
								break
					var max_slope = 0.0
					if ok:
						for seg in [[0.0, t_a], [t_b, dist]]:
							var s0: float = seg[0]
							var s1: float = seg[1]
							var seg_len = s1 - s0
							if seg_len <= 0.5:
								continue
							var cnt = maxi(1, int(ceil(seg_len)))
							var prev_h = _plan_height(f, plan, (anchor_a + dir * s0).x, (anchor_a + dir * s0).y)
							var step_d = seg_len / float(cnt)
							for m in range(1, cnt + 1):
								var q = anchor_a + dir * (s0 + step_d * float(m))
								var qh = _plan_height(f, plan, q.x, q.y)
								if qh < 0.35:
									ok = false
									break
								max_slope = maxf(max_slope, absf(qh - prev_h) / step_d)
								prev_h = qh
							if not ok:
								break
					if ok and max_slope <= 1.25:
						var score = span * 0.6 + dist * 0.3 + max_slope * 18.0 + absf(deck_y - deck_ref) * 0.5
						if score < best_score:
							best_score = score
							best = {
								"mid": mid, "deck_y": deck_y, "dir": dir, "sz": sz,
								"anchor_a": anchor_a, "target_pt": target_pt,
								"lip_a": mid - dir * (3.0 * sz), "lip_b": mid + dir * (3.0 * sz)
							}
				deck_y += 0.4
		if not best.is_empty():
			plan.items.append({
				"id": 12, "x": best.mid.x, "y": best.deck_y, "z": best.mid.y,
				"yaw": atan2(best.dir.x, best.dir.y), "s": 1.0, "sz": best.sz, "major": false
			})
			plan.entries.append(_make_entry(best.anchor_a, best.lip_a, 2.0))
			var end: Vector2 = best.target_pt
			var end_grade = _eval_height_raw(f.base_height(end.x, end.y), end.x, end.y, plan.pads, plan.roads)
			plan.roads.append(_make_road(best.lip_b, end, best.deck_y, end_grade, 2.0))
			return

func _plan_slope_y(f, plan: Dictionary, x: float, z: float) -> float:
	var hx0 = _plan_height(f, plan, x - 0.33, z)
	var hx1 = _plan_height(f, plan, x + 0.33, z)
	var hz0 = _plan_height(f, plan, x, z - 0.33)
	var hz1 = _plan_height(f, plan, x, z + 0.33)
	return Vector3(hx0 - hx1, 0.66, hz0 - hz1).normalized().y

func _plan_path_raw(plan: Dictionary, x: float, z: float) -> float:
	var dx = x - plan.x
	var dz = z - plan.z
	if dx * dx + dz * dz > plan.bound_r2:
		return 0.0
	var best = 1.0 - smoothstep(plan.plaza_r - 0.6, plan.plaza_r + 1.6, sqrt(dx * dx + dz * dz))
	if best >= 0.999:
		return best
	for r in plan.roads:
		if x < r.x0 or x > r.x1 or z < r.z0 or z > r.z1:
			continue
		var px = x - r.ax
		var pz = z - r.az
		var t = clampf((px * r.abx + pz * r.abz) * r.inv_l2, 0.0, 1.0)
		var qx = px - r.abx * t
		var qz = pz - r.abz * t
		var lim = r.hw + 1.55
		var d2 = qx * qx + qz * qz
		if d2 < lim * lim:
			best = maxf(best, 1.0 - smoothstep(r.hw - 0.3, r.hw + 1.15, sqrt(d2)))
	for e in plan.entries:
		if x < e.x0 or x > e.x1 or z < e.z0 or z > e.z1:
			continue
		var px = x - e.ax
		var pz = z - e.az
		var t = clampf((px * e.abx + pz * e.abz) * e.inv_l2, 0.0, 1.0)
		var qx = px - e.abx * t
		var qz = pz - e.abz * t
		var lim = e.hw + 1.25
		var d2 = qx * qx + qz * qz
		if d2 < lim * lim:
			best = maxf(best, (1.0 - smoothstep(e.hw - 0.2, e.hw + 0.9, sqrt(d2))) * 0.92)
	return best

func _try_place_role_building(f, plan: Dictionary, open_sockets: Array, occupied: Array, tid: int, role: String, hx: float, hz: float, blend: float, near_pts: Array, max_near_dist: float) -> bool:
	var center2 = Vector2(plan.x, plan.z)
	var plot_r = Vector2(hx, hz).length()
	var best_idx = -1
	var best_score = -1e9
	var best_pos = Vector2.ZERO
	var best_y = 0.0
	var best_yaw = 0.0
	var best_anchor = Vector2.ZERO
	for idx in open_sockets.size():
		var sock = open_sockets[idx]
		var setback: float = sock.road_half + hz + 1.45
		var pos2: Vector2 = sock.anchor + sock.dir * setback
		var dist_c = pos2.distance_to(center2)
		if dist_c + plot_r + blend > MAX_RADIUS + 14.0 or dist_c < plan.plaza_r + hz - 0.6:
			continue
		var near_d = 0.0
		if not near_pts.is_empty():
			near_d = INF
			for np in near_pts:
				near_d = minf(near_d, pos2.distance_to(np))
			if near_d > max_near_dist:
				continue
		var py = _plan_height(f, plan, pos2.x, pos2.y)
		if py < 1.15 or py > 580.0:
			continue
		var yaw: float = sock.yaw
		var cyaw = cos(yaw)
		var syaw = sin(yaw)
		var lo = py
		var hi = py
		var dry_ok = true
		for cx_s in [-1.0, 1.0]:
			for cz_s in [-1.0, 1.0]:
				var wx = pos2.x + cyaw * (cx_s * hx) + syaw * (cz_s * hz)
				var wz = pos2.y - syaw * (cx_s * hx) + cyaw * (cz_s * hz)
				var ch = _plan_height(f, plan, wx, wz)
				if ch < 0.75:
					dry_ok = false
					break
				lo = minf(lo, ch)
				hi = maxf(hi, ch)
			if not dry_ok:
				break
		if not dry_ok or hi - lo > 4.2:
			continue
		var blocked = false
		for occ in occupied:
			if pos2.distance_to(occ[0]) < plot_r + occ[1] + 1.55:
				blocked = true
				break
		if blocked:
			continue
		for r in plan.roads:
			if _seg_dist(pos2, r.a, r.b) < maxf(hx, hz) + r.w * 0.5 + 0.75:
				blocked = true
				break
		if blocked:
			continue
		for it in plan.items:
			var ip = Vector2(it.x, it.z)
			if it.id == 12 and pos2.distance_to(ip) < 12.5 + plot_r:
				blocked = true
				break
			if it.id == 19 and pos2.distance_to(ip) < 6.5 + plot_r:
				blocked = true
				break
			if not it.major and pos2.distance_to(ip) < plot_r + FOOTPRINTS[it.id].length() + 1.2:
				blocked = true
				break
		if blocked:
			continue
		var score = -near_d if not near_pts.is_empty() else (20.0 if sock.near_center else 0.0) - dist_c * 0.25
		if score > best_score:
			best_score = score
			best_idx = idx
			best_pos = pos2
			best_y = py + 0.10
			best_yaw = yaw
			best_anchor = sock.anchor
	if best_idx < 0:
		return false
	var cyaw = cos(best_yaw)
	var syaw = sin(best_yaw)
	plan.items.append({"id": tid, "x": best_pos.x, "y": best_y, "z": best_pos.y, "yaw": best_yaw, "s": 1.0, "major": true, "role": role})
	occupied.append([best_pos, plot_r])
	plan.pads.append(_make_pad(best_pos.x, best_pos.y, best_y, hx + 0.85, hz + 0.95, cyaw, syaw, blend, false))
	var front_pt = best_pos + Vector2(syaw, cyaw) * (hz + 0.35)
	plan.entries.append(_make_entry(front_pt, best_anchor, 1.55))
	plan.buildings += 1
	var req_r = minf(best_pos.distance_to(center2) + plot_r + blend + 2.0, CELL_MARGIN - 2.0)
	if req_r > plan.bound_r:
		plan.bound_r = req_r
		plan.bound_r2 = req_r * req_r
	return true

func _plan_roles_and_waterfront(f, plan: Dictionary, open_sockets: Array, occupied: Array) -> void:
	var center2 = Vector2(plan.x, plan.z)
	var pads_before: int = plan.pads.size()

	# 1. Measure natural planted wheat coverage without altering terrain or seed draws.
	var wheat_pts: Array[Vector2] = []
	if f != null and f.has_method("pasture_in"):
		var step = 4.0
		var r_lim: float = plan.bound_r
		var r_lim2 = r_lim * r_lim
		var wx = plan.x - r_lim
		while wx <= plan.x + r_lim:
			var wz = plan.z - r_lim
			while wz <= plan.z + r_lim:
				var dx = wx - plan.x
				var dz = wz - plan.z
				if dx * dx + dz * dz <= r_lim2:
					var y = _plan_height(f, plan, wx, wz)
					if y >= 1.25 and f.pasture_in(plan, wx, wz, y, 0.0).x > 0.48:
						if not clears_point(plan, wx, wz, -0.6) and _plan_path_raw(plan, wx, wz) <= 0.28 and _plan_slope_y(f, plan, wx, wz) >= 0.955:
							wheat_pts.append(Vector2(wx, wz))
				wz += step
			wx += step
	var wheat_area: float = float(wheat_pts.size()) * 16.0

	# 2. Safe waterfront planning for walkable fishing docks (dry villages get 0 docks).
	var anchors: Array[Vector2] = [center2]
	for r in plan.roads:
		anchors.append(r.a)
		anchors.append(r.b)

	var dock_candidates: Array = []
	var max_scan_r = minf(plan.bound_r + 14.0, 82.0)
	for a_idx in 36:
		var ang = TAU * float(a_idx) / 36.0
		var dir = Vector2(sin(ang), cos(ang))
		var side = Vector2(-dir.y, dir.x)
		var prev_r = plan.plaza_r + 5.0
		var prev_p = center2 + dir * prev_r
		var prev_h = _plan_height(f, plan, prev_p.x, prev_p.y)
		var shore_r = -1.0
		var rad = prev_r + 1.5
		while rad <= max_scan_r:
			var p = center2 + dir * rad
			var h = _plan_height(f, plan, p.x, p.y)
			if prev_h > 0.20 and h <= 0.0:
				var frac = clampf(prev_h / maxf(prev_h - h, 0.001), 0.0, 1.0)
				shore_r = prev_r + frac * 1.5
				break
			prev_r = rad
			prev_h = h
			rad += 1.5
		if shore_r < 0.0:
			continue
		var shore_pt = center2 + dir * shore_r
		var dock_pt = shore_pt + dir * 0.4
		var lip_pt = dock_pt - dir * 2.6
		var toe_pt = dock_pt - dir * 4.0
		var lip_h = _plan_height(f, plan, lip_pt.x, lip_pt.y)
		var toe_h = _plan_height(f, plan, toe_pt.x, toe_pt.y)
		if toe_h < 0.35 or toe_h > 2.1 or lip_h < 0.05 or lip_h > 1.9:
			continue
		var dock_y = clampf(maxf(lip_h + 0.16, toe_h + 0.18), 0.55, 1.55)
		if toe_h < dock_y - 0.56 or toe_h > dock_y + 0.22 or lip_h > dock_y + 0.08:
			continue
		if _plan_height(f, plan, (toe_pt + side * 1.1).x, (toe_pt + side * 1.1).y) < 0.20 or _plan_height(f, plan, (toe_pt - side * 1.1).x, (toe_pt - side * 1.1).y) < 0.20:
			continue
		var water_ok = true
		var tip_h = _plan_height(f, plan, (dock_pt + dir * 3.6).x, (dock_pt + dir * 3.6).y)
		var beyond_h = _plan_height(f, plan, (dock_pt + dir * 5.5).x, (dock_pt + dir * 5.5).y)
		if tip_h > -0.35 or beyond_h > -0.20:
			water_ok = false
		if water_ok:
			for z_off in [0.6, 1.6, 2.6, 3.6]:
				for lat in [-1.1, 0.0, 1.1]:
					var q = dock_pt + dir * z_off + side * lat
					var qh = _plan_height(f, plan, q.x, q.y)
					if qh > dock_y - 0.30:
						water_ok = false
						break
				if not water_ok:
					break
				if z_off >= 2.2 and _plan_height(f, plan, (dock_pt + dir * z_off).x, (dock_pt + dir * z_off).y) > -0.15:
					water_ok = false
					break
		if not water_ok:
			continue
		var clear_ok = true
		for it in plan.items:
			var ip = Vector2(it.x, it.z)
			if it.id == 12:
				if dock_pt.distance_to(ip) < 10.5 or toe_pt.distance_to(ip) < 9.0:
					clear_ok = false
					break
			elif dock_pt.distance_to(ip) < FOOTPRINTS[it.id].length() + 4.2:
				clear_ok = false
				break
		if not clear_ok:
			continue
		# Find walkable dry land approach from nearest village road/plaza anchor
		var best_anchor = Vector2.ZERO
		var best_ad = INF
		for a in anchors:
			var d = a.distance_to(toe_pt)
			if d > 36.0 or d >= best_ad:
				continue
			var steps = maxi(2, int(ceil(d / 1.5)))
			var step_len = d / float(steps)
			var ph = _plan_height(f, plan, a.x, a.y)
			var path_ok = true
			for k in range(1, steps + 1):
				var q = a.lerp(toe_pt, float(k) / float(steps))
				var qh = _plan_height(f, plan, q.x, q.y)
				if qh < 0.28 or absf(qh - ph) / step_len > 0.72:
					path_ok = false
					break
				ph = qh
			if path_ok:
				best_ad = d
				best_anchor = a
		if best_ad >= INF:
			continue
		var score = -best_ad * 0.45 - tip_h * 1.2 - absf(toe_h - lip_h) * 2.0
		dock_candidates.append({
			"pos": dock_pt, "y": dock_y, "yaw": atan2(dir.x, dir.y),
			"toe": toe_pt, "anchor": best_anchor, "score": score
		})

	dock_candidates.sort_custom(func(a, b): return a.score > b.score)
	var selected_docks: Array = []
	for cand in dock_candidates:
		var spaced = true
		for prev in selected_docks:
			if cand.pos.distance_to(prev.pos) < 11.5:
				spaced = false
				break
		if spaced:
			selected_docks.append(cand)

	var water_capacity: float = float(selected_docks.size())
	var target_docks = 0 if selected_docks.is_empty() else clampi(1 + int((selected_docks.size() - 1) / 2), 1, 3)
	var dock_pts: Array[Vector2] = []
	for i in target_docks:
		var dk = selected_docks[i]
		plan.items.append({
			"id": 19, "x": dk.pos.x, "y": dk.y, "z": dk.pos.y,
			"yaw": dk.yaw, "s": 1.0, "major": false, "role": "dock"
		})
		plan.entries.append(_make_entry(dk.anchor, dk.toe, 1.65))
		dock_pts.append(dk.pos)
		var req_r = minf(dk.pos.distance_to(center2) + 7.5, CELL_MARGIN - 2.0)
		if req_r > plan.bound_r:
			plan.bound_r = req_r
			plan.bound_r2 = req_r * req_r

	# 3. Role-aware Fisher & Farmer homes (prefer upgrading existing cottages in-place).
	var target_fishers = 0 if dock_pts.is_empty() else clampi(dock_pts.size(), 1, 3)
	var target_farmers = 0 if wheat_area < 200.0 else clampi(int(round(wheat_area / 650.0)), 1, 4)

	var fisher_count = 0
	if target_fishers > 0:
		var fisher_cands: Array = []
		for it in plan.items:
			if it.id != 2:
				continue
			var ip = Vector2(it.x, it.z)
			var min_d = INF
			for dp in dock_pts:
				min_d = minf(min_d, ip.distance_to(dp))
			if min_d <= 52.0:
				fisher_cands.append([min_d, it])
		fisher_cands.sort_custom(func(a, b): return a[0] < b[0])
		for pair in fisher_cands:
			if fisher_count >= target_fishers:
				break
			var it: Dictionary = pair[1]
			it.id = 18
			it["role"] = "fisher"
			fisher_count += 1
		while fisher_count < target_fishers:
			if _try_place_role_building(f, plan, open_sockets, occupied, 18, "fisher", 3.6, 3.2, 6.2, dock_pts, 52.0):
				fisher_count += 1
			else:
				break

	var farmer_count = 0
	if target_farmers > 0 and not wheat_pts.is_empty():
		var farmer_cands: Array = []
		for it in plan.items:
			if it.id != 2:
				continue
			var ip = Vector2(it.x, it.z)
			var near_w = 0
			for wp in wheat_pts:
				if ip.distance_squared_to(wp) <= 24.0 * 24.0:
					near_w += 1
			if near_w > 0:
				farmer_cands.append([near_w, it])
		farmer_cands.sort_custom(func(a, b): return a[0] > b[0])
		for pair in farmer_cands:
			if farmer_count >= target_farmers:
				break
			var it: Dictionary = pair[1]
			it.id = 17
			it["role"] = "farmer"
			farmer_count += 1
		while farmer_count < target_farmers:
			if _try_place_role_building(f, plan, open_sockets, occupied, 17, "farmer", 3.6, 3.2, 6.2, wheat_pts, 24.0):
				farmer_count += 1
			else:
				break

	# 4. Prosperity-driven market stalls (preserve existing stalls, add in safe open sockets).
	var stall_count = 0
	for it in plan.items:
		if it.id == 6:
			it["role"] = "merchant"
			stall_count += 1
	var prosperity: float = wheat_area / 600.0 + water_capacity * 0.85 + float(plan.buildings) * 0.22
	var target_stalls = clampi(1 + int(floor(prosperity * 0.55)), 1, 5)
	while stall_count < target_stalls:
		if _try_place_role_building(f, plan, open_sockets, occupied, 6, "merchant", 2.6, 2.1, 4.8, [], 0.0):
			stall_count += 1
		else:
			break

	if plan.pads.size() > pads_before:
		for it in plan.items:
			if it.id in [8, 9]:
				it.y = _plan_height(f, plan, it.x, it.z)

	plan["wheat_area"] = wheat_area
	plan["water_capacity"] = water_capacity
	plan["prosperity"] = prosperity
	plan["docks"] = dock_pts.size()
	plan["occupations"] = {
		"farmer": farmer_count,
		"fisher": fisher_count,
		"merchant": stall_count,
	}

func _pad_weight(x: float, z: float, pad: Dictionary) -> float:
	if x < pad.x0 or x > pad.x1 or z < pad.z0 or z > pad.z1:
		return 0.0
	var dx = x - pad.x
	var dz = z - pad.z
	var d: float
	if pad.circle:
		d = sqrt(dx * dx + dz * dz) - pad.rx
	else:
		# Rotate into pad local space (inverse of Basis(UP, yaw))
		var lx = dx * pad.cos - dz * pad.sin
		var lz = dx * pad.sin + dz * pad.cos
		var qx = maxf(absf(lx) - pad.rx, 0.0)
		var qz = maxf(absf(lz) - pad.rz, 0.0)
		d = sqrt(qx * qx + qz * qz)
	if d <= 0.0:
		return 1.0
	var b: float = pad.blend
	if d >= b:
		return 0.0
	return 1.0 - smoothstep(0.0, b, d)

func _eval_height_raw(base_y: float, x: float, z: float, pads: Array, roads: Array) -> float:
	var w_sum = 0.0
	var y_sum = 0.0
	var w_max = 0.0
	for pad in pads:
		var w = _pad_weight(x, z, pad)
		if w <= 0.0:
			continue
		w_sum += w
		y_sum += w * pad.y
		if w > w_max:
			w_max = w
	# Gentle roadbed smoothing (weighted across junctions for C1 smoothness)
	if w_max < 0.999 and not roads.is_empty():
		var r_wmax = 0.0
		var r_wsum = 0.0
		var r_ysum = 0.0
		for r in roads:
			if x < r.x0 or x > r.x1 or z < r.z0 or z > r.z1:
				continue
			var px = x - r.ax
			var pz = z - r.az
			var t = clampf((px * r.abx + pz * r.abz) * r.inv_l2, 0.0, 1.0)
			var dx = px - r.abx * t
			var dz = pz - r.abz * t
			var inner = r.w * 0.55
			var outer = inner + 3.8
			var d2 = dx * dx + dz * dz
			if d2 < outer * outer:
				var dist = sqrt(d2)
				var w = (1.0 - smoothstep(inner, outer, dist)) * 0.52
				r_wsum += w
				r_ysum += w * lerpf(r.ya, r.yb, t)
				if w > r_wmax:
					r_wmax = w
		if r_wsum > 0.0:
			w_sum += r_wmax
			y_sum += r_wmax * (r_ysum / r_wsum)
			w_max = maxf(w_max, r_wmax)
	if w_sum <= 0.0:
		return base_y
	return lerpf(base_y, y_sum / w_sum, w_max)

func height_at(base_y: float, x: float, z: float) -> float:
	var v = at(x, z)
	if v.is_empty():
		return base_y
	var dx = x - v.x
	var dz = z - v.z
	if dx * dx + dz * dz > v.bound_r2:
		return base_y
	return _eval_height_raw(base_y, x, z, v.pads, v.roads)

func path_at(x: float, z: float, jitter := 0.0) -> float:
	var v = at(x, z)
	if v.is_empty():
		return 0.0
	var dx = x - v.x
	var dz = z - v.z
	if dx * dx + dz * dz > v.bound_r2:
		return 0.0
	var best = 0.0
	# Central town square plaza
	var pd = sqrt(dx * dx + dz * dz) + jitter * 0.45
	best = maxf(best, 1.0 - smoothstep(v.plaza_r - 0.6, v.plaza_r + 1.6, pd))
	if best >= 0.999:
		return best
	# Main & side roads
	for r in v.roads:
		if x < r.x0 or x > r.x1 or z < r.z0 or z > r.z1:
			continue
		var px = x - r.ax
		var pz = z - r.az
		var t = clampf((px * r.abx + pz * r.abz) * r.inv_l2, 0.0, 1.0)
		var qx = px - r.abx * t
		var qz = pz - r.abz * t
		var hw: float = r.hw
		var lim = hw + 1.55
		var d2 = qx * qx + qz * qz
		if d2 < lim * lim:
			var d = sqrt(d2) + jitter * 0.35
			best = maxf(best, 1.0 - smoothstep(hw - 0.3, hw + 1.15, d))
	# Porch connector paths
	for e in v.entries:
		if x < e.x0 or x > e.x1 or z < e.z0 or z > e.z1:
			continue
		var px = x - e.ax
		var pz = z - e.az
		var t = clampf((px * e.abx + pz * e.abz) * e.inv_l2, 0.0, 1.0)
		var qx = px - e.abx * t
		var qz = pz - e.abz * t
		var hw: float = e.hw
		var lim = hw + 1.25
		var d2 = qx * qx + qz * qz
		if d2 < lim * lim:
			var d = sqrt(d2) + jitter * 0.25
			best = maxf(best, (1.0 - smoothstep(hw - 0.2, hw + 0.9, d)) * 0.92)
	return best

func clears_point(v: Dictionary, x: float, z: float, extra := 0.0) -> bool:
	if v.is_empty():
		return false
	var dx = x - v.x
	var dz = z - v.z
	if dx * dx + dz * dz > v.bound_r2:
		return false
	var pr = v.plaza_r + 2.2 + extra
	if dx * dx + dz * dz < pr * pr:
		return true
	for r in v.roads:
		if x < r.x0 - extra or x > r.x1 + extra or z < r.z0 - extra or z > r.z1 + extra:
			continue
		var px = x - r.ax
		var pz = z - r.az
		var t = clampf((px * r.abx + pz * r.abz) * r.inv_l2, 0.0, 1.0)
		var qx = px - r.abx * t
		var qz = pz - r.abz * t
		var rad = r.hw + 1.65 + extra
		if qx * qx + qz * qz < rad * rad:
			return true
	for e in v.entries:
		if x < e.x0 - extra or x > e.x1 + extra or z < e.z0 - extra or z > e.z1 + extra:
			continue
		var px = x - e.ax
		var pz = z - e.az
		var t = clampf((px * e.abx + pz * e.abz) * e.inv_l2, 0.0, 1.0)
		var qx = px - e.abx * t
		var qz = pz - e.abz * t
		var rad = e.hw + 1.1 + extra
		if qx * qx + qz * qz < rad * rad:
			return true
	for item in v.items:
		var fp: Vector2 = FOOTPRINTS[item.id]
		var ix = x - item.x
		var iz = z - item.z
		if item.id == 12 or item.id == 19:
			var cyaw = cos(item.yaw)
			var syaw = sin(item.yaw)
			var lx = ix * cyaw - iz * syaw
			var lz = ix * syaw + iz * cyaw
			if absf(lx) < fp.x + 1.2 + extra and absf(lz) < fp.y * item.get("sz", 1.0) + 1.2 + extra:
				return true
			continue
		var rad = maxf(fp.x, fp.y) + 1.6 + extra
		if ix * ix + iz * iz < rad * rad:
			return true
	return false

func nearest(x: float, z: float, max_rings := 4) -> Dictionary:
	var c = cell_of(x, z)
	var best = {}
	var best_d2 = INF
	for ring in range(1, max_rings + 1):
		for dj in range(-ring, ring + 1):
			for di in range(-ring, ring + 1):
				if maxi(absi(di), absi(dj)) != ring:
					continue
				var v = get_cell(c.x + di, c.y + dj)
				if v.is_empty():
					continue
				var dx = v.x - x
				var dz = v.z - z
				var d2 = dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best = v
		if not best.is_empty():
			return best
	return best
