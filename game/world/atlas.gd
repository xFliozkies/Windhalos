extends "bench.gd"
# Height queries stay 64-bit in script. Each noise domain is bounded and
# cross-fades at its positive edge to the next independently salted domain.
const TILE=8192.
const BLEND=576.
const SIZE=48
const PROFILE_NAMES=["Moonbloom Reach","Windgrass Plains","Amber Savanna","Redglass Desert"]
var code:int
var generation:int
var moisture=FastNoiseLite.new()
var continental=FastNoiseLite.new()
var climate=FastNoiseLite.new()
var details=FastNoiseLite.new()

func _init(s:int,version:int=0):
	super()
	code=s
	generation=version
	moisture.seed=s^73119
	moisture.frequency=.0047
	moisture.fractal_octaves=2
	continental.seed=s
	continental.frequency=.00186
	continental.fractal_octaves=4
	continental.domain_warp_enabled=true
	continental.domain_warp_amplitude=87.
	continental.domain_warp_frequency=.0038
	continental.domain_warp_fractal_lacunarity=2.
	continental.domain_warp_fractal_octaves=3
	climate.seed=s^10061
	climate.frequency=.0033
	climate.fractal_octaves=3
	details.seed=s^432032
	details.frequency=.028
	details.fractal_octaves=4
	ridge.seed=s^57243
	ridge.frequency=.0048

func raw(tex:FastNoiseLite,x:float,z:float,ix:int,iz:int)->float:
	var h=hash(Vector2i(ix,iz)) if ix or iz else 0
	return tex.get_noise_2d(x+(h&16383),z+((h>>14)&16383))

func sample(tex:FastNoiseLite,x:float,z:float)->float:
	var ix=floori((x+4096.)/TILE)
	var iz=floori((z+4096.)/TILE)
	x-=ix*TILE
	z-=iz*TILE
	var v=raw(tex,x,z,ix,iz)
	if x>4096.-BLEND:
		v=lerpf(v,raw(tex,x-TILE,z,ix+1,iz),smoothstep(4096.-BLEND,4096.,x))
	if z>4096.-BLEND:
		var w=raw(tex,x,z-TILE,ix,iz+1)
		if x>4096.-BLEND:w=lerpf(w,raw(tex,x-TILE,z-TILE,ix+1,iz+1),smoothstep(4096.-BLEND,4096.,x))
		v=lerpf(v,w,smoothstep(4096.-BLEND,4096.,z))
	return v

func site(i:int,j:int)->bool:
	return (absi(i)>1 or absi(j)>1) and hash(Vector3i(i,j,code))%23==0

func natural(x:float,z:float)->float:
	var land=sample(continental,x,z)
	var hills=sample(details,x,z)
	var m=smoothstep(.08,.62,land)
	var valley=6.+land*29.+hills*(2.5+m*9.)
	var run=absf(sample(climate,x+164.,z-553.))
	valley-=(1.-smoothstep(.009,.085,run))*smoothstep(-.41,-.13,-land)*8.
	if m>0.:
		valley+=m*(42.+sample(ridge,x,z)*66.)
	return valley

func height(x:float,z:float)->float:
	var r=x*x+z*z
	if r<1600.:return super(x,z)
	var v=natural(x,z)
	if r<11025.:
		var old=super(x,z)
		v=lerpf(old,v,smoothstep(42.,105.,sqrt(r)))
	if r<2304.:return v
	var i=roundi(x/SIZE)
	var j=roundi(z/SIZE)
	var relief=1.
	if site(i,j):
		var center=natural(i*SIZE,j*SIZE)
		if center>.4 and center<36.:
			var d=maxf(absf(x-i*SIZE),absf(z-j*SIZE))
			v=lerpf(center,v,smoothstep(6.,19.,d))
			if generation==1:relief=smoothstep(12.,23.,d)
	if generation==1 and relief>0.:
		v+=relief*lowland_relief(x,z,v)
	return v

func lowland_relief(x:float,z:float,y:float)->float:
	if x*x+z*z<=650.*650. or y<=.65 or y>=25.:return 0.
	# Test the wetter height too, so a dip cannot bring relief into the rainforest.
	var profile=terrain_profile(x,z,y,emerald(x,z,maxf(0.,y-5.)))
	if profile.z<=0.:return 0.
	var bend=sample(climate,x*.41+173.,z*.41-269.)*4.
	var plains=1.65*sin(x*.024+z*.016+bend)
	var rise=y+1.9*sin(z*.029-x*.018+bend)
	var tier=rise/4.
	var savanna=4.*(floorf(tier)+smoothstep(.24,.76,fposmod(tier,1.)))-y
	var phase=x*.074+z*.044+bend+posmod(code,1024)*.017
	var dunes=3.8*cos(phase+.68*cos(phase))
	var ridge_phase=x*.066-z*.039+bend*1.3
	var reach=5.*pow(.5+.5*cos(ridge_phase),4.)-1.2
	var temperate=lerpf(reach,plains,profile.y)
	var warm=lerpf(savanna,dunes,profile.y)
	# Fade relief toward the shoreline to keep the waterline fixed.
	return lerpf(temperate,warm,profile.x)*profile.z*smoothstep(.65,6.65,y)

