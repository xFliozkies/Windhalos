extends Node3D
const Batch=preload("batch.gd")
const Atlas=preload("atlas.gd")
const Geology=preload("geology.gd")
const Highlands=preload("highlands.gd")
const Rings=preload("rings.gd")
const MountainMaterial=preload("mountain_material.gd")
const WIDTH=48
var changes={}
var pins=[]
var elapsed=0.
var field
var lib
var water:ShaderMaterial
var mat=ShaderMaterial.new()
var active={}
var pending={}
var queue=[]
var anchor=Vector2i.ZERO
var last=Vector2(1e8,1e8)
var rings=[]
var quality=2
var jobs=0
var work_ms=0.
var max_ms=0.
var removed=0
var distance_limit=720
var ready_to_walk=false
var horizon
var horizon_job={}
var coverage=Image.create(96,96,false,Image.FORMAT_R8)
var mask=ImageTexture.create_from_image(coverage)
var distant=ShaderMaterial.new()

# A second, coarser elevation shell remains visible under pending terrain.
# Only its shader samples the occupancy map. The near material keeps early Z.
# Fold's numerical caches are private to each job. Atlas is read-only.
func worker_field():
	if field is Geology:return Geology.new(field.code)
	return Highlands.new(field.code) if field is Highlands else field

