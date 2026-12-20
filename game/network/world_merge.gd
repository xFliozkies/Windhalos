extends RefCounted

const Pack = preload("../field/pack.gd")
const SITE_SPACING_SQUARED = 1.12 * 1.12
const MAX_SITES = 4096
const MAX_CHANGES = 32768
const MAX_BYTES = 4 * 1024 * 1024
const FIELDS = ["changes", "damage", "scars", "sites", "bells", "pins", "elapsed", "bag", "guest_bags", "merge_recovery", "generator", "generation", "version"]
const MATERIALS = ["branch", "flint", "pebble", "reeds", "fern", "mushroom", "myrtle", "stone", "log"]

static func id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func valid_id(value: String) -> bool:
	return value.length() == 32 and value.is_valid_hex_number(false)

static func read(path: String):
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:return null
	return file.get_var(false)

static func write(path: String, data) -> Error:
	var staging = path + ".tmp"
	var file = FileAccess.open(staging, FileAccess.WRITE)
	if not file:return FileAccess.get_open_error()
	file.store_var(data, false)
	file.flush()
	var result = file.get_error()
	file.close()
	if result != OK:return result
	return DirAccess.rename_absolute(staging, path)

static func retire(source: String, archive: String, pending: String, marker: String, transaction: String,
		expected_hash = "") -> bool:
	if FileAccess.file_exists(source):
		if not expected_hash.is_empty() and FileAccess.get_sha256(source) != expected_hash:return false
		if FileAccess.file_exists(archive) or write(marker, transaction) != OK:return false
		if DirAccess.rename_absolute(source, archive) != OK:return false
	elif not FileAccess.file_exists(archive):
		return false
	return not FileAccess.file_exists(pending) or DirAccess.remove_absolute(pending) == OK

static func contribution(record: Dictionary) -> Dictionary:
	var result = {}
	for field in FIELDS:
		if record.has(field):result[field] = record[field]
	return result

static func number(value) -> bool:
	return (value is int or value is float) and is_finite(value)

static func valid_plant(value) -> bool:
	return value is String and value.trim_suffix(" cutting") in Pack.blooms

static func valid_tree(item: Dictionary) -> bool:
	var tree = item.get("tree", 0)
	return tree is int and tree >= 0 and tree <= 16

static func valid_stack(item) -> bool:
	if not item is Dictionary:return false
	if item.is_empty():return true
	var kind = item.get("id", "")
	var count = item.get("n", 0)
	var water = item.get("water", 0)
	return valid_tree(item) and (kind in Pack.recipes or valid_plant(kind) or kind in MATERIALS or kind in Pack.sites
		or kind in ["binding", "timber"]) and count is int and count > 0 \
		and count <= (1 if kind in Pack.tools else 64) and water is int and water >= 0 and water <= 4

static func valid_bag(bag, limit: int) -> bool:
	return bag is Array and bag.size() <= limit and bag.all(valid_stack)

static func valid_site(site) -> bool:
	if not site is Dictionary or site.get("kind") not in Pack.sites + ["drop", "stump"]:return false
	for key in ["x", "y", "z", "rot", "since"]:
		if not number(site.get(key)) or absf(site[key]) > 100000000:return false
	if not valid_stack(site.get("item")) or (site.kind == "drop" and site.item.is_empty()):return false
	if not valid_tree(site) or (site.get("plant") != "" and not valid_plant(site.get("plant"))):return false
	if site.get("moist") not in [0, 1]:return false
	return site.kind != "chest" or (valid_bag(site.get("slots"), 18) and site.slots.size() == 18)

static func valid_markers(markers) -> bool:
	if not markers is Array or markers.size() > MAX_SITES:return false
	for marker in markers:
		if not marker is Array or marker.size() != 2:return false
		if not number(marker[0]) or not number(marker[1]):return false
		if absf(marker[0]) > 100000000 or absf(marker[1]) > 100000000:return false
	return true

static func validate(host: Dictionary, source: Dictionary) -> bool:
	if source.get("version") not in [1, 2] or host.get("generator", "atlas") != source.get("generator", "atlas"):
		return false
	if host.get("generator", "atlas") == "atlas" and host.get("generation", 0) != source.get("generation", 0):return false
	if not number(source.get("elapsed", 0)) or source.get("elapsed", 0) < 0:return false
	var sites = source.get("sites", {})
	var changes = source.get("changes", {})
	if not sites is Dictionary or sites.size() > MAX_SITES or not sites.values().all(valid_site):return false
	if not changes is Dictionary or changes.size() > MAX_CHANGES:return false
	for key in changes:
		if not key is String or key.length() > 128:return false
		if not number(changes[key]) and changes[key] != INF:return false
	var damage = source.get("damage", {})
	var scars = source.get("scars", {})
	if not damage is Dictionary or not scars is Dictionary or damage.size() > MAX_CHANGES or scars.size() > damage.size():return false
	for key in damage:
		if not key is String or key.length() > 128 or damage[key] not in [1, 2]:return false
	for key in scars:
		if not damage.has(key) or not scars[key] is Array or scars[key].size() > 2:return false
		for stroke in scars[key]:
			if not stroke is PackedVector3Array or stroke.is_empty() or stroke.size() > 144 or stroke.size() % 3 != 0:return false
			for vertex in stroke:
				if not vertex.is_finite() or vertex.length_squared() > 1000000.:return false
	for field in ["guest_bags", "merge_recovery"]:
		var accounts = source.get(field, {})
		if not accounts is Dictionary or accounts.size() > MAX_SITES:return false
		for owner in accounts:
			if not owner is String or not valid_id(owner):return false
			if not valid_bag(accounts[owner], 36 if field == "guest_bags" else MAX_CHANGES):return false
	return valid_bag(source.get("bag", []), 36) and valid_markers(source.get("pins", [])) \
		and valid_markers(source.get("bells", []))