func hue(x:float,z:float)->float:
	if x*x+z*z<2100.:return 0.
	return smoothstep(.09,.51,sample(climate,x,z))*smoothstep(46.,96.,sqrt(x*x+z*z))

func path(x:float,z:float)->float:
	if absf(x)<42 and absf(z)<42:return super(x,z)*(1.-smoothstep(23.,40.,absf(z)))
	return 0.

func terrain_profile(x:float,z:float,y:float,rain:float)->Vector3:
	var radius_squared=x*x+z*z
	if radius_squared<=650.*650. or y<=.65 or y>=25. or rain>=.4:return Vector3.ZERO
	var coverage=smoothstep(650.,800.,sqrt(radius_squared))*smoothstep(.65,1.5,y)
	coverage*=(1.-smoothstep(18.,25.,y))*(1.-smoothstep(.20,.40,rain))
	var warmth=smoothstep(-.18,.18,sample(climate,x,z))
	var dryness=smoothstep(-.13,.23,-sample(moisture,x,z))
	return Vector3(warmth,dryness,coverage)

func lowland_openness(x:float,z:float,y:float,rain:float)->float:
	var profile=terrain_profile(x,z,y,rain)
	var cool_open=.56*profile.y
	var warm_open=lerpf(.63,.94,profile.y)
	return lerpf(cool_open,warm_open,profile.x)*profile.z

func lowland_plants(b,lod:int,cell_seed:int):
	var rng=RandomNumberGenerator.new()
	rng.seed=cell_seed^52711
	for i in 160:
		var x:float=b.cx+rng.randf_range(-24.,24.)
		var z:float=b.cz+rng.randf_range(-24.,24.)
		var scale=rng.randf_range(.65,1.24)
		var angle=rng.randf()*TAU
		var chance=rng.randf()
		var y=height(x,z)
		var profile=terrain_profile(x,z,y,emerald(x,z,y))
		if profile.z<.45:continue
		var id=int(profile.x>=.5)*2+int(profile.y>=.5)
		var patch=sample(details,x*2.,z*2.)
		var cover=lerpf(.57,1.,smoothstep(-.24,.32,patch))*smoothstep(.45,.95,profile.z)
		var rate=[.58,.52,.44,.16][id]
		if chance<cover*rate and slope(x,z).y>.82:
			b.place("Wildflowers",10+id,x,z,scale,angle,lod,y-.04)

func region(x:float,z:float)->String:
	var y=height(x,z)
	if x*x+z*z<50*50:return "Sunlake Grove"
	if y>49:return "The Pale Crown"
	if y>25:return "Slate Highlands"
	if y<.65:return "Mirrorwater"
	var rain=emerald(x,z,y)
	if rain>.5:return "Emerald Rainforest"
	var profile=terrain_profile(x,z,y,rain)
	if profile.z>=.5:return PROFILE_NAMES[int(profile.x>=.5)*2+int(profile.y>=.5)]
	if hue(x,z)>.48:return "Saffron Downs"
	if sample(climate,x,z)<-.11:return "Jade Wood"
	return "Cinder Vale"

