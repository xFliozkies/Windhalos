extends "highlands.gd"

const GEOLOGY_ID = "geology-1"
const GROUP_SIZE = 1024.0
const EDGE = 192.0
const SAMPLES = 512
const NAMES = ["Grasslands", "Shattered Peaks", "Stump Badlands", "Tibesti Massif"]
const RELIEF = [0.0, 285.0, 180.0, 230.0]
static var maps: Array[PackedByteArray] = []

func _init(seed_id: int):
	super(seed_id)
	if maps.is_empty():
		for filename in ["shattered-peaks", "stump-badlands", "tibesti-massif"]:
			var bytes = FileAccess.get_file_as_bytes("res://world/geology/" + filename + ".bin")
			assert(bytes.size() == SAMPLES * SAMPLES * 2)
			maps.append(bytes)

func tile_variant(ix: int, iz: int) -> int:
	if ix == 0 and iz == 0:
		return 0
	return posmod(hash([code, ix, iz, GEOLOGY_ID]), 5) % 4

func mountain_weight(x: float, z: float) -> float:
	var ix = floori((x + GROUP_SIZE * 0.5) / GROUP_SIZE)
	var iz = floori((z + GROUP_SIZE * 0.5) / GROUP_SIZE)
	if tile_variant(ix, iz) == 0:
		return 0.0
	var distance = GROUP_SIZE * 0.5 - maxf(absf(x - ix * GROUP_SIZE), absf(z - iz * GROUP_SIZE))
	return smoothstep(0.0, EDGE, distance) * smoothstep(128.0, 420.0, sqrt(x*x + z*z))

func height(x: float, z: float) -> float:
	var radius = sqrt(x*x + z*z)
	if radius <= 96.0:
		return grove.height(x,z)
	var base = 12.0 + 9.0 * sample(continental,x * 0.44,z * 0.44) + 2.0 * sample(details,x * 0.18,z * 0.18)
	var size = GROUP_SIZE * 0.5
	var ix = floori((x + size) / GROUP_SIZE)
	var iz = floori((z + size) / GROUP_SIZE)
	var variant = tile_variant(ix,iz)
	var distance = size - maxf(absf(x - ix * GROUP_SIZE),absf(z - iz * GROUP_SIZE))
	if variant > 0 and distance > 0.0:
		var uv = Vector2((x - ix * GROUP_SIZE + size) / GROUP_SIZE, (z - iz * GROUP_SIZE + size) / GROUP_SIZE)
		for turn in posmod(hash([ix,iz,code]),4):
			uv = Vector2(1.0 - uv.y,uv.x)
		var pixel = uv * (SAMPLES - 1)
		var u = mini(floori(pixel.x), SAMPLES - 2)
		var v = mini(floori(pixel.y), SAMPLES - 2)
		var offset = (v * SAMPLES + u) * 2
		var data = maps[variant - 1]
		var top = lerpf(data.decode_u16(offset),data.decode_u16(offset + 2),pixel.x - u)
		var bottom = lerpf(data.decode_u16(offset + 2*SAMPLES),data.decode_u16(offset + 2*SAMPLES + 2),pixel.x - u)
		base += lerpf(top,bottom,pixel.y - v) / 65535.0 * RELIEF[variant] * smoothstep(0.0, EDGE, distance)
	if radius < 220.0:
		return lerpf(grove.height(x,z),base,smoothstep(96.0,220.0,radius))
	return base

func region(x: float, z: float) -> String:
	if x*x+z*z < 96.0*96.0:
		return grove.region(x,z)
	if mountain_weight(x,z) < 0.25:
		return NAMES[0]
	return NAMES[tile_variant(floori((x + GROUP_SIZE*0.5)/GROUP_SIZE),floori((z + GROUP_SIZE*0.5)/GROUP_SIZE))]

func populate(b, lod: int, density: float, footprints_only = false):
	var center = Vector2(b.cx,b.cz)
	if center.length_squared() <= 48.0*48.0:
		grove.populate(b,lod,density,footprints_only)
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = hash([GEOLOGY_ID, code, roundi(b.cx/SIZE), roundi(b.cz/SIZE)])
	for i in 24:
		var point = center + Vector2(rng.randf_range(-23,23),rng.randf_range(-23,23))
		var mountain = mountain_weight(point.x,point.y) > 0.32
		var draw = rng.randf()
		var variation = rng.randi()
		var angle = rng.randf() * TAU
		var scale = rng.randf_range(0.65,1.13)
		var up = slope(point.x,point.y).y
		var h = height(point.x,point.y)
		if lod < 4 and up > 0.84 and draw < (0.17 if mountain else 0.012):
			var id = [4,5,6,7,8][variation%5] if mountain else [2,3][variation%2]
			b.place("Trees",id,point.x,point.y,scale,angle,mini(1,lod),h-0.1)
		elif lod <= 1 and !footprints_only and up > 0.73:
			if mountain and draw > 0.79:
				b.place("Wildflowers",3 + variation%3,point.x,point.y,0.85,angle,lod,h)
			elif draw > 0.965:
				b.place("Stone",variation%2,point.x,point.y,0.23,angle,lod,h)
	if footprints_only or lod > 1:
		return
	for i in (int(2600*density) if lod == 0 else 400):
		var point = center + Vector2(rng.randf_range(-24,24),rng.randf_range(-24,24))
		var h = height(point.x,point.y)
		if i < 20 and sample(details,point.x*0.5,point.y*0.5) > 0.23:
			b.place("Wildflowers",i%3,point.x,point.y,0.83,float(i),lod,h)
		elif i >= 20:
			b.place("Meadow",i%5,point.x,point.y,0.82,float(i),lod,h)
	b.trim()