func backdrop(job):
	var key=job.key
	var b=Batch.new(worker_field(),float(key.x)*WIDTH,float(key.y)*WIDTH)
	job.data=[]
	if b.field is Geology:
		# One continuous surface backs the streamed geometry at every distance.
		var terrain=b.ground(2304.,160)
		var water_surface=b.water_surface(terrain)
		var vertices:PackedVector3Array=terrain[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			vertices[i].y-=2.
		terrain[Mesh.ARRAY_VERTEX]=vertices
		job.data.append([Vector3.ZERO,terrain,water_surface])
	elif b.field is Highlands:
		for level in 2:
			var terrain=Rings.ring(b.field,b.cx,b.cz,level,Vector2i.ZERO,[],Vector2i.ZERO,1152.)
			job.data.append([Vector3.ZERO,terrain,b.water_surface(terrain)])
	else:
		# Preserve the 16 m samples and split the shell for frustum culling.
		for j in range(-1,2):
			for i in range(-1,2):
				var offset=Vector3(i*1536,0.,j*1536)
				var tile=Batch.new(b.field,b.cx+offset.x,b.cz+offset.z)
				var terrain=tile.ground(768.,96)
				job.data.append([offset,terrain,tile.water_surface(terrain)])
	job.builder=b

func update_shell(pos):
	var changed=false
	if horizon_job.has("task") and WorkerThreadPool.is_task_completed(horizon_job.task):
		WorkerThreadPool.wait_for_task_completion(horizon_job.task)
		horizon_job.staged=Node3D.new()
		horizon_job.erase("task")
	if horizon_job.has("staged"):
		var staged=horizon_job.staged
		var patch=horizon_job.data.pop_front()
		var tile=Node3D.new()
		tile.position=patch[0]
		staged.add_child(tile)
		horizon_job.builder.add_ground(tile,patch[1],distant)
		tile.get_child(0).cast_shadow=0
		if water:horizon_job.builder.add_water(tile,patch[2],water,true)
		if !horizon_job.data.is_empty():return false
		var d=horizon_job.key-anchor
		staged.position=Vector3(d.x*WIDTH,0.,d.y*WIDTH)
		if horizon:horizon.queue_free()
		horizon=staged
		add_child(horizon)
		horizon_job={}
		changed=true
	if horizon_job.is_empty() and (not horizon or Vector2(horizon.position.x-pos.x,horizon.position.z-pos.z).length()>353.):
		horizon_job={"key":anchor+Vector2i(roundi(pos.x/WIDTH),roundi(pos.z/WIDTH))}
		horizon_job.task=WorkerThreadPool.add_task(backdrop.bind(horizon_job),true)
	return changed

func _ready():
	if field is Highlands:
		mat=MountainMaterial.make(false,field is Geology)
		distant=MountainMaterial.make(true,field is Geology)
	else:
		mat.shader=preload("land.gdshader")
		mat.set_shader_parameter("gesso",preload("../stone/gesso.png"))
		mat.set_shader_parameter("meadow_map",preload("../stone/meadow.png"))
		distant.shader=Shader.new()
		distant.shader.code="#define SHELL\n"+mat.shader.code
		distant.set_shader_parameter("gesso",preload("../stone/gesso.png"))
		distant.set_shader_parameter("meadow_map",preload("../stone/meadow.png"))
	update_material_origin()
	distant.set_shader_parameter("coverage",mask)
	if water:water.set_shader_parameter("coverage",mask)
	distance_limit=[438,555,694,840,1000][quality]

func update_material_origin():
	for material in [mat,distant]:
		material.set_shader_parameter("world_offset",Vector2(anchor)*WIDTH)

func map_x(pos):return float(anchor.x)*WIDTH+pos.x
func map_z(pos):return float(anchor.y)*WIDTH+pos.z

func generate(slot):
	var start=Time.get_ticks_usec()
	var k:Vector2i=slot.key
	var b=Batch.new(worker_field(),float(k.x)*WIDTH,float(k.y)*WIDTH)
	var level:int=slot.level
	# Extend the visual boundary below the geology shell. It can differ
	# substantially from the fine surface on a steep face.
	var skirt_floor=-32. if b.field is Geology else INF
	slot.terrain=b.ground(24.,[80,36,16,8,5][level],true,skirt_floor)
	slot.water=b.water_surface(slot.terrain)
	b.field.populate(b,level,[.45,.62,.83,1.,1.12][quality])
	slot.batch=b
	slot.ms=(Time.get_ticks_usec()-start)*.001

var lan_dirty={}

func refresh_lan_changes(before,after,old_elapsed,new_elapsed,old_pins,new_pins):
	var ids=before.duplicate()
	ids.merge(after)
	for id in ids:
		if (before.get(id,0.)>old_elapsed)==(after.get(id,0.)>new_elapsed):continue
		var parts=id.split(":",false,2)
		if parts.size()<2:continue
		var cell=Vector2i(roundi(parts[0].to_float()/WIDTH),roundi(parts[1].to_float()/WIDTH))
		if active.has(cell):lan_dirty[cell]=true
	if old_pins!=new_pins:
		for pin in old_pins+new_pins:
			var center=Vector2i(roundi(pin[0]/WIDTH),roundi(pin[1]/WIDTH))
			for x in range(-1,2):
				for z in range(-1,2):
					var cell=center+Vector2i(x,z)
					if active.has(cell):lan_dirty[cell]=true
	if not lan_dirty.is_empty():last=Vector2.INF

func attach(slot):
	var k=slot.key
	lan_dirty.erase(k)
	var b=slot.batch
	var root=Node3D.new()
	root.position=Vector3((k.x-anchor.x)*WIDTH,0.,(k.y-anchor.y)*WIDTH)
	b.add_ground(root,slot.terrain,mat,slot.level==0,80 if b.field is Geology else 0)
	if water:b.add_water(root,slot.water,water)
	b.add_models(root,lib,slot.level==0,changes,pins,elapsed)
	for line in b.channels:preload("rill.gd").build(root,line,Vector3(b.cx,0,b.cz))
	if active.has(k):active[k].node.queue_free()
	add_child(root)
	active[k]={"channels":b.channels,"resources":b.resources,"trees":b.trees,"node":root,"lod":slot.level,"rings":b.rings}
	jobs+=1
	work_ms+=slot.ms
	max_ms=maxf(max_ms,slot.ms)

func plan(pos:Vector3):
	var eye=Vector2(pos.x,pos.z)
	last=eye
	queue.clear()
	var n=ceili(distance_limit/48.)
	var center=Vector2i((eye/48.).round())
	for k in active.keys():
		if (Vector2(k-anchor)*48.-eye).length()>distance_limit+75:
			active[k].node.queue_free()
			active.erase(k)
			lan_dirty.erase(k)
			removed+=1
	for j in range(-n,n+1):
		for i in range(-n,n+1):
			var rel=center+Vector2i(i,j)
			var d=(Vector2(rel)*48.-eye).length()
			if d>distance_limit:continue
			var key=anchor+rel
			if pending.has(key):continue
			var level=0 if d<74. else (1 if d<113. else (2 if d<250 else (3 if d<425 else 4)))
			if active.has(key):
				var old=active[key].lod
				if level>old and d<[86,131,279,460,2000][old]:level=old
				if level==old and not lan_dirty.has(key):continue
			queue.append({"key":key,"d":d,"level":level})
	queue.sort_custom(func(a,b):return a.d<b.d)

func tick(pos:Vector3,velocity:Vector3):
	var predicted=pos+velocity*.56
	var planned=last.distance_squared_to(Vector2(predicted.x,predicted.z))>100
	if planned:plan(predicted)
	var start=Time.get_ticks_usec()
	var changed=update_shell(pos)
	for k in pending.keys():
		var s=pending[k]
		if not WorkerThreadPool.is_task_completed(s.task):continue
		WorkerThreadPool.wait_for_task_completion(s.task)
		attach(s)
		pending.erase(k)
		changed=true
		if Time.get_ticks_usec()-start> (8000 if not ready_to_walk else 2100):break
	while queue.size() and pending.size()< (8 if not ready_to_walk else 4):
		var s=queue.pop_front()
		pending[s.key]=s
		s.task=WorkerThreadPool.add_task(generate.bind(s))
	if changed or planned:
		coverage.fill(Color.BLACK)
		for k in active:
			var uv=k-anchor+Vector2i(48,48)
			coverage.set_pixel(uv.x,uv.y,Color.WHITE)
		mask.update(coverage)
		rings.clear()
		for chunk in active.values():
			var p=chunk.node.position
			for r in chunk.rings:rings.append(p+r)
	if not ready_to_walk and horizon and active.size()>40 and (queue.is_empty() or queue[0].d>380.):ready_to_walk=true

func rebase(pos:Vector3)->Vector3:
	if absf(pos.x)<384 and absf(pos.z)<384:return Vector3.ZERO
	var offset=Vector2i(roundi(pos.x/48.),roundi(pos.z/48.))
	anchor+=offset
	update_material_origin()
	var delta=Vector3(offset.x*48.,0,offset.y*48.)
	if horizon:horizon.position-=delta
	for item in active.values():item.node.position-=delta
	last=Vector2(1e8,1e8)
	return delta

func _exit_tree():
	if horizon_job.has("staged"):horizon_job.staged.free()
	if horizon_job.has("task"):WorkerThreadPool.wait_for_task_completion(horizon_job.task)
	for item in pending.values():WorkerThreadPool.wait_for_task_completion(item.task)

func water_at(x,z,radius=.65):
	var q=Vector2(x,z)
	for chunk in active.values():
		for line in chunk.channels:
			for i in range(1,line.size()):
				var a=line[i-1]
				var b=line[i]
				var start=Vector2(a.x,a.z)
				var d=Vector2(b.x,b.z)-start
				var t=clampf((q-start).dot(d)/d.length_squared(),0,1)
				if q.distance_to(start+d*t)<radius:
					var level=lerpf(a.y,b.y,t)+.135
					return [level,maxf(0,level-field.height(x,z)),d.normalized()]
	return []
