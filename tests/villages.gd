extends SceneTree
## Headless verification for Highland Villages:
## mesh kit & LODs, determinism, grove preservation, 48 m seam continuity,
## single-chunk ownership, vegetation clearing, bell registration and quality invariance.

const Atlas = preload("res://world/atlas.gd")
const Highlands = preload("res://world/highlands.gd")
const Settlements = preload("res://world/settlements.gd")
const Villages = preload("res://world/villages.gd")
const Batch = preload("res://world/batch.gd")
const Catalog = preload("res://catalog.gd")

var failures = 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)

func _tri_count(m: Mesh) -> int:
	var n = 0
	for s in m.get_surface_count():
		var a = m.surface_get_arrays(s)
		n += (a[0].size() if a[Mesh.ARRAY_INDEX] == null else a[Mesh.ARRAY_INDEX].size()) / 3
	return n

func _init() -> void:
	# 1. Catalog mesh kit, LOD monotonicity, and surface-0 trimesh collision
	var lib = Catalog.new()
	check(lib.groups.has("Villages") and lib.groups.Villages.size() == 20, "20 village kit pieces registered")
	check(lib.groups.Villages[17] == "Farmer cottage" and lib.groups.Villages[18] == "Fisher cottage" and lib.groups.Villages[19] == "Fishing dock", "role cottages and dock appended at IDs 17..19")
	check(Villages.FOOTPRINTS.size() == lib.groups.Villages.size(), "village footprints match catalog size")
	check(lib.mesh("Meadow", 5).get_aabb().size.y > 1.0, "wheat has tall stalks and ears")
	check("cull_disabled" in lib.mesh("Villages", 0).surface_get_material(0).shader.code, "pavilion is visible from below")
	var kit_ok = true
	for id in lib.groups.Villages.size():
		var t0 = _tri_count(lib.mesh("Villages", id, 0))
		var t1 = _tri_count(lib.mesh("Villages", id, 1))
		var t2 = _tri_count(lib.mesh("Villages", id, 2))
		var m0 = lib.mesh("Villages", id, 0)
		var col_surf = ArrayMesh.new()
		col_surf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m0.surface_get_arrays(0))
		var faces = col_surf.create_trimesh_shape().get_faces().size()
		if t0 <= 0 or t1 <= 0 or t2 <= 0 or t0 < t1 or t1 < t2 or faces <= 0:
			kit_ok = false
			print("  bad village kit id=", id, " tris=", [t0, t1, t2], " col_faces=", faces)
	check(kit_ok, "all village meshes build across LOD 0..2 with valid surface-0 collision")
	var river = Settlements.new(5)
	var hamlet = river.villages.nearest(0., 0.)
	var bridges = hamlet.items.filter(func(item): return item.id == 12)
	check(bridges.size() == 1, "seed 5 village plans one main inlet bridge (%d)" % bridges.size())
	var emitted_bridges = []
	var s5_ci0 = floori((hamlet.x - hamlet.bound_r) / 48.0)
	var s5_ci1 = ceili((hamlet.x + hamlet.bound_r) / 48.0)
	var s5_cj0 = floori((hamlet.z - hamlet.bound_r) / 48.0)
	var s5_cj1 = ceili((hamlet.z + hamlet.bound_r) / 48.0)
	for cj in range(s5_cj0, s5_cj1 + 1):
		for ci in range(s5_ci0, s5_ci1 + 1):
			var b5 = Batch.new(river, ci * 48.0, cj * 48.0)
			river.populate(b5, 1, 1.0)
			if b5.objects.has(["Villages", 12, 1]):
				for t in b5.objects[["Villages", 12, 1]]:
					emitted_bridges.append(Vector3(b5.cx + t.origin.x, t.origin.y, b5.cz + t.origin.z))
	check(emitted_bridges.size() == 1, "seed 5 emits exactly 1 bridge across village chunks, no arbitrary rill bridges (%d)" % emitted_bridges.size())
	if bridges.size() == 1:
		var bridge = bridges[0]
		var sz: float = bridge.get("sz", 1.0)
		var axis = Vector2(sin(bridge.yaw), cos(bridge.yaw))
		check(river.height(bridge.x, bridge.z) <= 0.0, "seed 5 bridge center spans basin water (h=%.2f)" % river.height(bridge.x, bridge.z))
		var lookouts = hamlet.items.filter(func(item): return item.id == 13)
		if not lookouts.is_empty():
			var b2 = Vector2(bridge.x, bridge.z)
			var to_village = (Vector2(hamlet.x, hamlet.z) - b2).dot(axis)
			var to_lookout = (Vector2(lookouts[0].x, lookouts[0].z) - b2).dot(axis)
			check(to_village * to_lookout < 0.0, "seed 5 bridge joins village core and lookout on opposite banks")
		for direction in [-1, 1]:
			var lip = Vector2(bridge.x, bridge.z) + axis * direction * 3.0 * sz
			var toe = Vector2(bridge.x, bridge.z) + axis * direction * 4.8 * sz
			check(river.height(toe.x, toe.y) >= bridge.y - 0.82, "bridge ramp reaches bank %d" % direction)
			check(river.path(lip.x, lip.y) > 0.35, "bridge end %d connects to village walk path" % direction)

	# 2. Grove & Highlands preservation
	var s74 = Settlements.new(74)
	var h74 = Highlands.new(74)
	var a74 = Atlas.new(74)
	check(s74.villages.get_cell(0, 0).is_empty(), "central Sunlake Grove cell stays village-free")
	for p in [[0.0, 9.0], [88.0, -329.0], [138.0, -21.0], [768.0, 0.0]]:
		check(s74.height(p[0], p[1]) == a74.height(p[0], p[1]), "protected point retained %s" % [p])
	check(absf(s74.height(-2841754.0, 3318367.0) - h74.height(-2841754.0, 3318367.0)) < 0.01, "distant massif preserved")

	# 3. Multi-seed discoverability & determinism
	var seeds = [74, 142, 614, 1024, 9001]
	var near_ok = true
	var centers = []
	for sd in seeds:
		var fld = Settlements.new(sd)
		var v = fld.villages.nearest(0.0, 0.0, 3)
		if v.is_empty():
			near_ok = false
			print("  no nearby village for seed ", sd)
		else:
			var dist = Vector2(v.x, v.z).length()
			print("  seed %d nearest village at (%.1f, %.1f) dist=%.0f m buildings=%d roads=%d items=%d region=%s" % [
				sd, v.x, v.z, dist, v.buildings, v.roads.size(), v.items.size(), fld.region(v.x, v.z)
			])
			centers.append(Vector2(v.x, v.z))
			if dist < 300.0 or v.buildings < 3:
				near_ok = false
	check(near_ok, "all 5 test seeds produce valid nearby Highland Hamlets")
	check(centers.size() >= 2 and centers[0].distance_to(centers[1]) > 10.0, "distinct seeds produce distinct village sites")

	# Determinism on seed 74
	var v74 = s74.villages.nearest(0.0, 0.0, 3)
	var s74_b = Settlements.new(74)
	var v74_b = s74_b.villages.at(v74.x, v74.z)
	check(v74.x == v74_b.x and v74.z == v74_b.z and v74.items.size() == v74_b.items.size(), "village plan deterministic across instances")
	check(s74.region(v74.x, v74.z).ends_with("Hamlet"), "village center reports Hamlet region: " + s74.region(v74.x, v74.z))
	check(s74.path(v74.x, v74.z) > 0.75, "town square plaza paints terrain path")
	var green = false
	var gold = false
	for dz in range(-60, 61, 3):
		for dx in range(-60, 61, 3):
			var x = v74.x + dx
			var z = v74.z + dz
			var color = Batch.ground_color(s74, x, z, s74.height(x, z))
			if color.a < 0.1 and color.r < 0.2:
				green = green or color.g < 0.1
				gold = gold or color.g > 0.9
	check(green and gold, "green pasture and gold fields flank the lanes")
	check(Batch.ground_color(s74, 0., 9., s74.height(0., 9.)).a == 1., "no cultivation in Sunlake Grove")
	if not v74.roads.is_empty():
		var r0 = v74.roads[0]
		var rmid = (r0.a + r0.b) * 0.5
		check(s74.path(rmid.x, rmid.y) > 0.55, "village road paints terrain path")

	# 4. Exact 48 m chunk seam heights & normals RIGHT ACROSS the village
	var ci0 = floori((v74.x - v74.bound_r) / 48.0)
	var ci1 = ceili((v74.x + v74.bound_r) / 48.0)
	var cj0 = floori((v74.z - v74.bound_r) / 48.0)
	var cj1 = ceili((v74.z + v74.bound_r) / 48.0)
	var grids = {}
	var t_start = Time.get_ticks_usec()
	for cj in range(cj0, cj1 + 1):
		for ci in range(ci0, ci1 + 1):
			grids[Vector2i(ci, cj)] = Batch.new(s74, ci * 48.0, cj * 48.0).ground(24.0, 80, true)
	var ground_ms = float(Time.get_ticks_usec() - t_start) * 0.001 / float(grids.size())
	print("  village LOD0 ground avg=%.2f ms/chunk (%d chunks)" % [ground_ms, grids.size()])
	var seam_ok = true
	for cj in range(cj0, cj1 + 1):
		for ci in range(ci0, ci1):
			var left = grids[Vector2i(ci, cj)]
			var right = grids[Vector2i(ci + 1, cj)]
			for j in 83:
				if left[0][j * 83 + 81].y != right[0][j * 83 + 1].y or left[1][j * 83 + 81] != right[1][j * 83 + 1] or left[Mesh.ARRAY_COLOR][j * 83 + 81] != right[Mesh.ARRAY_COLOR][j * 83 + 1]:
					seam_ok = false
					break
	for cj in range(cj0, cj1):
		for ci in range(ci0, ci1 + 1):
			var north = grids[Vector2i(ci, cj)]
			var south = grids[Vector2i(ci, cj + 1)]
			for i in 83:
				if north[0][81 * 83 + i].y != south[0][1 * 83 + i].y or north[1][81 * 83 + i] != south[1][1 * 83 + i] or north[Mesh.ARRAY_COLOR][81 * 83 + i] != south[Mesh.ARRAY_COLOR][1 * 83 + i]:
					seam_ok = false
					break
	check(seam_ok, "exact 83 shared edge heights, normals and colors across all village 48 m chunk seams")

	# Continuity across the village pads & roads
	var max_span = 0.0
	for k in 200:
		var px = v74.x - v74.bound_r + (v74.bound_r * 2.0) * float(k) / 199.0
		var pz = v74.z + sin(float(k) * 0.37) * (v74.bound_r * 0.6)
		max_span = maxf(max_span, absf(s74.height(px + 0.001, pz) - s74.height(px - 0.001, pz)))
	check(max_span < 0.08, "C1 height continuity across village pads (max 2 mm span %.6f m)" % max_span)

	# 5. Exact single-chunk item ownership, bell ring registration, clearing & quality invariance
	var emitted = 0
	var scarecrows = 0
	var wheat = 0
	var steep_wheat = 0
	var weeds = 0
	var buffers_ok = true
	var bell_rings = 0
	var tree_clashes = 0
	var relic_clashes = 0
	var qual_ok = true
	var major_lod3 = 0
	for cj in range(cj0 - 1, cj1 + 2):
		for ci in range(ci0 - 1, ci1 + 2):
			var bx = ci * 48.0
			var bz = cj * 48.0
			var b_lo = Batch.new(s74, bx, bz)
			var b_hi = Batch.new(Settlements.new(74), bx, bz)
			s74.populate(b_lo, 0, 0.45)
			b_hi.field.populate(b_hi, 0, 1.12)
			for key in b_lo.objects:
				if key[0] == "Meadow" and key[1] == 5:
					wheat += b_lo.objects[key].size()
					for stem in b_lo.objects[key]:
						if s74.slope(bx + stem.origin.x, bz + stem.origin.z).y < Settlements.MIN_WHEAT_UP:
							steep_wheat += 1
					buffers_ok = buffers_ok and b_lo.blades[key].size() == 16 * b_lo.objects[key].size()
				elif key[0] in ["Meadow", "Wildflowers", "Forage", "Trees"]:
					for t in b_lo.objects[key]:
						var pos = t.origin
						if s74.wheat_at(bx + pos.x, bz + pos.z, pos.y):
							weeds += 1
				if key[0] != "Meadow" and b_lo.objects[key] != b_hi.objects.get(key):
					qual_ok = false
				if key[0] == "Villages" and key[1] == 11:
					scarecrows += b_lo.objects[key].size()
				elif key[0] == "Villages" and key[1] in [14, 15, 16]:
					pass
				elif key[0] == "Villages" and key[1] != 12:
					emitted += b_lo.objects[key].size()
				elif key[0] == "Trees":
					for t in b_lo.objects[key]:
						if s74.villages.clears_point(v74, bx + t.origin.x, bz + t.origin.z, 0.5):
							tree_clashes += 1
				elif key[0] == "Relics":
					for t in b_lo.objects[key]:
						var dx = bx + t.origin.x - v74.x
						var dz = bz + t.origin.z - v74.z
						if dx * dx + dz * dz <= v74.bound_r2:
							relic_clashes += 1
			for rpos in b_lo.rings:
				var dx = bx + rpos.x - v74.x
				var dz = bz + rpos.z - v74.z
				if dx * dx + dz * dz < 4.0:
					bell_rings += 1
			var b3 = Batch.new(s74, bx, bz)
			s74.populate(b3, 3, 1.0)
			for key in b3.objects:
				if key[0] == "Villages":
					major_lod3 += b3.objects[key].size()

	check(wheat > 0 and buffers_ok and weeds == 0, "wheat clumps %d, stray plants %d, valid buffers %s" % [wheat, weeds, buffers_ok])
	check(scarecrows == 1, "one scarecrow in seed 74 village")
	check(steep_wheat == 0, "no wheat on steep slopes")
	check(v74.items.filter(func(item): return item.id == 13).size() == 1, "one independent hill lookout")
	check(emitted == v74.items.size(), "single-chunk ownership exact (%d / %d items)" % [emitted, v74.items.size()])
	check(bell_rings == 1, "village Bell Pavilion registers 1 awakenable bell ring (%d)" % bell_rings)
	check(tree_clashes == 0 and relic_clashes == 0, "no trees (%d) or natural relics (%d) overlap village" % [tree_clashes, relic_clashes])
	check(qual_ok, "village and surrounding objects are quality-independent")
	check(major_lod3 == v74.buildings + 1, "major village buildings visible at flight LOD 3 (%d / %d)" % [major_lod3, v74.buildings + 1])

	# 6. Dry ravine vs gentle dry valley deterministic bridge routing fixtures
	var ravine_f = _RavineField.new(17.0, 6.0, 2.2)
	var ravine_v = Villages.new(ravine_f, 1)
	var ravine_plan = _make_bridge_fixture_plan(26.0)
	ravine_v._plan_bridges(ravine_f, ravine_plan)
	var ravine_bridges = ravine_plan.items.filter(func(item): return item.id == 12)
	check(ravine_bridges.size() == 1, "dry ravine fixture plans one bridge (%d)" % ravine_bridges.size())
	if ravine_bridges.size() == 1:
		var rb = ravine_bridges[0]
		check(rb.y > 18.0 and rb.y < 24.0, "dry ravine bridge deck sits above ravine floor and below rim (y=%.2f)" % rb.y)
		check(ravine_plan.entries.size() == 1 and ravine_plan.roads.size() == 2, "dry ravine bridge connects via entry and road (%d entries, %d roads)" % [ravine_plan.entries.size(), ravine_plan.roads.size()])
		var ravine_plan_b = _make_bridge_fixture_plan(26.0)
		ravine_v._plan_bridges(ravine_f, ravine_plan_b)
		var rb_b = ravine_plan_b.items.filter(func(item): return item.id == 12)
		check(rb_b.size() == 1 and rb_b[0].x == rb.x and rb_b[0].y == rb.y and rb_b[0].z == rb.z and rb_b[0].sz == rb.sz, "dry ravine bridge routing is deterministic")

	var valley_f = _RavineField.new(20.8, 2.4, 5.5)
	var valley_v = Villages.new(valley_f, 1)
	var valley_plan = _make_bridge_fixture_plan(34.0)
	valley_v._plan_bridges(valley_f, valley_plan)
	var valley_bridges = valley_plan.items.filter(func(item): return item.id == 12)
	check(valley_bridges.is_empty(), "gentle dry valley fixture rejects bridge (%d)" % valley_bridges.size())

	# 7. Seed 21 farm detail models, boundary runs, broken rails, sheaf stacks & ravine bridge preservation
	var s21 = Settlements.new(21)
	var s21_b = Settlements.new(21)
	var v21 = s21.villages.nearest(0.0, 0.0, 3)
	check(not v21.is_empty(), "seed 21 has a nearby Highland Hamlet")
	if not v21.is_empty():
		var b21 = v21.items.filter(func(item): return item.id == 12)
		check(b21.size() == 1 and absf(b21[0].x - 529.52) < 0.1 and absf(b21[0].z + 22.75) < 0.1, "seed 21 ravine bridge preserved (%d)" % b21.size())
		var f21_intact: Array = []
		var f21_broken: Array = []
		var f21_sheaves: Array = []
		var s21_det_ok = true
		var s21_qual_ok = true
		var s21_ci0 = floori((v21.x - v21.bound_r) / 48.0)
		var s21_ci1 = ceili((v21.x + v21.bound_r) / 48.0)
		var s21_cj0 = floori((v21.z - v21.bound_r) / 48.0)
		var s21_cj1 = ceili((v21.z + v21.bound_r) / 48.0)
		for cj in range(s21_cj0, s21_cj1 + 1):
			for ci in range(s21_ci0, s21_ci1 + 1):
				var bx = ci * 48.0
				var bz = cj * 48.0
				var ba = Batch.new(s21, bx, bz)
				var bb = Batch.new(s21_b, bx, bz)
				var bq = Batch.new(s21, bx, bz)
				s21.populate(ba, 0, 1.0)
				s21_b.populate(bb, 0, 1.0)
				s21.populate(bq, 0, 0.45)
				for fid in [14, 15, 16]:
					var key = ["Villages", fid, 0]
					if ba.objects.get(key) != bb.objects.get(key):
						s21_det_ok = false
					if ba.objects.get(key) != bq.objects.get(key):
						s21_qual_ok = false
					for t in ba.objects.get(key, []):
						var wpos = Vector3(bx + t.origin.x, t.origin.y, bz + t.origin.z)
						var rec = {"pos": wpos, "yaw": atan2(t.basis.z.x, t.basis.z.z), "id": fid}
						if fid == 14:
							f21_intact.append(rec)
						elif fid == 15:
							f21_broken.append(rec)
						else:
							f21_sheaves.append(rec)
		var f21_all_fences = f21_intact + f21_broken
		print("  seed 21 farm details: intact_fences=%d broken_fences=%d sheaves=%d" % [f21_intact.size(), f21_broken.size(), f21_sheaves.size()])
		check(f21_intact.size() >= 3 and f21_broken.size() >= 1 and f21_sheaves.size() >= 2, "seed 21 emits intact fences, broken fences, and wheat sheaves")
		check(s21_det_ok and s21_qual_ok, "seed 21 farm details are deterministic and quality-independent")
		var contiguous_pairs = 0
		var fence_safe = true
		for i in f21_all_fences.size():
			var p: Vector3 = f21_all_fences[i].pos
			if p.y <= 1.1 or s21.path(p.x, p.z) >= 0.25 or s21.slope(p.x, p.z).y < 0.93 or s21.villages.clears_point(v21, p.x, p.z, -0.45):
				fence_safe = false
			for j in range(i + 1, f21_all_fences.size()):
				var d = Vector2(p.x - f21_all_fences[j].pos.x, p.z - f21_all_fences[j].pos.z).length()
				if d >= 1.9 and d <= 2.7:
					contiguous_pairs += 1
		check(contiguous_pairs >= 2, "seed 21 forms contiguous boundary fence runs (%d adjacent pairs)" % contiguous_pairs)
		check(fence_safe, "seed 21 fences stay clear of roads, porches, bridges, water and steep slopes")
		var sheaf_safe = true
		var sheaf_grouped = false
		for i in f21_sheaves.size():
			var p: Vector3 = f21_sheaves[i].pos
			if p.y <= 1.1 or s21.path(p.x, p.z) >= 0.20 or s21.slope(p.x, p.z).y < Settlements.MIN_WHEAT_UP or s21.villages.clears_point(v21, p.x, p.z, 0.0):
				sheaf_safe = false
			for j in range(i + 1, f21_sheaves.size()):
				var d = Vector2(p.x - f21_sheaves[j].pos.x, p.z - f21_sheaves[j].pos.z).length()
				if d >= 1.1 and d <= 2.8:
					sheaf_grouped = true
		check(sheaf_safe, "seed 21 wheat sheaves sit on stable ground clear of roads, porches, bridges and water")
		check(sheaf_grouped, "seed 21 wheat sheaves are grouped together near the field edge")

	# 8. Role-aware farmer/fisher homes, walkable docks, and prosperity-driven stalls
	var dock_mesh = lib.mesh("Villages", 19, 0)
	var dock_verts: PackedVector3Array = dock_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var dock_has_deck = false
	var dock_has_piling = false
	for vtx in dock_verts:
		if absf(vtx.y) < 0.05 and vtx.z > 2.5:
			dock_has_deck = true
		if vtx.y < -5.0:
			dock_has_piling = true
	check(dock_has_deck and dock_has_piling, "fishing dock surface-0 has walkable pier deck and deep pilings")

	# Decorative fences (14, 15) must have no collision bodies; role homes & docks (17..19) remain solid
	var col_batch = Batch.new(s21, 0.0, 0.0)
	col_batch.place("Villages", 14, 0.0, 0.0, 1.0, 0.0, 0, 2.0)
	col_batch.place("Villages", 15, 4.0, 0.0, 1.0, 0.0, 0, 2.0)
	col_batch.place("Villages", 17, 12.0, 0.0, 1.0, 0.0, 0, 2.0)
	col_batch.place("Villages", 18, 22.0, 0.0, 1.0, 0.0, 0, 2.0)
	col_batch.place("Villages", 19, 32.0, 0.0, 1.0, 0.0, 0, 2.0)
	var col_root = Node3D.new()
	col_batch.add_models(col_root, lib, true)
	var solid_ids: Array[int] = []
	for child in col_root.get_children():
		if child is StaticBody3D:
			var parts = str(child.get_meta("key", "")).split(":")
			if parts.size() >= 4 and parts[2] == "Villages":
				solid_ids.append(int(parts[3]))
	col_root.free()
	check(14 not in solid_ids and 15 not in solid_ids, "decorative field fences (14, 15) omit collision bodies")
	check(17 in solid_ids and 18 in solid_ids and 19 in solid_ids, "farmer/fisher cottages and fishing dock (17..19) attach collision bodies")

	# Dry villages must have zero docks and zero fisher homes
	var s13 = Settlements.new(13)
	var v13 = s13.villages.nearest(0.0, 0.0, 3)
	check(not v13.is_empty(), "seed 13 has a dry farming village")
	if not v13.is_empty():
		var d13 = v13.items.filter(func(it): return it.id == 19)
		var f13 = v13.items.filter(func(it): return it.id == 18)
		var farm13 = v13.items.filter(func(it): return it.id == 17)
		check(v13.get("water_capacity", -1.0) == 0.0 and v13.get("docks", -1) == 0 and d13.is_empty() and f13.is_empty(), "dry village (seed 13) has no docks or fisher homes")
		check(v13.get("wheat_area", 0.0) > 1000.0 and farm13.size() >= 2 and v13.get("occupations", {}).get("farmer", 0) == farm13.size(), "high-wheat dry village (seed 13) scales farmer homes (%d)" % farm13.size())
		var farmer_near_wheat = true
		for fh in farm13:
			if fh.get("role", "") != "farmer":
				farmer_near_wheat = false
			var found_w = false
			for dz in range(-24, 25, 4):
				for dx in range(-24, 25, 4):
					var wx = fh.x + dx
					var wz = fh.z + dz
					if s13.wheat_at(wx, wz, s13.height(wx, wz)):
						found_w = true
						break
				if found_w:
					break
			if not found_w:
				farmer_near_wheat = false
		check(farmer_near_wheat, "seed 13 farmer homes are tagged and near planted wheat")

	var s15 = Settlements.new(15)
	var v15 = s15.villages.nearest(0.0, 0.0, 3)
	if not v15.is_empty():
		check(v15.get("docks", -1) == 0 and v15.get("occupations", {}).get("fisher", -1) == 0, "dry upland village (seed 15) has no docks or fisher homes")
		check(v13.get("occupations", {}).get("farmer", 0) > v15.get("occupations", {}).get("farmer", 0), "more wheat land yields more farmer homes (seed 13=%d > seed 15=%d)" % [v13.get("occupations", {}).get("farmer", 0), v15.get("occupations", {}).get("farmer", 0)])

	# Waterfront village (seed 18) must plan walkable docks over actual water and fisher homes
	var s18 = Settlements.new(18)
	var v18 = s18.villages.nearest(0.0, 0.0, 3)
	check(not v18.is_empty(), "seed 18 has a waterfront village")
	if not v18.is_empty():
		var d18 = v18.items.filter(func(it): return it.id == 19)
		var fish18 = v18.items.filter(func(it): return it.id == 18)
		var st18 = v18.items.filter(func(it): return it.id == 6)
		print("  seed 18 waterfront: pos=(%.1f,%.1f) water_cap=%.1f docks=%d fishers=%d farmers=%d stalls=%d prosperity=%.2f" % [
			v18.x, v18.z, v18.get("water_capacity", 0.0), d18.size(), fish18.size(),
			v18.get("occupations", {}).get("farmer", 0), st18.size(), v18.get("prosperity", 0.0)
		])
		check(v18.get("water_capacity", 0.0) > 0.0 and d18.size() >= 1 and v18.get("docks", 0) == d18.size(), "waterfront village (seed 18) plans docks (%d)" % d18.size())
		check(fish18.size() >= 1 and v18.get("occupations", {}).get("fisher", 0) == fish18.size(), "waterfront village (seed 18) plans fisher homes (%d)" % fish18.size())
		var docks_valid = not d18.is_empty()
		for dk in d18:
			var fwd = Vector2(sin(dk.yaw), cos(dk.yaw))
			var tip = Vector2(dk.x, dk.z) + fwd * 3.2
			var shore = Vector2(dk.x, dk.z) - fwd * 3.8
			var tip_h = s18.height(tip.x, tip.y)
			var shore_h = s18.height(shore.x, shore.y)
			if tip_h > 0.0 or shore_h < 0.25 or dk.y <= 0.3:
				docks_valid = false
				print("  invalid dock at (%.1f,%.1f) y=%.2f tip_h=%.2f shore_h=%.2f" % [dk.x, dk.z, dk.y, tip_h, shore_h])
		check(docks_valid, "seed 18 docks extend from dry shore over actual basin water")
		var stalls_tagged = not st18.is_empty()
		for st in st18:
			if st.get("role", "") != "merchant":
				stalls_tagged = false
		check(stalls_tagged and v18.get("occupations", {}).get("merchant", 0) == st18.size(), "seed 18 stalls are tagged merchant (%d)" % st18.size())

	# Deterministic synthetic fixtures: water capacity scaling & prosperity-driven stall scaling
	var dry_fix_f = _ShoreFixtureField.new(false, false, 0.0)
	var small_shore_f = _ShoreFixtureField.new(true, false, 0.2)
	var wide_shore_f = _ShoreFixtureField.new(true, true, 0.9)
	var dry_plan = _run_role_fixture(dry_fix_f)
	var small_plan = _run_role_fixture(small_shore_f)
	var wide_plan = _run_role_fixture(wide_shore_f)
	check(dry_plan.docks == 0 and dry_plan.occupations.fisher == 0, "fixture: dry village gets 0 docks and 0 fisher homes")
	check(small_plan.docks >= 1 and small_plan.occupations.fisher >= 1, "fixture: single shore gets dock and fisher home (%d docks, %d fishers)" % [small_plan.docks, small_plan.occupations.fisher])
	check(wide_plan.water_capacity > small_plan.water_capacity and wide_plan.docks > small_plan.docks and wide_plan.occupations.fisher > small_plan.occupations.fisher, "fixture: wider waterfront scales docks (%d>%d) and fishers (%d>%d)" % [wide_plan.docks, small_plan.docks, wide_plan.occupations.fisher, small_plan.occupations.fisher])
	check(wide_plan.prosperity > dry_plan.prosperity and wide_plan.occupations.merchant > dry_plan.occupations.merchant, "fixture: higher prosperity scales stalls (%d > %d)" % [wide_plan.occupations.merchant, dry_plan.occupations.merchant])

	# 9. Post-pad street-prop grounding & decorative fence pin-persistence
	var prop_grounded = true
	var prop_checked = 0
	var worst_drift = 0.0
	for sd in [5, 6, 10, 18, 23, 30]:
		var fld = Settlements.new(sd)
		var v = fld.villages.nearest(0.0, 0.0, 3)
		if v.is_empty():
			prop_grounded = false
			print("  no nearby village for grounding seed ", sd)
			continue
		for it in v.items:
			if it.id in [8, 9]:
				prop_checked += 1
				var gy = fld.height(it.x, it.z)
				var drift = absf(it.y - gy)
				worst_drift = maxf(worst_drift, drift)
				if drift >= 0.05:
					prop_grounded = false
					print("  seed %d prop id=%d drifted %.2f m (y=%.2f vs ground=%.2f)" % [sd, it.id, it.y - gy, it.y, gy])
	check(prop_checked > 0 and prop_grounded, "lantern posts and stone walls stay grounded after role pads across seeds 5/6/10/18/23/30 (checked=%d worst=%.3f m)" % [prop_checked, worst_drift])

	var pin_batch = Batch.new(s21, 0.0, 0.0)
	pin_batch.place("Villages", 14, 0.0, 0.0, 1.0, 0.0, 0, 2.0)
	pin_batch.place("Villages", 15, 4.0, 0.0, 1.0, 0.0, 0, 2.0)
	pin_batch.place("Stone", 0, 8.0, 0.0, 0.2, 0.0, 0, 2.0)
	var pin_root = Node3D.new()
	pin_batch.add_models(pin_root, lib, true, {}, [[0.0, 0.0], [4.0, 0.0], [8.0, 0.0]])
	var fence_bodies = 0
	var fence_hidden = 0
	var pebble_hidden = false
	for k in pin_batch.hidden_ids:
		var parts = str(k).split(":")
		if parts.size() >= 4 and parts[2] == "Villages" and int(parts[3]) in [14, 15]:
			fence_hidden += 1
		elif parts.size() >= 4 and parts[2] == "Stone" and int(parts[3]) == 0:
			pebble_hidden = true
	var scale_ok = true
	for child in pin_root.get_children():
		if child is StaticBody3D:
			fence_bodies += 1
		elif child is MultiMeshInstance3D and DisplayServer.get_name() != "headless":
			var mm: MultiMesh = child.multimesh
			for j in mm.instance_count:
				var tr = mm.get_instance_transform(j)
				var sc = tr.basis.x.length()
				if absf(tr.origin.x) < 0.5 or absf(tr.origin.x - 4.0) < 0.5:
					scale_ok = scale_ok and sc > 0.5
				elif absf(tr.origin.x - 8.0) < 0.5:
					scale_ok = scale_ok and sc < 0.01
	pin_root.free()
	check(fence_hidden == 0 and fence_bodies == 0 and pebble_hidden and scale_ok, "decorative fences (14, 15) stay visible and non-solid under garden pins while pebbles hide (fence_hidden=%d, bodies=%d, pebble_hidden=%s)" % [fence_hidden, fence_bodies, pebble_hidden])

	print("VILLAGES complete failures=", failures)
	quit(failures)

