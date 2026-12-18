extends Node3D
const wood="84452e"
const gold="ffc052"
const iron="475973"
const sea="087e80"
const edge="c3e2db"
# Radius and height pairs, from foot to lip. The inventory uses the same profiles.
const flasks={
	"violet dye":[Vector2(6,0),Vector2(14,16),Vector2(5,29),Vector2(5,37)],
	"coral dye":[Vector2(10,0),Vector2(16,5),Vector2(18,14),Vector2(15,22),Vector2(7,27),Vector2(7,32)],
	"sun dye":[Vector2(16,0),Vector2(17,5),Vector2(5,23),Vector2(5,36)]
}
var surface
var item=""
func piece(mesh,p,c,rot=Vector3.ZERO):
	var m=MeshInstance3D.new()
	m.mesh=mesh
	m.position=p
	m.rotation=rot
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(c)
	mat.roughness=.67
	if c in [gold,iron,edge]:
		mat.metallic=.48
		mat.roughness=.36
	m.material_override=mat
	add_child(m)
	return m
func rod(a,b,r,c,end=-1):
	var mesh=CylinderMesh.new()
	mesh.radial_segments=12
	mesh.top_radius=r if end<0 else end
	mesh.bottom_radius=r
	mesh.height=a.distance_to(b)
	var m=piece(mesh,(a+b)*.5,c)
	m.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return m
func box(p,size,c,rot=Vector3.ZERO):
	var m=BoxMesh.new()
	m.size=size
	return piece(m,p,c,rot)
func loop(p,r,w,c,rot=Vector3.ZERO):
	var m=TorusMesh.new()
	m.inner_radius=r-w
	m.outer_radius=r+w
	m.rings=24
	return piece(m,p,c,rot)
func flask(id):
	var profile=flasks[id]
	var pigment=Color(preload("pack.gd").dyes[id])
	var lip=profile.back()
	var unit=.008
	for i in range(1,profile.size()):
		var a=profile[i-1]
		var b=profile[i]
		var tint=pigment.lerp(Color.WHITE,.55) if b==lip else pigment.darkened(.19 if i==1 else 0.)
		var section=rod(Vector3.UP*a.y*unit,Vector3.UP*b.y*unit,a.x*unit,tint,b.x*unit)
		section.mesh.radial_segments=6 if id=="violet dye" else 16
	rod(Vector3.UP*lip.y*unit,Vector3.UP*(lip.y+6)*unit,lip.x*unit,wood,(lip.x+1)*unit)
	for h in [lip.y-2,lip.y]:
		loop(Vector3.UP*h*unit,(lip.x+1)*unit,1.25*unit,gold)
	loop(Vector3.UP*unit,profile[0].x*unit,1.3*unit,brass())
	match id:
		"violet dye":
			box(Vector3(0,.128,.103),Vector3(.053,.053,.025),gold,Vector3(0,0,PI/4))
		"coral dye":
			for i in 5:
				var p=Vector2.from_angle(i*TAU/5)*.025
				var petal=SphereMesh.new()
				petal.radius=.016
				petal.height=.032
				petal.radial_segments=8
				petal.rings=4
				piece(petal,Vector3(p.x,.112+p.y,.135),edge)
			rod(Vector3(0,.112,.14),Vector3(0,.112,.156),.014,gold)
		"sun dye":
			loop(Vector3(0,.226,0),.083,.009,gold,Vector3(PI/2,0,0))
			loop(Vector3.UP*.054,.126,.009,sea)
