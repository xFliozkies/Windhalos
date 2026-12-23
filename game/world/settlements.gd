extends "highlands.gd"
## Highlands generator with procedural modular Highland Hamlets.
## Preserves atlas and highlands-1 saves under their original generator IDs.
const ID = "highlands-2"
const Villages = preload("villages.gd")
const MIN_WHEAT_UP = 0.955
const FENCE_STEP = 2.3
var villages

func _init(seed_id: int):
	super(seed_id)
	villages = Villages.new(self, seed_id)

func base_height(x: float, z: float) -> float:
	return super.height(x, z)

func base_slope(x: float, z: float) -> Vector3:
	return Vector3(base_height(x - 0.33, z) - base_height(x + 0.33, z), 0.66, base_height(x, z - 0.33) - base_height(x, z + 0.33)).normalized()

func height(x: float, z: float) -> float:
	var y = super.height(x, z)
	return villages.height_at(y, x, z)

func path(x: float, z: float) -> float:
	var p = super.path(x, z)
	var jitter = sample(details, x * 2.4, z * 2.4)
	return maxf(p, villages.path_at(x, z, jitter))

# Keep cultivation out of hue(), which also selects biomes and object IDs.
func pasture_in(v: Dictionary, x: float, z: float, y: float, warmth: float) -> Vector2:
	if v.is_empty() or y < 1.0:
		return Vector2(warmth, 1.0)
	var dx = x - v.x
	var dz = z - v.z
	var r = sqrt(dx * dx + dz * dz)
	if r >= v.bound_r or r <= v.plaza_r or absf(y - v.y) > 7.0:
		return Vector2(warmth, 1.0)
	var bend = 2.4 * sin(dz * 0.21) + 1.6 * sin(dx * 0.29)
	var edge = v.bound_r - 4.0 + bend
	var weight = smoothstep(v.plaza_r, v.plaza_r + 6.0, r) * (1.0 - smoothstep(edge - 5.0, edge, r))
	weight *= 1.0 - smoothstep(3.0, 7.0, absf(y - v.y))
	var angle = atan2(dz, dx) + v.x * 0.01 + bend / r
	var sector = sin(angle * 4.0 + sin(angle * 3.0))
	var rim = r - v.bound_r * 0.47 - bend
	var grain = smoothstep(-1.0, 1.0, minf(rim, sector * r * 0.25 + 2.0))
	return Vector2(lerpf(warmth, grain, weight), 1.0 - weight)

func pasture(x: float, z: float, y: float, warmth: float) -> Vector2:
	return pasture_in(villages.at(x, z), x, z, y, warmth)

func region(x: float, z: float) -> String:
	var base = super.region(x, z)
	var v = villages.at(x, z)
	if not v.is_empty():
		var dx = x - v.x
		var dz = z - v.z
		var core = maxf(v.bound_r - 8.0, v.plaza_r + 12.0)
		if dx * dx + dz * dz < core * core:
			match base:
				"Saffron Downs": return "Saffron Hamlet"
				"Jade Wood": return "Jade Hamlet"
				"Emerald Rainforest": return "Emerald Hamlet"
				"Cinder Vale": return "Cinder Hamlet"
				_: return "Highland Hamlet"
	return base

func wheat_at(x: float, z: float, y: float) -> bool:
	return pasture(x, z, y, 0.0).x > 0.48 and slope(x, z).y >= MIN_WHEAT_UP

func _farm_ground_ok(v: Dictionary, x: float, z: float, extra: float, path_lim: float, min_up: float) -> float:
	var dx = x - v.x
	var dz = z - v.z
	var r = sqrt(dx * dx + dz * dz)
	if r >= v.bound_r - 1.5 or r <= v.plaza_r + 2.5:
		return -1e9
	if villages.clears_point(v, x, z, extra) or path(x, z) >= path_lim:
		return -1e9
	var y = height(x, z)
	if y < 1.25 or slope(x, z).y < min_up:
		return -1e9
	return y

