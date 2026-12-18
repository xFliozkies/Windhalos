extends SceneTree

# Camera studies of Fold 1. Staging and material changes are confined to this script.
const Batch=preload("res://world/batch.gd")
const SHOTS=[
	# name, X, Z, yaw, pitch, summit scale, phase, vertical FOV, tree, frame side
	["cone",905618,-1012880,-1.78,.075,5055,.667,43,0,-1],
	["mesa",539581,1200264,-.61,.215,2771,.36,49,6,1],
	["massif",-2891754,3323367,-1.57,.175,14840,.62,49,8,-1],
	["domes",1100585,-543135,-2.9,.105,3164,.67,40,4,1],
	["folds",-721460,43298,-.35,-.50,2277,.675,44,7,-1],
	["plateau",-155257,347406,-1.76,-.51,2986,.32,48,2,-1],
	["young-ridge",815739,1096543,-1.854,.11,3112,.625,42,8,1],
	["highland",721981,616295,-2.343,.13,2235,.305,40,9,-1],
]
var out=OS.get_environment("WINDHALOS_OUTPUT")+"/"
const fold=preload("res://world/fold.gd")
var lib=preload("res://catalog.gd").new()
var f=fold.new(74)
var sky=preload("res://sky/heavens.gd").new()
var cam=Camera3D.new()
var shot
var scene
var rng=RandomNumberGenerator.new()
var strips=[]

func _initialize():
	call_deferred("render")

func render():
	# Desktop panels can shrink the requested window. Render independently.
	var target=SubViewport.new()
	target.size=Vector2i(1920,1080)
	target.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	target.use_taa=true
	target.own_world_3d=true
	root.add_child(target)
	target.add_child(sky)
	target.add_child(cam)
	cam.near=.12
	cam.far=100000
	sky.lake.hide()
	sky.quality=2
	for row in SHOTS:
		shot=row
		rng.seed=hash(row[0])
		scene=Node3D.new()
		target.add_child(scene)
		cam.fov=row[7]
		cam.rotation=Vector3(row[4],row[3],0)
		cam.position.y=f.height(row[1],row[2])+{"plateau":4210.,"folds":3190.,"highland":5.25}.get(row[0],1.85)
		sky.phase=row[6]
		sky.refresh()
		sky.env.fog_density=.000012 if row[0]=="massif" else .000034
		if row[0] in ["plateau","folds"]:sky.env.fog_density=.000056
		sky.env.fog_light_color=Color("939fd9")
		sky.env.fog_sun_scatter=.04
		strips.clear()
		for i in 8:strips.append({})
		var group=WorkerThreadPool.add_group_task(strip,8,5)
		var dressing=Thread.new()
		dressing.start(decorate)
		while !WorkerThreadPool.is_group_task_completed(group) or dressing.is_alive():await process_frame
		WorkerThreadPool.wait_for_group_task_completion(group)
		var b=dressing.wait_to_finish()
		var mat=material()
		for strip_data in strips:b.add_ground(scene,strip_data.arrays,mat)
		b.add_models(scene,lib,false)
		for i in 24:await RenderingServer.frame_post_draw
		var path=out+row[0]+".png"
		var picture=target.get_texture().get_image()
		assert(picture.get_size()==target.size)
		var status=picture.save_png(path)
		assert(status==OK)
		print("SCAN ",path," eye ",cam.position.y)
		scene.free()
	write_gallery()
	print("SCAN complete")
	quit()

func local_point(side,depth):
	return Vector3(side,0,-depth).rotated(Vector3.UP,shot[3])

# A view-dependent grid keeps fine detail at the camera and samples the
# distant skyline more densely than the real-time inspector rings.
func strip(index):
	var terrain=fold.new(74)
	var pos=PackedVector3Array()
	var normals=PackedVector3Array()
	var colors=PackedColorArray()
	var ids=PackedInt32Array()
	const W=361
	const H=64
	for row in range(-1,H+2):
		var depth=12.*(exp((index*H+row)*.0177)-1.)
		for col in W:
			var p=local_point((col/180.-1.)*(depth*1.38+7.),depth)
			p.y=terrain.height(shot[1]+p.x,shot[2]+p.z)
			pos.append(p)
			normals.append(Vector3.UP)
			colors.append(Color(0,.22 if shot[8]<3 else 0,0))
			if row>0 and row<=H and col:
				var k=pos.size()-1
				ids.append_array(PackedInt32Array([k-W-1,k-1,k-W,k-1,k,k-W]))
	for row in range(1,H+2):
		for col in range(1,W-1):
			var k=row*W+col
			normals[k]=(pos[k+1]-pos[k-1]).cross(pos[k+W]-pos[k-W]).normalized()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pos
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_INDEX]=ids
	strips[index].arrays=data