class _RavineField extends RefCounted:
	var center_x: float
	var depth: float
	var width: float

	func _init(cx: float, d: float, w: float) -> void:
		center_x = cx
		depth = d
		width = w

	func base_height(x: float, _z: float) -> float:
		var t = (x - center_x) / width
		return 24.0 - depth * exp(-t * t)

func _make_bridge_fixture_plan(lookout_x: float) -> Dictionary:
	return {
		"x": 0.0, "y": 24.0, "z": 0.0,
		"plaza_r": 6.0, "bound_r": 48.0, "bound_r2": 48.0 * 48.0,
		"pads": [],
		"roads": [Villages.new(null, 1)._make_road(Vector2(0.0, 0.0), Vector2(10.0, 0.0), 24.0, 24.0, 2.35)],
		"entries": [],
		"items": [
			{"id": 0, "x": 0.0, "y": 24.0, "z": 0.0, "yaw": 0.0, "s": 1.0, "major": true},
			{"id": 13, "x": lookout_x, "y": 24.0, "z": 0.0, "yaw": -PI * 0.5, "s": 1.0, "major": true},
		],
		"buildings": 1
	}

class _ShoreFixtureField extends RefCounted:
	var has_east_water: bool
	var has_west_water: bool
	var wheat_level: float

	func _init(east_w: bool, west_w: bool, wheat_l: float) -> void:
		has_east_water = east_w
		has_west_water = west_w
		wheat_level = wheat_l

	func base_height(x: float, z: float) -> float:
		var h = 1.2
		if has_east_water and x > 22.0 and absf(z) < (28.0 if has_west_water else 10.0):
			h = minf(h, 1.2 - (x - 22.0) * 0.32)
		if has_west_water and x < -22.0 and absf(z) < 28.0:
			h = minf(h, 1.2 - (-22.0 - x) * 0.32)
		if has_west_water and z > 22.0 and absf(x) < 28.0:
			h = minf(h, 1.2 - (z - 22.0) * 0.32)
		return maxf(h, -4.5)

	func pasture_in(_v: Dictionary, x: float, z: float, y: float, warmth: float) -> Vector2:
		if wheat_level <= 0.0 or y < 1.0:
			return Vector2(warmth, 1.0)
		var d = Vector2(x, z).length()
		if d > 12.0 and d < 42.0 and z < (10.0 if wheat_level > 0.5 else -12.0):
			return Vector2(0.85, 0.15)
		return Vector2(warmth, 1.0)

