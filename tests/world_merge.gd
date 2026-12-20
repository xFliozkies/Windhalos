extends SceneTree

const Worlds = preload("res://network/world_merge.gd")
const Pack = preload("res://field/pack.gd")
var failures = 0

func check(value: bool, label: String):
	print("PASS " if value else "FAIL ", label)
	if not value:failures += 1

func stack(kind, count=1, water=0):
	return {"id": kind, "n": count, "water": water}

func site(kind, x, z):
	return {"kind":kind, "x":x, "y":1., "z":z, "rot":0., "item":{},
		"plant":"", "moist":0, "since":45.}

func _initialize():
	var player = Worlds.id()
	var transaction = Worlds.id()
	var host = {"version":2, "elapsed":100., "generator":"highlands-1", "serial":1,
		"sites":{"made1":site("planter", 2., 3.)}, "changes":{"shared":INF},"pins":[],"bells":[]}
	var chest = site("chest", 2., 3.)
	chest.slots = Pack.slots(18)
	chest.slots[0] = stack("bucket", 1, 3)
	chest.slots[1] = stack("timber", 5)
	var source = {"version":2,"elapsed":50.,"generator":"highlands-1","sites":
		{"made1":chest,"made2":site("planter", 12., 3.)}, "changes":{"shared":120., "new":65.},
		"bag":[stack("reeds",3)]}
	var original = host.duplicate(true)
	var incompatible = source.duplicate(true)
	incompatible.generator = "atlas"
	check(Worlds.plan(host, incompatible, player, transaction).is_empty(), "incompatible generator is rejected")
	var atlas = {"generator":"atlas","generation":1}
	check(not Worlds.validate(atlas, incompatible), "different Atlas generations cannot merge")
	incompatible.generation = 1
	check(Worlds.validate(atlas, Worlds.contribution(incompatible)), "matching Atlas generation survives transfer")
	var nursery = source.duplicate(true)
	nursery.bag = [{"id":"log","n":2,"tree":14},stack("coral agave cutting")]
	var recovered = Worlds.plan(host, nursery, player, transaction)
	check(not recovered.is_empty() and recovered.merge_recovery[player][-2].tree == 14
		and recovered.merge_recovery[player][-1].id == "coral agave cutting", "recovery preserves wood species and lowland cuttings")
	check(Worlds.plan(host, {"sites": source.sites}, player, transaction).is_empty(),
		"incomplete source cannot produce a merged record")
	var result = Worlds.plan(host, source, player, transaction)
	check(host == original and not result.is_empty(), "planning leaves the live world untouched")
	if result.is_empty():
		quit(1)
		return
	check(result.sites.made1 == host.sites.made1 and result.sites.made2.x == 12.,
		"host placement wins and open placement keeps its coordinates with a fresh ID")
	check(result.sites.made2.since == 95. and result.changes == {"shared":INF,"new":115.},
		"host harvest wins and imported clocks preserve remaining time")
	check(result.merge_recovery[player] == [stack("chest"), stack("bucket",1,3), stack("timber",5), stack("reeds",3)],
		"conflicting chest, contents and donor pack enter recovery once")
	check(Worlds.plan(result, source, player, transaction).is_empty(), "a committed transaction cannot replay")
	var full = result.duplicate(true)
	var bag = Pack.slots(36)
	for i in bag.size():bag[i] = stack("stone",64)
	full.guest_bags = {player:bag}
	check(Worlds.claim(full, player).is_empty(), "a full backpack leaves recovery intact")
	var claimed = Worlds.claim(result, player)
	check(claimed.merge_recovery[player].is_empty() and claimed.guest_bags[player][1] == stack("bucket",1,3),
		"claim transfers the contents and preserves bucket water")
	check(Worlds.claim(claimed, player).is_empty() and Worlds.claim(result, Worlds.id()).is_empty(),
		"repeat claims and different players cannot take those items")
	var temp = OS.get_environment("WINDHALOS_TEST_HOME")
	if temp.is_empty() or OS.get_environment("XDG_DATA_HOME") != temp or not FileAccess.file_exists(temp.path_join(".windhalos-test")):
		check(false, "use disposable test profile")
		quit(1)
		return
	var path = "user://merged-world.dat"
	DirAccess.make_dir_recursive_absolute("user://")
	check(Worlds.write("user://missing/world.dat", result) != OK and host == original,
		"a failed save does not change the original world")
	check(Worlds.write(path, result) == OK and Worlds.read(path) == result,
		"reopening preserves placements, recovery and receipt together")
	check(Worlds.write(path, claimed) == OK and Worlds.read(path) == claimed,
		"reopening preserves a claimed backpack and consumed recovery")
	var donor = "user://donor.dat"
	var pending = "user://donor-pending.dat"
	var retired = "user://donor-retired.dat"
	var marker = "user://donor-marker.dat"
	check(Worlds.write(donor, source) == OK and Worlds.write(pending, transaction) == OK,
		"record the pending transaction before asking the host to commit")
	check(FileAccess.file_exists(donor) and Worlds.read(path).merge_receipts.has(transaction),
		"a lost confirmation retains the source and the host has a durable receipt")
	check(not Worlds.retire(donor, retired, pending, marker, transaction, "wrong hash")
		and FileAccess.file_exists(donor) and FileAccess.file_exists(pending),
		"a changed source is preserved when confirmation arrives")
	var hash = FileAccess.get_sha256(donor)
	check(Worlds.retire(donor, retired, pending, marker, transaction, hash)
		and not FileAccess.file_exists(donor) and Worlds.read(retired) == source,
		"a confirmed unchanged source retires out of the playable path")
	check(Worlds.retire(donor, retired, pending, marker, transaction, hash),
		"replaying the same retirement is harmless")
	print("WORLD MERGE COMPLETE")
	quit(int(failures > 0))
