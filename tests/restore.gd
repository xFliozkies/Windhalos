extends SceneTree
# Start through the real title screen in a throwaway profile. Never read player data.
const SLOT = "user://Living/valley-74.dat"
const LEGACY = "user://valley-74.dat"
var failures = 0

func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _initialize():
	var temp = OS.get_environment("WINDHALOS_TEST_HOME")
	if temp.is_empty() or OS.get_environment("XDG_DATA_HOME") != temp \
			or not OS.get_user_data_dir().begins_with(temp + "/") \
			or not FileAccess.file_exists(temp.path_join(".windhalos-test")):
		push_error("Use ./dev test gameplay or ./dev test integration")
		quit(2)
		return
	run.call_deferred()

func run():
	var fixture = FileAccess.file_exists(SLOT)
	var legacy = {"version": 1, "time": 0.37, "location": [0.0, 7.0, -0.12, 0.0],
		"bells": [[6, -23]], "pins": [[0, 5]], "areas": ["Sunlake Grove"]}
	var original = FileAccess.open(LEGACY, FileAccess.WRITE)
	original.store_var(legacy)
	original.close()
	var expected = FileAccess.open(SLOT, FileAccess.READ).get_var() if fixture else legacy
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.ui.state == "loading":
		await process_frame
	check(game.ui.state == "identity" and game.shelf == "user://Living/", "existing slots open the first-run name prompt")
	game.ui.confirm_identity()
	check(game.ui.state == "identity", "empty identity stays on the prompt")
	game.ui.identity_name.text = "Rowan"
	game.ui.identity_tag.text = "a!b12c6"
	game.ui.format_identity_tag(game.ui.identity_tag.text)
	game.ui.confirm_identity()
	var options = FileAccess.open("user://Living/options.dat", FileAccess.READ).get_var()
	check(game.ui.state == "title" and options.username == "Rowan" and options.user_tag == "AB12C",
		"player name and uppercase five-character tag are saved")
	check(FileAccess.open(SLOT, FileAccess.READ).get_var() == expected, "copy only missing slot")
	game.ui.activate()
	while game.ui.state == "loading":
		await process_frame
	var r = game.record
	check(r.get("generation", 0) == expected.get("generation", 0), "saved terrain generation")
	check(game.world.field.get_script() == preload("res://world/atlas.gd"), "unversioned slot retains Atlas")
	check(game.code == 74 and game.world.field.code == 74 and r.version == 2, "seed and save version")
	check(absf(game.mx() - expected.location[0]) < 0.001 and absf(game.mz() - expected.location[1]) < 0.001,
		"position " + str([game.mx(), game.mz()]))
	check(r.location == expected.location and r.pins == expected.pins and r.bells == expected.bells, "view, pins and bells")
	if fixture:
		check(r.bag == expected.bag and r.slot == expected.slot and r.bag.count({}) < 36, "inventory and selected slot")
		check(r.changes == expected.changes and not r.changes.is_empty(), "depletion keys and times")
		var resources = game.world.active[Vector2i.ZERO].resources
		var missing = 0
		for key in r.changes:
			if not resources.has(key):
				print("no resource ", key)
				missing += 1
				continue
			var obj = resources[key]
			if is_instance_valid(obj.body) or obj.mm.get_instance_transform(obj.index).basis.x.length() > 0.001:
				print("depleted ", key, " body=",is_instance_valid(obj.body)," basis=",obj.mm.get_instance_transform(obj.index).basis)
				missing += 1
		check(missing == 0, "hidden and non-solid in starting cell x" + str(r.changes.size()))
		check(r.sites == expected.sites and r.sites.values().any(func(a): return a.kind == "chest" and game.work.pack.count("water", a.slots) == 2), "stored chest and water")
		check(r.sites.values().any(func(a): return a.moist == 1 and a.plant == "lupine cutting"), "watered cutting and growth state")
	else:
		check(r.bag.count({}) == 36 and r.sites.is_empty() and r.changes.is_empty(), "empty inventory and world defaults")
	game.save()
	var written = FileAccess.open(SLOT, FileAccess.READ).get_var()
	check(written.version == 2 and written.bag == r.bag and written.sites == r.sites and written.changes == r.changes, "saved record on disk")
	check(FileAccess.open(LEGACY, FileAccess.READ).get_var() == legacy, "legacy record left intact")
	if not fixture:
		var legacy_height = game.world.Atlas.new(74).height(-336., 2640.)
		check(game.world.field.height(-336., 2640.) == legacy_height, "legacy desert elevation")
		game.enter(74)
		while game.ui.state == "loading":
			await process_frame
		check(game.world.field.generation == 0 and game.world.field.height(-336., 2640.) == legacy_height, "version 2 without generation keeps legacy relief")
		game.enter(616)
		while game.ui.state == "loading":
			await process_frame
		var geology = preload("res://world/geology.gd")
		check(game.world.field.get_script() == geology, "new slot uses Geology")
		var new_height = game.world.field.height(850., -1720.)
		game.save()
		game.enter(616)
		while game.ui.state == "loading":
			await process_frame
		check(game.world.field.get_script() == geology and game.world.field.height(850., -1720.) == new_height, "Geology survives reload")
		var highlands = preload("res://world/highlands.gd")
		var mountain_slot = legacy.duplicate(true)
		mountain_slot.generator = highlands.GENERATOR
		game.enter(615, false, false, mountain_slot)
		while game.ui.state == "loading":
			await process_frame
		check(game.world.field.get_script() == highlands, "existing Highlands slot keeps Highlands")
		var mountain_height = game.world.field.height(850., -1720.)
		game.save()
		game.enter(615)
		while game.ui.state == "loading":
			await process_frame
		check(game.world.field.get_script() == highlands and game.world.field.height(850., -1720.) == mountain_height, "Highlands survives reload")
		var atlas_slot = legacy.duplicate(true)
		atlas_slot.generation = 1
		game.enter(614, false, false, atlas_slot)
		while game.ui.state == "loading":
			await process_frame
		var elevation = game.world.field.height(850., -1720.)
		check(absf(elevation - game.world.Atlas.new(614).height(850., -1720.)) > 0.1, "new atlas uses regional relief")
		game.save()
		var fresh = FileAccess.open("user://Living/valley-614.dat", FileAccess.READ).get_var()
		check(fresh.get("generation", 0) == 1, "Atlas generation on disk")
		game.enter(614)
		while game.ui.state == "loading":
			await process_frame
		check(game.world.field.generation == 1 and game.world.field.height(850., -1720.) == elevation, "terrain generation survives reload")
	print("RESTORE ", "outing" if fixture else "v1", " failures=", failures)
	game.shutdown()