func _fence_seg_ok(v: Dictionary, p: Vector2, tan2: Vector2, fences: Array, scarecrow: Vector2, has_scarecrow: bool) -> float:
	var y = _farm_ground_ok(v, p.x, p.y, -0.42, 0.22, 0.935)
	if y < -1e8:
		return -1e9
	var pa = p - tan2 * 1.1
	var pb = p + tan2 * 1.1
	var ya = _farm_ground_ok(v, pa.x, pa.y, -0.42, 0.22, 0.93)
	var yb = _farm_ground_ok(v, pb.x, pb.y, -0.42, 0.22, 0.93)
	if ya < -1e8 or yb < -1e8 or absf(ya - yb) > 0.52:
		return -1e9
	if has_scarecrow and p.distance_to(scarecrow) < 1.9:
		return -1e9
	for f in fences:
		if p.distance_to(Vector2(f.x, f.z)) < 1.95:
			return -1e9
	return y

func _sheaf_ok(v: Dictionary, p: Vector2, fences: Array, sheaves: Array, scarecrow: Vector2, has_scarecrow: bool) -> float:
	var y = _farm_ground_ok(v, p.x, p.y, 0.20, 0.14, MIN_WHEAT_UP)
	if y < -1e8:
		return -1e9
	for off in [Vector2(0.85, 0.0), Vector2(-0.85, 0.0), Vector2(0.0, 0.85), Vector2(0.0, -0.85)]:
		var nh = height(p.x + off.x, p.y + off.y)
		if nh < 1.25 or absf(nh - y) > 0.35:
			return -1e9
	if has_scarecrow and p.distance_to(scarecrow) < 2.2:
		return -1e9
	for f in fences:
		if p.distance_to(Vector2(f.x, f.z)) < 1.55:
			return -1e9
	for s in sheaves:
		if p.distance_to(Vector2(s.x, s.z)) < 1.25:
			return -1e9
	return y

