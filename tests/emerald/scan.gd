extends SceneTree

# Regression fixture from Godot 4.7.2, ±432 m around spawn at 12 m intervals.
const REGIONS = ["Sunlake Grove", "The Pale Crown", "Slate Highlands", "Mirrorwater", "Emerald Rainforest", "Saffron Downs", "Jade Wood", "Cinder Vale"]
# Counts in REGIONS order, followed by spring count on the 24 m grid.
const EXPECTED = {
	74: [57, 625, 587, 1697, 724, 328, 567, 744, 8],
	142: [57, 210, 374, 1210, 1206, 319, 857, 1096, 19],
	614: [57, 584, 464, 1650, 814, 285, 633, 842, 9],
	1: [57, 133, 179, 1985, 959, 352, 373, 1291, 12],
	2: [57, 740, 741, 2091, 360, 270, 422, 648, 10],
	3: [57, 220, 368, 1351, 1205, 322, 680, 1126, 16],
	4: [57, 264, 481, 1394, 968, 326, 673, 1166, 18],
	5: [57, 330, 422, 1444, 1095, 258, 704, 1019, 17],
	6: [57, 378, 687, 1900, 714, 235, 379, 979, 12],
	7: [57, 523, 727, 1336, 750, 460, 584, 892, 10],
}
const NEAREST = {74: Vector2(144, -24), 142: Vector2(216, 24), 614: Vector2(-24, -120)}

func _initialize():
	var failures = 0
	for seed_id in EXPECTED:
		var f=load("res://world/atlas.gd").new(seed_id)
		var counts={}
		var nearest=INF
		var dest=[]
		for i in range(-36,37):
			for j in range(-36,37):
				var x=i*12
				var z=j*12
				var name=f.region(x,z)
				counts[name]=counts.get(name,0)+1
				if name=="Emerald Rainforest":nearest=minf(nearest,Vector2(x,z).length())
				if i%2 or j%2:continue
				var line=f.spring(x,z)
				if line.size():dest.append([Vector2(x,z).length(),line[0],line[-1]])
		dest.sort_custom(func(a,b):return a[0]<b[0])
		print(seed_id," ",counts," nearest ",nearest," springs ",dest.size()," ",dest.slice(0,4))
		var result = []
		for region in REGIONS:
			result.append(counts.get(region, 0))
		result.append(dest.size())
		if result != EXPECTED[seed_id]:
			print("FAIL distribution / spring count for ", seed_id, " expected ", EXPECTED[seed_id])
			failures += 1
		if NEAREST.has(seed_id) and (dest.is_empty() or Vector2(dest[0][1].x, dest[0][1].z) != NEAREST[seed_id]):
			print("FAIL nearest spring for ", seed_id)
			failures += 1
	print("SCAN ", EXPECTED.size(), " seeds failures=", failures)
	quit(failures)
