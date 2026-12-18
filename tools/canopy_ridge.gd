extends SceneTree
## Render-only experiment on one seed 74 Highlands ridge.
const START = Vector2(60887, 56047)
const ROUTE = Vector2(240, -36)
const WIDTH = 48
const Highlands = preload("res://world/highlands.gd")
const Batch = preload("res://world/batch.gd")
const Trees = preload("res://canopy/trees.gd")

var game
var mode: String
var patches: Array[Dictionary] = []
var tree_meshes: Dictionary = {}
var previous: Dictionary = {}
var patch_eye = Vector2.INF
var patch_jobs = -1
var patch_removed = -1

func _initialize():
	run.call_deferred()

func run():
	var profile = OS.get_environment("WINDHALOS_TEST_HOME")
	var output = OS.get_environment("WINDHALOS_OUTPUT")
	var args = OS.get_cmdline_user_args()
	mode = args[0] if not args.is_empty() else ""
	if profile.is_empty() or not OS.get_user_data_dir().begins_with(profile + "/") or not FileAccess.file_exists(profile.path_join(".windhalos-test")) or output.is_empty() or mode not in ["baseline", "replace", "extend"]:
		push_error("Use ./dev benchmark canopy")
		quit(2)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var slot = {"version": 2, "generator": Highlands.GENERATOR, "location": [START.x, START.y, -.25, -1.57], "time": .49, "altitude": 855., "bells": [], "pins": [], "areas": ["Sunlake Grove"]}
	game.enter(74, false, false, slot)
	game.weather = 0
	game.sky.rain = 0.
	game.sky.mist = 0.
	game.sky.phase = .49
	game.sky.refresh()
	while game.ui.state == "loading":
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.hide()
	game.pilot.hide()
	game.life.hide()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if mode != "baseline":
		build_patches()
	await settle(START)
	if not capture(output, "start"):
		quit(1)
		return
	await measure("hover", 360, false)
	await measure("flight", 720, true)
	await settle(START + ROUTE)
	if not capture(output, "end"):
		quit(1)
		return
	print("PASS ridge ", mode)
	game.shutdown()

func build_patches():
	var world = game.world
	var field = Highlands.new(74)
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.
	var bounds: Dictionary = {}
	for id in game.catalog.groups.Trees.size():
		var mesh = game.catalog.mesh("Trees", id, 1)
		tree_meshes[mesh] = true
		if mesh.get_surface_count() < 2:
			continue
		var vertices = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var crown = AABB(vertices[0], Vector3.ZERO)
		for v in vertices:
			crown = crown.expand(v)
		bounds[id] = crown

	var count = 0
	for x in range(0, 26, 2):
		for z in range(-8, 8, 2):
			var key = world.anchor + Vector2i(x, z)
			var surface = SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			var cells: Array[Vector2i] = []
			for dx in 2:
				for dz in 2:
					var cell = key + Vector2i(dx, dz)
					var batch = Batch.new(field, cell.x * WIDTH, cell.y * WIDTH)
					field.populate(batch, 3, .83)
					for group in batch.objects:
						if group[0] != "Trees" or not bounds.has(group[1]):
							continue
						if cell not in cells:
							cells.append(cell)
						var id: int = group[1]
						var colors = Trees.COLORS[id if id < 6 else (5 if id >= 9 else 4)]
						for transform in batch.objects[group]:
							var offset = Vector3(dx * WIDTH, 0, dz * WIDTH)
							add_crown(surface, transform, bounds[id], offset, Color(colors[1]).lerp(Color(colors[2]), .13))
							count += 1
			if cells.is_empty():
				continue
			surface.generate_normals()
			var node = MeshInstance3D.new()
			node.mesh = surface.commit()
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.hide()
			world.add_child(node)
			patches.append({"key": key, "node": node, "cells": cells})
	print("RIDGE ", mode, " meshes=", patches.size(), " crowns=", count)

func add_crown(surface: SurfaceTool, transform: Transform3D, box: AABB, offset: Vector3, color: Color):
	var center = box.get_center()
	var radius = box.size * Vector3(.42, 1., .42)
	# Overlapping skirts retain the stepped conifer silhouette on the ridge.
	for tier in 3:
		var top = Vector3(center.x, box.end.y - radius.y * .22 * tier, center.z)
		var skirt = top - Vector3.UP * radius.y * .33
		var underside = Vector3(center.x, skirt.y - radius.y * .065, center.z)
		if tier == 2:
			underside.y = 0.
		var spread = .52 + .24 * tier
		for i in 6:
			var a = TAU * i / 6. + tier * .37
			var b = TAU * (i + 1) / 6. + tier * .37
			var p = skirt + Vector3(cos(a) * radius.x, 0, sin(a) * radius.z) * spread
			var q = skirt + Vector3(cos(b) * radius.x, 0, sin(b) * radius.z) * spread
			for vertex in [top, p, q, underside, q, p]:
				var tint = color.lightened(.16) if vertex == top else color
				if vertex == underside:
					tint = color.darkened(.42)
				surface.set_color(tint)
				surface.add_vertex(transform * vertex + offset)