func _run_role_fixture(f) -> Dictionary:
	var v = Villages.new(f, 42)
	var roads = [
		v._make_road(Vector2(0.0, 0.0), Vector2(15.0, 0.0), 1.2, 1.2, 2.35),
		v._make_road(Vector2(0.0, 0.0), Vector2(-15.0, 0.0), 1.2, 1.2, 2.35),
		v._make_road(Vector2(0.0, 0.0), Vector2(0.0, 15.0), 1.2, 1.2, 2.35),
		v._make_road(Vector2(0.0, 0.0), Vector2(0.0, -15.0), 1.2, 1.2, 2.35),
	]
	var items = [
		{"id": 0, "x": 0.0, "y": 1.2, "z": 0.0, "yaw": 0.0, "s": 1.0, "major": true},
		{"id": 2, "x": 14.0, "y": 1.2, "z": -24.0, "yaw": 0.0, "s": 1.0, "major": true},
		{"id": 2, "x": -14.0, "y": 1.2, "z": -24.0, "yaw": 0.0, "s": 1.0, "major": true},
		{"id": 2, "x": 0.0, "y": 1.2, "z": -32.0, "yaw": 0.0, "s": 1.0, "major": true},
		{"id": 2, "x": -14.0, "y": 1.2, "z": 20.0, "yaw": 0.0, "s": 1.0, "major": true},
	]
	var occupied = [[Vector2(0.0, 0.0), 5.4]]
	for it in items:
		if it.id != 0:
			occupied.append([Vector2(it.x, it.z), 4.8])
	var open_sockets = [
		{"anchor": Vector2(7.0, 7.0), "dir": Vector2(0.707, 0.707), "yaw": -2.35, "near_center": true, "road_half": 1.5},
		{"anchor": Vector2(-7.0, -7.0), "dir": Vector2(-0.707, -0.707), "yaw": 0.78, "near_center": true, "road_half": 1.5},
		{"anchor": Vector2(7.0, -7.0), "dir": Vector2(0.707, -0.707), "yaw": -0.78, "near_center": true, "road_half": 1.5},
		{"anchor": Vector2(-7.0, 7.0), "dir": Vector2(-0.707, 0.707), "yaw": 2.35, "near_center": true, "road_half": 1.5},
		{"anchor": Vector2(12.0, -14.0), "dir": Vector2(1.0, 0.0), "yaw": -PI * 0.5, "near_center": false, "road_half": 1.5},
	]
	var plan = {
		"cell": Vector2i(1, 0),
		"x": 0.0, "y": 1.2, "z": 0.0,
		"plaza_r": 6.0, "bound_r": 42.0, "bound_r2": 42.0 * 42.0,
		"pads": [], "roads": roads, "entries": [], "items": items, "buildings": 4
	}
	v._plan_roles_and_waterfront(f, plan, open_sockets, occupied)
	return plan
