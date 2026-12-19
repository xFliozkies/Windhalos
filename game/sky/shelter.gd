extends RefCounted

# A quarter-metre grid stays aligned to the world as the camera moves.
const RESOLUTION=192
const SCALE=4.
var image:=Image.create(RESOLUTION,RESOLUTION,false,Image.FORMAT_RGF)
var texture=ImageTexture.create_from_image(image)
var center=Vector2.INF
var trees={}
var scan=0.

func update(game,dt):
	var eye=Vector2(game.cam.position.x,game.cam.position.z)
	var next_center=eye.snapped(Vector2(4.,4.))
	scan-=dt
	if scan>0. and center==next_center:return
	scan=.2
	var nearby={}
	for key in game.world.active:
		var chunk=game.world.active[key]
		if chunk.lod!=0:continue
		var base=chunk.node.position
		if absf(base.x-eye.x)>66. or absf(base.z-eye.y)>66.:continue
		for tree in chunk.trees:
			if tree.variant==13:continue
			if game.record.changes.get(tree.key,0.)>game.record.elapsed:continue
			var transform=tree.t
			transform.origin+=base
			if Vector2(transform.origin.x,transform.origin.z).distance_squared_to(next_center)<42.*42.:
				nearby[transform]=tree.mm.mesh
	for key in game.work.placed:
		if game.record.sites.has(key) and game.record.sites[key].kind.ends_with("sapling"):
			var plant=game.work.placed[key].get_node_or_null("Crown")
			if not plant:continue
			nearby[plant.global_transform]=plant.mesh
	if nearby==trees and center==next_center:return
	trees=nearby
	center=next_center
	var origin=center-Vector2.ONE*RESOLUTION/(2.*SCALE)
	var crowns=[]
	for transform:Transform3D in trees:
		var scale:=transform.basis.x.length()
		if not trees[transform].has_meta("canopy"):continue
		for cluster:Vector4 in trees[transform].get_meta("canopy"):
			var p:=transform*Vector3(cluster.x,cluster.y,cluster.z)
			var radius:=cluster.w*scale
			var pixel=(Vector2(p.x,p.z)-origin)*SCALE-Vector2(.5,.5)
			var extent:=radius*SCALE
			if minf(pixel.x,pixel.y)<-extent or maxf(pixel.x,pixel.y)>=RESOLUTION+extent:continue
			crowns.append(Vector4(pixel.x,pixel.y,p.y+radius*.45,extent))
	# Draw the highest canopy last where crowns overlap.
	crowns.sort_custom(func(a,b):return a.z<b.z)
	image.fill(Color(0.,0.,0.))
	for crown:Vector4 in crowns:
		var height:=Color(crown.z,1.,0.)
		for y:int in range(maxi(0,ceili(crown.y-crown.w)),mini(RESOLUTION,floori(crown.y+crown.w)+1)):
			var dy:=y-crown.y
			var dx:=sqrt(maxf(0.,crown.w*crown.w-dy*dy))
			var left:=ceili(crown.x-dx)
			image.fill_rect(Rect2i(left,y,floori(crown.x+dx)-left+1,1),height)
	texture.update(image)
	for material in [game.life.rain.draw_pass_1.material,game.world.mat,game.sky.water]:
		material.set_shader_parameter("canopy",texture)
		material.set_shader_parameter("canopy_region",Vector3(origin.x,origin.y,SCALE/RESOLUTION))