func material():
	var mat=preload("res://world/mountain_material.gd").make()
	mat.set_shader_parameter("summit",float(shot[5]))
	if shot[0] in ["mesa","plateau","highland"]:
		mat.set_shader_parameter("snow_band",Vector2(1.13,1.25))
	if shot[0]=="massif":
		mat.set_shader_parameter("snow_band",Vector2(.43,.60))
		mat.set_shader_parameter("snow_slope",.45)
	return mat

func place(b,group,id,side,depth,size,sink=0.,turn=INF):
	var p=local_point(side,depth)
	var x=shot[1]+p.x
	var z=shot[2]+p.z
	b.place(group,id,x,z,size,rng.randf()*TAU if turn==INF else turn,0,b.field.height(x,z)-sink*size)

func decorate():
	var terrain=fold.new(74)
	var b=Batch.new(terrain,shot[1],shot[2])
	if shot[0] in ["plateau","folds"]:return b
	var side=shot[9]
	place(b,"Trees",shot[8],side*5.8,6.4,.89,.12)
	place(b,"Trees",shot[8],side*9.,10.,.83,.12)
	place(b,"Stone",3,-side*3.6,5.8,1.2,.14)
	place(b,"Stone",5,-side*2.65,5.,.72,.12)
	if shot[0] in ["massif","highland"]:
		place(b,"Relics",0,-side*7.8,17.5,.51,.08,shot[3])
	for i in 180:
		var d=rng.randf_range(28,315)
		var x=rng.randf_range(-.92,.92)
		if absf(x)<.33 and (d<135 or shot[0]=="highland"):continue
		var kind=shot[8] if i%4==0 else 6+i%3
		place(b,"Trees",kind,x*d,d,rng.randf_range(.44,1.18),.13)
	# Group low-detail groves along the lower slopes.
	for i in 70:
		var depth=rng.randf_range(110,1150)
		var centre=rng.randf_range(-.91,.91)*depth
		if shot[0]=="highland" and absf(centre)<depth*.38:continue
		var id=shot[8] if i%5==0 else 6+i%3
		for j in 42:
			var p=local_point(centre+rng.randfn(0,19),depth+rng.randfn(0,25))
			var x=shot[1]+p.x
			var z=shot[2]+p.z
			var size=rng.randf_range(.7,1.5)
			b.place("Trees",id,x,z,size,rng.randf()*TAU,1,terrain.height(x,z)-.16*size)
	for i in 90:
		var d=rng.randf_range(3.5,48.)
		var x=rng.randf_range(-.85,.85)
		place(b,"Stone",i%7,x*d,d,rng.randf_range(.08,.64),.13)
	for i in 6900:
		var d=rng.randf_range(2.4,37)
		var x=rng.randf_range(-.87,.87)*d
		var bloom=i%18==0
		place(b,"Wildflowers" if bloom else "Meadow",i%3,x,d,rng.randf_range(.55,1.05),.025)
	b.trim()
	return b

func write_gallery():
	var cards=""
	for row in SHOTS:
		var name=row[0]
		cards+='<a href="%s.png"><img src="%s.png" alt="%s"><h2>%s</h2><span>E %d m &nbsp; / &nbsp; N %d m</span></a>\n'%[name,name,name,name.replace("-"," ").capitalize(),row[1],-row[2]]
	var layout=FileAccess.get_file_as_string(OS.get_environment("WINDHALOS_LAB")+"/gallery.html")
	var file=FileAccess.open(out+"index.html",FileAccess.WRITE)
	file.store_string(layout.replace("<!-- views -->",cards))