func update_patches(eye: Vector2):
	var world = game.world
	var hidden: Dictionary = {}
	for patch in patches:
		var eligible = true
		for cell in patch.cells:
			var distance = eye.distance_to(Vector2(cell) * WIDTH)
			var detail = world.active.get(cell, {}).get("lod", 4)
			if distance < 265. or detail < 3 or distance >= 1100.:
				eligible = false
				break
			if mode == "replace" and (distance >= 425. or detail != 3):
				eligible = false
				break
		patch.node.visible = eligible
		if not eligible:
			continue
		var relative: Vector2i = patch.key - world.anchor
		patch.node.position = Vector3(relative.x * WIDTH, 0, relative.y * WIDTH)
		for cell in patch.cells:
			if not world.active.has(cell):
				continue
			for node in world.active[cell].node.get_children():
				if node is MultiMeshInstance3D and tree_meshes.has(node.multimesh.mesh):
					hidden[node.get_instance_id()] = node
					node.hide()
	for id in previous:
		if not hidden.has(id) and is_instance_valid(previous[id]):
			previous[id].show()
	previous = hidden

func draw(eye: Vector2, motion: Vector2 = Vector2.ZERO):
	var world = game.world
	var local = eye - Vector2(world.anchor) * WIDTH
	var pos = Vector3(local.x, 855., local.y)
	pos -= world.rebase(pos)
	game.cam.position = pos
	game.cam.rotation = Vector3(-.25, -1.57, 0.)
	world.tick(pos, Vector3(motion.x, 0, motion.y))
	if mode != "baseline" and (eye.distance_squared_to(patch_eye) >= 16. or patch_jobs != world.jobs or patch_removed != world.removed):
		update_patches(eye)
		patch_eye = eye
		patch_jobs = world.jobs
		patch_removed = world.removed
	await RenderingServer.frame_post_draw

func settle(eye: Vector2):
	await draw(eye)
	while not game.world.queue.is_empty() or not game.world.pending.is_empty() or not game.world.horizon_job.is_empty():
		await draw(eye)
	for i in 45:
		await draw(eye)

func measure(label: String, count: int, moving: bool):
	var frames: Array[float] = []
	var gpu: Array[float] = []
	var calls: Array[int] = []
	var primitives: Array[int] = []
	var viewport = root.get_viewport_rid()
	var initial_jobs: int = game.world.jobs
	var late = 0
	var late_attach = 0
	var last = Time.get_ticks_usec()
	for i in count:
		var jobs: int = game.world.jobs
		await draw(START + (ROUTE * float(i + 1) / count if moving else Vector2.ZERO), ROUTE * 60. / count if moving else Vector2.ZERO)
		var now = Time.get_ticks_usec()
		var ms = (now - last) * .001
		last = now
		frames.append(ms)
		if ms > 33.333:
			late += 1
			if game.world.jobs != jobs:
				late_attach += 1
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for array in [frames, gpu, calls, primitives]:
		array.sort()
	print("PERF ", mode, " ", label, " frames=", count, " p50_ms=", frames[count / 2], " p95_ms=", frames[int(count * .95)],
		" p99_ms=", frames[int(count * .99)], " max_ms=", frames[-1], " over33=", late, " over33_with_attach=", late_attach, " attachments=", game.world.jobs - initial_jobs,
		" gpu_p50_ms=", gpu[count / 2], " draw_calls_p50=", calls[count / 2], " primitives_p50=", primitives[count / 2])

func capture(output: String, label: String) -> bool:
	var image = root.get_texture().get_image()
	var visible = patches.filter(func(patch): return patch.node.visible).size()
	print("RIDGE ", mode, " ", label, " size=", image.get_size(), " visible_patches=", visible, " hidden_tree_batches=", previous.size(), " camera=", game.cam.position, " anchor=", game.world.anchor)
	return image.save_png(output.path_join(mode + "-" + label + ".png")) == OK