func make(id,lib,water=0):
	item=id
	match id:
		"violet dye","coral dye","sun dye":flask(id)
		"axe","hammer":
			rod(Vector3.DOWN*.185,Vector3.UP*.47,.025,wood,.018)
			for i in 7:rod(Vector3.UP*(i*.025-.08),Vector3.UP*(i*.025-.063),.027,sea)
			for y in [-.174,.335,.452]:rod(Vector3.UP*y,Vector3.UP*(y+.018),.031,gold)
			if id=="hammer":
				box(Vector3(0,.403,0),Vector3(.114,.112,.243),iron)
				for i in [-1,1]:box(Vector3(0,.403,.092*i),Vector3(.12,.12,.019),gold)
			else:
				for i in 13:
					var y=.385-i*.003
					var h=.085+i*.007
					box(Vector3(0,y,.015*i-.045),Vector3(.062-.0037*i,h,.016),iron if i<10 else edge,Vector3(-.13,0,0))
				box(Vector3(0,.391,0),Vector3(.073,.073,.07),gold)
		"shears":
			for s in [-1,1]:
				loop(Vector3(0,0,.044*s),.042,.009,gold,Vector3(0,0,PI/2))
				rod(Vector3(.008*s,.024,.04*s),Vector3(.008*s,.269,-.062*s),.018,edge,.001)
			rod(Vector3(-.028,.11,0),Vector3(.028,.11,0),.018,brass())
		"bucket","planter","stone planter","stump","log":
			var bucket=id=="bucket"
			var raw=id in ["stump","log"]
			var stone=id=="stone planter"
			var r=.147 if bucket else (.43 if id=="stump" else .16 if raw else .335)
			var h=.285 if bucket else (.76 if id=="log" else .43)
			rod(Vector3.DOWN*.09,Vector3.UP*(h*.92 if raw else .06),r*.82,"503032",r*.91)
			for j in 16:
				var a=TAU*j/16
				var p=Vector3(sin(a),0,cos(a))
				rod(p*r*.82-Vector3.UP*.083,p*r*.93+Vector3.UP*h,r*.189,["858ea3","a5b5bd"][j%2] if stone else [wood,"a8653d","734232"][j%3],r*.196)
			if raw:
				rod(Vector3.UP*(h-.052),Vector3.UP*h,r,"df9e58")
				for i in 4:loop(Vector3.UP*h,(i+1)*r*.18,.005,wood)
			else:
				for f in [.14,.79,.94]:loop(Vector3.UP*h*f,r*(1.01+.11*f),.016,sea if f<.9 else gold)
				if bucket:
					loop(Vector3.UP*h,.167,.013,iron,Vector3(PI/2,0,0))
					if water:surface=rod(Vector3.UP*.067,Vector3.UP*(.07+.049*water),.119,"23c6d3")
				else:rod(Vector3.UP*.07,Vector3.UP*.39,.305,"43252a")
		"chest":
			for i in 5:
				box(Vector3(0,.055+i*.114,0),Vector3(.98,.109,.625),wood if i%2 else "9d5738")
			for s in [-1,1]:
				for t in [-1,1]:box(Vector3(.412*s,.223,.255*t),Vector3(.108,.776,.11),iron)
				box(Vector3(.31*s,.53,0),Vector3(.066,.19,.663),sea)
			for y in [.08,.44,.596]:box(Vector3(0,y,0),Vector3(1.,.028,.66),gold)
			for s in [-1,1]:
				loop(Vector3(0,.431,.345*s),.082,.016,gold,Vector3(PI/2,0,0))
				box(Vector3(0,.43,.344*s),Vector3(.063,.063,.028),gold,Vector3(0,0,PI/4))
		_:
			var m=MeshInstance3D.new()
			var n=id.trim_suffix(" cutting")
			var flower=lib.flower_items.find_key(n)
			if n in ["flint","branch","pebble"]:m.mesh=lib.mesh("Forage",["branch","flint","pebble"].find(n),0)
			elif n.ends_with("sapling"):
				m.mesh=lib.mesh("Trees",{"fig sapling":14,"kapok sapling":15,"laurel sapling":16}.get(n,0),1)
				m.scale=Vector3.ONE*.11
			elif n in ["stone"]:m.mesh=lib.mesh("Stone",1,0);m.scale=Vector3.ONE*.17
			elif flower!=null:
				m.mesh=lib.mesh("Wildflowers",flower,0)
			elif n=="timber":box(Vector3.UP*.09,Vector3(.72,.18,.26),wood)
			else:
				for i in 5:loop(Vector3.UP*(.025+i*.026),.127,.022,"e5a245")
			add_child(m)
	return self
func brass():return "ad663b"