func _plan_farm_details(v: Dictionary, scarecrow: Vector2, has_scarecrow: bool) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(["farm-1", villages.code, v.cell.x, v.cell.y])
	var fences: Array = []
	var sheaf_hints: Array = []

	# 1. Short contiguous fence runs along road-adjacent wheat boundaries, leaving openings.
	for r_idx in v.roads.size():
		if fences.size() >= 16:
			break
		var r = v.roads[r_idx]
		var seg: Vector2 = r.b - r.a
		var seg_len = seg.length()
		if seg_len < 4.6:
			continue
		var tan2 = seg / seg_len
		var perp = Vector2(-tan2.y, tan2.x)
		var yaw = atan2(perp.x, perp.y)
		for side in [-1.0, 1.0]:
			if fences.size() >= 16:
				break
			var out = perp * side
			var run: Array = []
			var t = 1.15
			while t <= seg_len - 1.15 and run.size() < 4:
				var p = r.a + tan2 * t + out * (r.hw + 1.48)
				var fpt = p + out * 1.15
				var fy = height(fpt.x, fpt.y)
				if wheat_at(fpt.x, fpt.y, fy):
					var y = _fence_seg_ok(v, p, tan2, fences, scarecrow, has_scarecrow)
					if y > -1e8:
						run.append({"id": 14, "x": p.x, "y": y, "z": p.y, "yaw": yaw})
						t += FENCE_STEP
						continue
				if run.size() >= 2:
					break
				run.clear()
				t += FENCE_STEP
			if run.size() >= 2:
				# Leave deliberate gaps by occasionally skipping long adjacent runs.
				if not fences.is_empty() and rng.randf() < 0.25:
					continue
				for item in run:
					fences.append(item)
				var mid = run[run.size() / 2]
				sheaf_hints.append(Vector2(mid.x, mid.z) + out * 2.1)

	# 2. Inner/outer field-edge contour runs if road-side runs are sparse.
	if fences.size() < 8:
		for a_idx in 18:
			if fences.size() >= 14:
				break
			var ang = TAU * float(a_idx) / 18.0
			var dir = Vector2(cos(ang), sin(ang))
			var tan2 = Vector2(-dir.y, dir.x)
			var yaw = atan2(dir.x, dir.y)
			var edge_r = -1.0
			var rad = v.plaza_r + 4.0
			var prev_in = false
			while rad <= v.bound_r - 5.5:
				var q = Vector2(v.x, v.z) + dir * rad
				var qy = height(q.x, q.y)
				var in_w = wheat_at(q.x, q.y, qy)
				if in_w and not prev_in:
					edge_r = rad - 0.6
					break
				prev_in = in_w
				rad += 1.5
			if edge_r < 0.0:
				continue
			var anchor = Vector2(v.x, v.z) + dir * edge_r
			var far_enough = true
			for f in fences:
				if anchor.distance_to(Vector2(f.x, f.z)) < 5.5:
					far_enough = false
					break
			if not far_enough:
				continue
			var run: Array = []
			for k in range(-1, 2):
				var p = anchor + tan2 * (float(k) * FENCE_STEP)
				var fpt = p + dir * 1.2
				if not wheat_at(fpt.x, fpt.y, height(fpt.x, fpt.y)):
					continue
				var y = _fence_seg_ok(v, p, tan2, fences, scarecrow, has_scarecrow)
				if y > -1e8:
					run.append({"id": 14, "x": p.x, "y": y, "z": p.y, "yaw": yaw})
			if run.size() >= 2:
				for item in run:
					fences.append(item)
				sheaf_hints.append(anchor + dir * 2.2)

	# Assign occasional broken weathered rails deterministically.
	var broken = 0
	var prev_broken = false
	for i in fences.size():
		if not prev_broken and rng.randf() < 0.22:
			fences[i].id = 15
			broken += 1
			prev_broken = true
		else:
			prev_broken = false
	if broken == 0 and fences.size() >= 3:
		fences[rng.randi_range(1, fences.size() - 1)].id = 15

	# 3. Tied wheat sheaf clusters on stable ground near field edges.
	for a_idx in 24:
		var ang = TAU * float(a_idx) / 24.0
		var dir = Vector2(cos(ang), sin(ang))
		var rad = v.plaza_r + 5.0
		while rad <= v.bound_r - 5.0:
			var q = Vector2(v.x, v.z) + dir * rad
			var qy = height(q.x, q.y)
			if wheat_at(q.x, q.y, qy):
				sheaf_hints.append(q + dir * 1.2)
				break
			rad += 2.0

	var sheaves: Array = []
	var cluster_centers: Array[Vector2] = []
	for hint in sheaf_hints:
		if cluster_centers.size() >= 2:
			break
		var c: Vector2 = hint
		var too_close = false
		for cc in cluster_centers:
			if c.distance_to(cc) < 10.0:
				too_close = true
				break
		if too_close:
			continue
		var cy = height(c.x, c.y)
		if pasture(c.x, c.y, cy, 0.0).x <= 0.35:
			continue
		var base_ang = rng.randf() * TAU
		var group: Array = []
		for k in 3:
			var a = base_ang + TAU * float(k) / 3.0 + rng.randf_range(-0.18, 0.18)
			var sp = c + Vector2(cos(a), sin(a)) * 0.88
			var sy = _sheaf_ok(v, sp, fences, sheaves + group, scarecrow, has_scarecrow)
			if sy > -1e8:
				group.append({"id": 16, "x": sp.x, "y": sy, "z": sp.y, "yaw": rng.randf() * TAU})
		if group.size() >= 2:
			for s in group:
				sheaves.append(s)
			cluster_centers.append(c)

	return fences + sheaves

