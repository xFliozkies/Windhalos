extends Node3D
const Batch=preload("batch.gd")
var active={}
var elapsed=0.
var field=preload("bench.gd").new()
var lib
var water:ShaderMaterial
var rings=[]
var mat=ShaderMaterial.new()
func _ready():
	mat.shader=preload("land.gdshader")
	mat.set_shader_parameter("gesso",preload("../stone/gesso.png"))
	mat.set_shader_parameter("meadow_map",preload("../stone/meadow.png"))
	var batch=Batch.new(field)
	field.garden(batch)
	var terrain=batch.ground(64.,256)
	batch.add_ground(self,terrain,mat,true)
	if water:batch.add_water(self,batch.water_surface(terrain),water)
	for w in [1,3,5,7,9]:
		for j in range(-w,w+1):
			for i in range(-w,w+1):
				if maxi(absi(i),absi(j))<w-1 or (i==0 and j==0):continue
				var land=Batch.new(field,i*128.,j*128.)
				var root=Node3D.new()
				add_child(root)
				root.position=Vector3(i*128,0,j*128)
				terrain=land.ground(64.,48 if w<4 else 12,true)
				land.add_ground(root,terrain,mat)
				if water:land.add_water(root,land.water_surface(terrain),water)
	var rng=RandomNumberGenerator.new()
	rng.seed=888
	for i in 1520:
		var x=rng.randf_range(-163,163)
		var z=rng.randf_range(-163,163)
		var y=field.height(x,z)
		if maxf(absf(x),absf(z))>25 and y>.28 and y<31 and field.slope(x,z).y>.76 and field.noise.get_noise_2d(x,z)>-.1:
			batch.place("Trees",rng.randi()%2+4 if x<0 else rng.randi()%4,x,z,rng.randf_range(.65,1.2),z,1 if abs(x)+abs(z)<66 else 2)
	for i in 17500:
		var x=rng.randf_range(-30.,30.)
		var z=rng.randf_range(-38.,24.)
		var y=field.height(x,z)
		var path=field.path(x,z)
		var blob=field.noise.get_noise_2d(x*5,z*5)
		var s=rng.randf()
		if i<490 and y>-.35:
			batch.place("Stone",rng.randi()%8,x,z,.046+s*s*(.17 if y>.38 else .76),i,1,y)
		if y<.24 or path>.45+rng.randf()*.38:continue
		if i<15200:batch.place("Meadow",int(blob>.4),x,z,.54+s*.69,i,0,y)
		elif blob>.08:
			var k=0 if blob<.22 else (1 if blob<.39 else 2)
			if s<.15:k=3
			if s<.046:k=5
			if s<.023:k=4
			if y<.6:k=6
			batch.place("Wildflowers",k,x,z,rng.randf_range(.7,1.34),i,int(absf(x)+absf(z)>22.),y)
	batch.trees_clear()
	rings=batch.rings
	batch.trim()
	batch.add_models(self,lib)
	active[0]={"node":self,"resources":batch.resources,"trees":batch.trees,"lod":0}