static func overlaps(site: Dictionary, occupied: Array) -> bool:
	var point = Vector3(site.x, site.y, site.z)
	for other in occupied:
		if point.distance_squared_to(Vector3(other.x, other.y, other.z)) < SITE_SPACING_SQUARED:
			return true
	return false

static func append_stack(items: Array, stack: Dictionary):
	if not stack.is_empty():
		var item = {"id": stack.id, "n": stack.n, "water": stack.get("water", 0)}
		if stack.has("tree"):item.tree = stack.tree
		items.append(item)

static func recover_site(items: Array, site: Dictionary):
	if site.kind == "drop":
		append_stack(items, site.item)
	elif site.kind in Pack.sites:
		var item = {"id": site.kind, "n": 1}
		if site.has("tree"):item.tree = site.tree
		append_stack(items, item)
		if site.kind == "chest":
			for stack in site.slots:append_stack(items, stack)
		if not site.plant.is_empty():append_stack(items, {"id": site.plant, "n": 1})

static func plan(host: Dictionary, source: Dictionary, player: String, transaction: String) -> Dictionary:
	if host.get("merge_receipts", {}).has(transaction):return {}
	if not validate(host, source):return {}
	var result = host.duplicate(true)
	result.merge({"sites": {}, "changes": {}, "damage": {}, "scars": {}, "serial": 0, "pins": [], "bells": [],
		"merge_receipts": {}, "merge_recovery": {}})
	var recovered = result.merge_recovery.get(player, [])
	var added = 0
	var conflicts = 0
	var occupied = result.sites.values()
	var clock_offset = host.get("elapsed", 0.) - source.get("elapsed", 0.)
	var site_ids = {}
	for key in source.get("sites", {}):
		var site = source.sites[key]
		if overlaps(site, occupied):
			recover_site(recovered, site)
			conflicts += 1
			continue
		var imported = site.duplicate(true)
		imported.since += clock_offset
		result.serial += 1
		while result.sites.has("made%d" % result.serial):result.serial += 1
		var imported_id = "made%d" % result.serial
		result.sites[imported_id] = imported
		site_ids[key] = imported_id
		occupied.append(imported)
		added += 1
	for stack in source.get("bag", []):append_stack(recovered, stack)
	for key in source.get("changes", {}):
		if not result.changes.has(key) and not result.damage.has(key):
			var until = source.changes[key] + clock_offset
			if until > host.get("elapsed", 0.):result.changes[key] = until
	var scars = source.get("scars", {})
	for key in source.get("damage", {}):
		var target = site_ids.get(key, "" if key.begins_with("made") else key)
		if target.is_empty() or result.changes.has(target) or result.damage.has(target):continue
		result.damage[target] = source.damage[key]
		if scars.has(key):result.scars[target] = scars[key].duplicate(true)
	for key in ["bells", "pins"]:
		for marker in source.get(key, []):
			if not result[key].has(marker):result[key].append(marker.duplicate())
	result.merge_recovery[player] = recovered
	for field in ["guest_bags", "merge_recovery"]:
		var accounts = source.get(field, {})
		for owner in accounts:
			var balance = result.merge_recovery.get(owner, [])
			for stack in accounts[owner]:append_stack(balance, stack)
			result.merge_recovery[owner] = balance
	result.merge_receipts[transaction] = {"player": player, "added": added, "conflicts": conflicts}
	return result

static func claim(host: Dictionary, player: String, into_host = false) -> Dictionary:
	var result = host.duplicate(true)
	var items = result.get("merge_recovery", {}).get(player, [])
	if items.is_empty():return {}
	if not result.has("guest_bags"):result.guest_bags = {}
	var bag = result.bag if into_host else result.guest_bags.get(player, Pack.slots(36))
	var pack = Pack.new({"bag": bag})
	var remaining = []
	for item in items:
		var left = pack.add(item)
		if left:
			var rest = item.duplicate()
			rest.n = left
			remaining.append(rest)
	if remaining == items:return {}
	if not into_host:result.guest_bags[player] = bag
	result.merge_recovery[player] = remaining
	return result