func populate(b,lod:int,density:float,footprints_only=false):
	var cx:float=b.cx
	var cz:float=b.cz
	var rng=RandomNumberGenerator.new()
	var cell=Vector3i(roundi(cx/SIZE),roundi(cz/SIZE),code)
	var cell_seed=hash(cell)
	rng.seed=cell_seed
	var thinning:RandomNumberGenerator
	if generation==1 and (absf(cx)+24.)**2+(absf(cz)+24.)**2>650.*650.:
		thinning=RandomNumberGenerator.new()
		# Keep the placement draws for the original candidates independent of thinning.
		thinning.seed=cell_seed^37463
	if cell.x==0 and cell.y==0:
		garden(b)
	if site(cell.x,cell.y) and height(cx,cz)>.4 and height(cx,cz)<36.:
		var tilt=rng.randf_range(-.35,.35)
		b.place("Relics",0,cx,cz,rng.randf_range(.79,1.18),tilt,mini(1,lod))
		for n in range(rng.randi_range(1,5)):
			var a=n*1.91+tilt
			b.place("Relics",1+int(n%2),cx+sin(a)*8.,cz+cos(a)*8.,rng.randf_range(.64,1.1),a,mini(lod,1))
	if lod>2:return
	var salt=rng.randi()
	for j in range(7):
		for i in range(7):
			var x=cx-24.+(i+rng.randf_range(.19,.81))*SIZE/7.
			var z=cz-24.+(j+rng.randf_range(.19,.81))*SIZE/7.
			if (absf(x)<22. and absf(z)<33.) or (b.rings.size() and absf(x-cx)<11. and absf(z-cz)<12.):continue
			var y=height(x,z)
			if y<-.45 or y>52:continue
			var slope_y=slope(x,z).y
			var cool=sample(climate,x,z)
			var patch=sample(details,x*.65,z*.65)
			var chance=clampf(.29+.76*patch-cool*.52,.04,.88)
			var style=rng.randf()
			if y>.25 and slope_y>.829 and style<chance and y<38:
				var tree=rng.randi()%2+4 if cool<-.11 else (rng.randi()%4 if cool<.18 else 3)
				if y>18:tree=6+int(style*913)%3
				elif y<1.45:tree=11+int(style*617)%2
				elif cool<-.11 and patch>.14:tree=9+int(style*409)%2
				elif style<.027:tree=13
				var scale=rng.randf_range(.54,1.28)
				var a=rng.randf()*TAU
				var ground=y-.1-scale*(1.-slope_y)*.86
				var rain=emerald(x,z,y)
				if thinning and thinning.randf()<lowland_openness(x,z,y,rain):continue
				var old=tree
				if rain>fmod(a*7.,1.) and y>1. and slope_y>.88:
					tree=14+int(a*11)%2 if scale>.86 and slope_y>.96 and rain>.6 else 16
					b.original[Vector3(x-cx,ground,z-cz)]=old
				b.place("Trees",tree,x,z,scale,a,lod,ground)
			elif style>.938 or (slope_y<.8 and style>.64):
				var tall=style>.982 or slope_y<.62
				var typeid=rng.randi()%4+8 if tall else rng.randi()%8
				var scale=rng.randf_range(1.1,3.54) if tall else rng.randf_range(.54,1.78)
				b.place("Stone",typeid,x,z,scale,rng.randf()*TAU,mini(lod,1),y-.085*scale,"cliff" if slope_y<.62 else "boulder")
	if footprints_only:return
	# Only the source chunk owns the ribbon. All nearby chunks clear its course.
	for ix in range(-3,4):
		for iz in range(-3,4):
			var sx=cx+ix*24
			var sz=cz+iz*24
			if emerald(sx,sz,8.)<.41:continue
			var course=spring(sx,sz)
			if course.is_empty():continue
			if lod<2:
				for pt in course:
					if absf(pt.x-cx)<26 and absf(pt.z-cz)<26:b.banks.append(pt-Vector3(cx,0,cz))
			for key in b.objects.keys():
				if key[0]!="Trees":continue
				var kept=[]
				for t in b.objects[key]:
					var blocked=false
					for pt in course:
						if Vector2(t.origin.x+cx-pt.x,t.origin.z+cz-pt.z).length()<2.3:
							blocked=true
							break
					if not blocked:kept.append(t)
				if kept.is_empty():b.objects.erase(key)
				else:b.objects[key]=kept
	b.trees_clear()
	if lod>1:return
	for iz in range(-1,2):
		for ix in range(-1,2):
			if ix==0 and iz==0:continue
			var other=b.get_script().new(self,cx+48*ix,cz+48*iz)
			populate(other,2,density,true)
			for rect in other.footprints:
				rect[0]+=Vector3(ix*48,0,iz*48)
				if absf(rect[0].x)<31 and absf(rect[0].z)<31:b.footprints.append(rect)
	rng.seed=salt
	for i in range(1660):
		var x=cx+rng.randf_range(-24.,24.)
		var z=cz+rng.randf_range(-24.,24.)
		var y=height(x,z)
		if y<-.24 or y>49.:continue
		var patch=sample(details,x*4.2,z*4.2)
		var scale=rng.randf()
		if i<320:
			var s=.037+scale*scale*(.17 if y>.44 else .52)
			b.place("Stone",rng.randi()%8,x,z,s,i,1,y-.06*s)
		elif y>.09 and path(x,z)<.46 and (patch>.075 or y<.61):
			if slope(x,z).y<.73:continue
			var k=0 if patch<.22 else (1 if patch<.39 else 2)
			if scale<.15:k=3
			if scale<.054:k=5
			if scale<.021:k=4
			if y<.61:k=6
			var bloom_scale=rng.randf_range(.75,1.34)
			if k<3:
				var rain=emerald(x,z,y)
				if rain>.56 and i%8:continue
				if thinning and thinning.randf()<.85*lowland_openness(x,z,y,rain):continue
			b.place("Wildflowers",k,x,z,bloom_scale,i,lod,y-.034)
	if thinning:lowland_plants(b,lod,cell_seed)
	rng.seed=salt+992
	for i in 104:
		var x=cx+rng.randf_range(-23.,23.)
		var z=cz+rng.randf_range(-23.,23.)
		if height(x,z)>.16 and path(x,z)<.5 and slope(x,z).y>.76:
			b.place("Forage",i%3,x,z,rng.randf_range(.8,1.3),i,0)
	if cx==0 and cz==0:
		var start_id=0
		for a in [[-1,8],[-.8,7.5],[-1.4,6.8],[0,6.4],[.2,7.1],[.5,6.8],[-1.4,8.7],[.8,7.5]]:
			b.place("Forage",start_id%3,a[0],a[1],1.24,a[0],0)
			start_id+=1
		for n in 4:b.place("Wildflowers",2,-1.9+n*.46,9.55,1.,n,lod)
		for j in 18:
			var z=-2.-j*.52
			for i in range(-32,10):
				var x=i*.25
				if height(x,z)>.14:
					b.place("Wildflowers",6,x,z,1.,j,lod)
					break
	var fresh=RandomNumberGenerator.new()
	fresh.seed=hash(cell)^9041
	for i in 156:
		var x=cx+fresh.randf_range(-24,24)
		var z=cz+fresh.randf_range(-24,24)
		var y=height(x,z)
		if y>.18 and emerald(x,z,y)>fresh.randf() and sample(details,x*2,z*2)>-.18:
			b.place("Wildflowers",9 if i%11==0 else 8,x,z,.62+fresh.randf()*.74,i,lod,y-.06)
	for dx in [0,24]:
		for dz in [0,24]:
			var line=spring(cx+dx,cz+dz)
			if line.is_empty():continue
			b.channels.append(line)
			for n in range(1,line.size()-1):
				var edge=line[n]+(line[n+1]-line[n]).cross(Vector3.UP).normalized()*(.8 if n%2 else -.8)
				b.place("Stone",n%4,edge.x,edge.z,.29,n,1,height(edge.x,edge.z)-.08)
				if n%3==0 and slope(edge.x,edge.z).y>.82:b.place("Wildflowers",8,edge.x,edge.z,.71,n,lod)
			var bank=line[2]+(line[3]-line[2]).cross(Vector3.UP).normalized()*1.37
			b.place("Wildflowers",7,bank.x,bank.z,1.24,0.,lod)
	if lod:
		b.trim()
		return
	rng.seed=salt+1313
	for i in range(int(8990*density)):
		var x=cx+rng.randf_range(-24.,24.)
		var z=cz+rng.randf_range(-24.,24.)
		var y=height(x,z)
		if y<.24 or y>44. or path(x,z)>.45+rng.randf()*.38:continue
		var blob=sample(details,x*5.,z*5.)
		if y>24. and blob<.1:continue
		var rain=emerald(x,z,y)
		if rain>.44 and i%6:continue
		var scale=.56+rng.randf()*.73
		if thinning and thinning.randf()<.92*lowland_openness(x,z,y,rain):continue
		b.place("Meadow",3 if y>21 else (2 if blob<-.16 else (4 if hue(x,z)>.42 else int(blob>.33))),x,z,scale,i,int(i%3!=0),y)
	b.trim()

func emerald(x:float,z:float,y:float)->float:
	if x*x+z*z<8100. or y>31. or y<-.5:return 0.
	var humidity=sample(moisture,x,z)-sample(climate,x,z)*.31
	return smoothstep(90.,132.,sqrt(x*x+z*z))*smoothstep(.075,.365,humidity+.11-y*.006)*(1.-smoothstep(19.,31.,y))

func spring(x,z):
	var y=height(x,z)
	var points=[]
	if y<3 or y>21 or emerald(x,z,y)<.62:return points
	var p=Vector3(x,y,z)
	points.append(p)
	var steep=0.
	for step in 48:
		var best=p
		for i in 12:
			var q=p+Vector3.RIGHT.rotated(Vector3.UP,i*PI/6)*1.25
			q.y=height(q.x,q.z)
			if q.y<best.y:best=q
		if p.y-best.y<.026:return []
		steep=maxf(steep,p.y-best.y)
		points.append(best)
		p=best
		if p.y<-.24:
			if steep>.62 and points.size()>8:return points
			return []
	return []
