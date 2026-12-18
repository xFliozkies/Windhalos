extends "fold.gd"
# Save identity includes the starting region and placement policy. Fold's
# separate hash version keeps the approved geography outside the blend.
const GENERATOR="highlands-1"
const GROVE=768.
const OUTER=6000.
var grove

func _init(seed_id:int):
	super(seed_id)
	grove=preload("atlas.gd").new(seed_id)

func height(x:float,z:float)->float:
	var radius2=x*x+z*z
	if radius2<=GROVE*GROVE:return grove.height(x,z)
	var y=super(x,z)
	if radius2>=OUTER*OUTER:return y
	var r=sqrt(radius2)
	# Soften the legacy relief before gaining the belt's regional height.
	var apron=lerpf(grove.height(x,z),8.+sample(continental,x*.12,z*.12)*12.,smoothstep(GROVE,1800.,r))
	return lerpf(apron,y,smoothstep(1200.,OUTER,r))

func region(x:float,z:float)->String:
	if x*x+z*z<OUTER*OUTER or height(x,z)<52.:return super(x,z)
	var report={}
	evaluate(x,z,report)
	return report.form.capitalize()

func populate(b,lod:int,density:float,footprints_only=false):
	# Keep the original placement pass in the grove and low valleys,
	# including the stream network, interactive resources and draw order.
	var x:float=b.cx
	var z:float=b.cz
	if x*x+z*z<GROVE*GROVE:
		grove.populate(b,lod,density,footprints_only)
		return
	if height(x,z)<45.:
		super(b,lod,density,footprints_only)
		return
	var i=roundi(x/SIZE)
	var j=roundi(z/SIZE)
	var rng=RandomNumberGenerator.new()
	rng.seed=hash([GENERATOR,code,i,j,"canopy"])
	var y=height(x,z)
	if site(i,j) and slope(x,z).y>.994 and y<2400.:
		b.place("Relics",0,x,z,.88,rng.randf_range(-.35,.35),mini(1,lod),y)
	if lod>3:return
	var cover=1.-smoothstep(1050.,2150.,y)
	var woodland=smoothstep(-.28,.38,sample(moisture,x*.38,z*.38))*cover
	for k in 24:
		var px=x+rng.randf_range(-23.,23.)
		var pz=z+rng.randf_range(-23.,23.)
		if !b.clear_of(Vector3(px-x,0,pz-z),1.):continue
		var h=height(px,pz)
		var up=slope(px,pz).y
		var draw=rng.randf()
		var angle=rng.randf()*TAU
		if up>.84 and draw<woodland*.68:
			var id=6+rng.randi()%3
			if h<650 and sample(climate,px,pz)>.08:id=rng.randi()%6
			b.place("Trees",id,px,pz,rng.randf_range(.65,1.22),angle,mini(1,lod),h-.15)
		elif draw>.91:
			b.place("Stone",rng.randi()%12,px,pz,rng.randf_range(.55,1.9),angle,mini(1,lod),h-.12,"cliff" if up<.62 else "boulder")
	# Keep the same random draws and clearance checks through the last
	# tree LOD. Only the submitted rock meshes disappear at this distance.
	if lod==3:
		for key in b.objects.keys():
			if key[0]=="Stone":b.objects.erase(key)
	if footprints_only or lod>1:return
	# Ground cover uses its own draw stream. Keep harvestables independent
	# of quality and clear neighbouring trunks before trimming grass.
	for dz in range(-1,2):
		for dx in range(-1,2):
			if !dx and !dz:continue
			var other=b.get_script().new(self,x+dx*SIZE,z+dz*SIZE)
			populate(other,2,density,true)
			for rect in other.footprints:
				rect[0]+=Vector3(dx*SIZE,0,dz*SIZE)
				if absf(rect[0].x)<31 and absf(rect[0].z)<31:b.footprints.append(rect)
	rng.seed=hash([GENERATOR,code,i,j,"meadow"])
	for k in 200+(int(4200*density*cover) if lod==0 else 0):
		var px=x+rng.randf_range(-24.,24.)
		var pz=z+rng.randf_range(-24.,24.)
		var h=height(px,pz)
		if k<36:
			b.place("Forage",k%3,px,pz,1.,k,0,h)
		elif cover>0 and sample(details,px*2.,pz*2.)>-.18:
			if k<200:
				b.place("Wildflowers",k%6,px,pz,.9,k,lod,h-.03)
			else:
				b.place("Meadow",k%5,px,pz,rng.randf_range(.58,1.13),k,k%2,h)
	b.trim()