func _sow(b, v: Dictionary, lod: int, density: float) -> void:
	# One shared candidate per village, owned by the chunk containing its base.
	var scarecrow_pos = Vector2.ZERO
	var has_scarecrow = false
	for i in 48:
		var d = Vector2.from_angle(i * TAU / 48.0) * v.bound_r * 0.67
		var x = v.x + d.x
		var z = v.z + d.y
		var y = height(x, z)
		if pasture(x, z, y, 0.0).x < 0.95 or villages.clears_point(v, x, z, 1.0) or path(x, z) >= 0.15 or slope(x, z).y < MIN_WHEAT_UP:
			continue
		scarecrow_pos = Vector2(x, z)
		has_scarecrow = true
		if x >= b.cx - 24 and x < b.cx + 24 and z >= b.cz - 24 and z < b.cz + 24:
			b.place("Villages", 11, x, z, 1.0, atan2(-d.x, -d.y), lod, y)
		break
	var farm = _plan_farm_details(v, scarecrow_pos, has_scarecrow)
	var local_sheaves: Array[Vector2] = []
	for item in farm:
		var ix: float = item.x
		var iz: float = item.z
		if item.id == 16 and absf(ix - b.cx) < 25.0 and absf(iz - b.cz) < 25.0:
			local_sheaves.append(Vector2(ix, iz))
		if ix >= b.cx - 24.0 and ix < b.cx + 24.0 and iz >= b.cz - 24.0 and iz < b.cz + 24.0:
			if not b.in_channel(Vector3(ix - b.cx, item.y, iz - b.cz)):
				b.place("Villages", item.id, ix, iz, 1.0, item.yaw, lod, item.y)
	# World-aligned rows keep their phase across 48 m edges and quality settings.
	var level = int(lod > 0 or density < 0.7)
	for j in 64:
		var z = b.cz - 24.0 + (j + 0.5) * 0.75
		for i in 64:
			var x = b.cx - 24.0 + (i + 0.5) * 0.75
			if pasture(x, z, v.y, 0.0).x <= 0.48 or villages.clears_point(v, x, z, -0.6):
				continue
			var y = height(x, z)
			if not wheat_at(x, z, y) or path(x, z) > 0.28 or b.in_channel(Vector3(x - b.cx, y, z - b.cz)):
				continue
			var under_sheaf = false
			for sp in local_sheaves:
				if (x - sp.x) * (x - sp.x) + (z - sp.y) * (z - sp.y) < 0.64:
					under_sheaf = true
					break
			if under_sheaf:
				continue
			var scale = 1.0 + 0.09 * sin(x * 7.3 + z * 12.7)
			b.place("Meadow", 5, x, z, scale, 0.0, level, y)
	for key in b.objects:
		if key[0] != "Meadow" or key[1] != 5:
			continue
		var buffer = PackedFloat32Array()
		for t in b.objects[key]:
			var s = t.basis.x.x
			var p = t.origin
			buffer.append_array(PackedFloat32Array([s,0,0,p.x, 0,s,0,p.y, 0,0,s,p.z, 1,0,0,4]))
		b.blades[key] = buffer

func populate(b, lod: int, density: float, footprints_only = false):
	super(b, lod, density, footprints_only)
	var v = villages.at(b.cx, b.cz)
	if v.is_empty():
		return
	var dist = Vector2(b.cx - v.x, b.cz - v.z).length()
	if dist > v.bound_r + 36.0:
		return
	_apply_village(b, v, lod, footprints_only)
	if not footprints_only and lod <= 1:
		_sow(b, v, lod, density)

func _apply_village(b, v: Dictionary, lod: int, footprints_only: bool) -> void:
	var cx: float = b.cx
	var cz: float = b.cz
	var b_r2: float = v.bound_r2

	# 1. Remove conflicting natural relics, trees, rocks, and ground cover inside village clearings,
	#    and snap surviving objects on the smooth blend apron onto the graded village terrain.
	var kept_rings = []
	for rpos in b.rings:
		var rx = cx + rpos.x
		var rz = cz + rpos.z
		var d2 = (rx - v.x) * (rx - v.x) + (rz - v.z) * (rz - v.z)
		if d2 > b_r2:
			kept_rings.append(rpos)
	b.rings = kept_rings

	# Pre-register village building footprints for smooth grass boundary parting.
	for item in v.items:
		var fp: Vector2 = Villages.FOOTPRINTS[item.id]
		var sz: float = item.get("sz", 1.0)
		var lx = item.x - cx
		var lz = item.z - cz
		var reach = 28.0 + fp.y * item.s * sz
		if absf(lx) < reach and absf(lz) < reach:
			b.footprints.append([Vector3(lx, item.y, lz), fp.x * item.s, fp.y * item.s * sz, item.yaw])

	for key in b.objects.keys():
		var group: String = key[0]
		if group == "Villages":
			continue
		var kept = []
		var grass_buf = PackedFloat32Array()
		var is_meadow = group == "Meadow"
		var old_buf: PackedFloat32Array = b.blades.get(key, PackedFloat32Array()) if is_meadow else PackedFloat32Array()
		var transforms = b.objects[key]
		for j in transforms.size():
			var t: Transform3D = transforms[j]
			var p: Vector3 = t.origin
			var wx = cx + p.x
			var wz = cz + p.z
			var dx = wx - v.x
			var dz = wz - v.z
			var in_zone = dx * dx + dz * dz <= b_r2
			if in_zone:
				if group == "Relics":
					continue
				var extra = 1.2 if group == "Trees" else (0.55 if group == "Stone" else 0.25)
				if villages.clears_point(v, wx, wz, extra):
					continue
				if group in ["Meadow", "Wildflowers", "Forage"] and path(wx, wz) > 0.34:
					continue
				var ground = height(wx, wz)
				var dh = ground - base_height(wx, wz)
				if (pasture(wx, wz, ground, 0.0).x > 0.48 or pasture(wx, wz, p.y + dh, 0.0).x > 0.48) and slope(wx, wz).y >= MIN_WHEAT_UP:
					continue
				if absf(dh) > 1e-4:
					var old_p = p
					p = Vector3(p.x, p.y + dh, p.z)
					t = Transform3D(t.basis, p)
					if b.original.has(old_p):
						b.original[p] = b.original[old_p]
						b.original.erase(old_p)
					if b.roles.has(old_p):
						b.roles[p] = b.roles[old_p]
						b.roles.erase(old_p)
				if is_meadow and not b.clear_of(p, 0.14):
					continue
			kept.append(t)
			if is_meadow:
				if not in_zone and (j + 1) * 16 <= old_buf.size():
					grass_buf.append_array(old_buf.slice(j * 16, (j + 1) * 16))
				else:
					var bs = t.basis
					var bd = b.boundary
					grass_buf.append_array(PackedFloat32Array([
						bs.x.x, bs.y.x, bs.z.x, p.x,
						bs.x.y, bs.y.y, bs.z.y, p.y,
						bs.x.z, bs.y.z, bs.z.z, p.z,
						pasture(wx, wz, p.y, hue(wx, wz)).x, bd.x, bd.y, bd.z
					]))
		if kept.is_empty():
			b.objects.erase(key)
			b.blades.erase(key)
		else:
			b.objects[key] = kept
			if is_meadow:
				b.blades[key] = grass_buf

	# 2. Place village buildings and street props strictly owned by this 48 m chunk.
	for item in v.items:
		var ix: float = item.x
		var iz: float = item.z
		if ix < cx - 24.0 or ix >= cx + 24.0 or iz < cz - 24.0 or iz >= cz + 24.0:
			continue
		var major: bool = item.major
		var sz: float = item.get("sz", 1.0)
		if footprints_only:
			if not major:
				continue
			b.place("Villages", item.id, ix, iz, item.s, item.yaw, 2, item.y, "", sz)
			continue
		if major:
			if lod > 3:
				continue
			b.place("Villages", item.id, ix, iz, item.s, item.yaw, mini(lod, 2), item.y, "", sz)
		else:
			if lod > 1:
				continue
			b.place("Villages", item.id, ix, iz, item.s, item.yaw, mini(lod, 1), item.y, "", sz)
