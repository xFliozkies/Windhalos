extends "res://world/atlas.gd"
const VERSION="fold-1"
const CELL=96000.
const PROVINCE=320000.
var cache={}
var bases={}
var nearby={}
func base_at(i,j):
	var key=Vector2i(i,j)
	if !bases.has(key):
		if bases.size()>=256:bases.clear()
		bases[key]=roll("base",i,j)
	return bases[key]

func local_owners(i,j):
	var key=Vector2i(i,j)
	if !nearby.has(key):
		if nearby.size()>=16:nearby.clear()
		var list=[]
		for b in range(j-1,j+2):
			for c in range(i-1,i+2):list.append(owner(c,b))
		nearby[key]=list
	return nearby[key]

func roll(layer,i,j,index=0):
	return float(hash([VERSION,code,layer,i,j,index])&0xffffffff)/4294967296.

func owner(i,j):
	var key=Vector2i(i,j)
	if cache.has(key):return cache[key]
	if cache.size()>=256:cache.clear()
	var x=(i+.36+.28*roll("east",i,j))*CELL
	var z=(j+.36+.28*roll("south",i,j))*CELL
	var rock=province(x,z)
	var angle=rock.direction+.4*(roll("tilt",i,j)-.5)
	var a={"x":x,"z":z,"c":cos(angle),"s":sin(angle),"age":rock.age,"hard":rock.hard,
		"power":roll("lift",i,j),"phase":roll("bend",i,j)*TAU,"style":roll("form",i,j),"key":key}
	cache[key]=a
	return a

func province(x,z):
	var u=(x+12000*sin(z/71000.))/PROVINCE
	var v=(z+17000*sin(x/94000.))/PROVINCE
	var i=floori(u)
	var j=floori(v)
	u=smoothstep(0,1,u-i)
	v=smoothstep(0,1,v-j)
	var weights=[(1-u)*(1-v),u*(1-v),(1-u)*v,u*v]
	var result={"weights":weights,"cell":Vector2i(i,j),"age":0.,"hard":0.,"direction":0.,"base":0.}
	for k in 4:
		for layer in ["age","hard","direction","base"]:
			result[layer]+=weights[k]*roll(layer,i+k%2,j+k/2)
	result.direction*=PI
	return result

func center(a,t):
	return 4500*sin(t/16200+a.phase)+1350*sin(t/5500+a.phase)

func height(x:float,z:float)->float:
	return evaluate(x,z,null)

func evaluate(x,z,report):
	var u=(x+12000*sin(z/71000.))/PROVINCE
	var v=(z+17000*sin(x/94000.))/PROVINCE
	var l=floori(u)
	var m=floori(v)
	u=smoothstep(0,1,u-l)
	v=smoothstep(0,1,v-m)
	var datum=lerpf(lerpf(base_at(l,m),base_at(l+1,m),u),lerpf(base_at(l,m+1),base_at(l+1,m+1),u),v)
	var base=7+120*pow(datum,5)+16*sample(continental,x*.018,z*.018)
	var i=floori(x/CELL)
	var j=floori(z/CELL)
	var total=0.
	var dominant=0.
	if report!=null:report.merge({"province":province(x,z),"form":"plain","lift":0.,"spine":0.,"spur":0.,"pass":0.,"erosion":0.})
	for a in local_owners(i,j):
		var dx=x-a.x
		var dz=z-a.z
		if dx*dx+dz*dz>96000.**2:continue
		var t=dx*a.c+dz*a.s
		var q=dz*a.c-dx*a.s-center(a,t)
		if absf(t)>=78000 or absf(q)>=32000:continue
		var taper=1-smoothstep(42000,78000,absf(t))
		var width=1-smoothstep(12000,32000,absf(q))
		var lift=taper*width*a.power**2
		var young=1-a.age
		var giant=smoothstep(.9996,1,a.power)
		var scale=1100+young*4200+a.hard*1300+52000*giant
		# Pull a patch of the flank towards its centre in parameter space.
		# The blend decays long before the support boundary.
		var shelf=1-smoothstep(120,670,sqrt((t*.75)**2+(q-3200)**2)+45*sin(t/93))
		q=lerpf(q,3200.,shelf*.993)
		t*=1-.993*shelf
		var wave=t/2360+a.phase+.47*sin(t/3200)
		var saddle=.5-.5*cos(wave)
		var peak=1-.43*saddle-.14*absf(sin(t/1340))
		var breadth=(5300+2200*sin(t/8700+a.phase)+3800*a.age)*(1+giant)
		var r=absf(q)/breadth
		var spine=exp(-pow(r*(1+.48*tanh(q/680)),1.04+a.age))
		var spur=exp(-absf(sin(wave*.5+q/3850+.23*sin(q/960)))*3.4-r*.9)
		var folds=.5+.5*sin(q/740+.54*sin(t/1630))
		var shape=.14*exp(-r*.4)+.71*spine*peak+.29*spur*(1-spine)+.08*folds*(1-spine)
		var form="massif" if giant>.1 else ("young ridge" if young>.48 else "highland")
		if giant==0:
			if a.style<.14:
				form="volcanic cone"
				shape=.25*shape+.85*maxf(0,1-sqrt(q*q+t*t)/9500.)
			elif a.style<.32:
				form="mesa" if a.style<.22 else "plateau"
				shape=.08*shape+.66*(1-smoothstep(.68,.77,r+.05*sin(wave)))
			elif a.style<.49:
				form="domes"
				shape=.66*exp(-r*r)*(.67+.33*cos(wave))+.12*shape
			elif a.style<.62:
				form="folds"
				shape=.55*shape+.24*folds*exp(-r)
		var cut=absf(q+6200+1200*sin(t/4300)+290*sin(t/950))
		var erosion=(.05+.23*a.age)*(1-a.hard*.6)*(1-smoothstep(25,340+850*a.age,cut))
		var basin=exp(-((q-8300)/2600)**2-((t+13600)/5400)**2)
		var local=sample(continental,x*.31,z*.31)*(1-shelf)
		var fault=smoothstep(6000,11500,t)*(1-smoothstep(16000,21000,t))
		fault*=smoothstep(-1840,-1770,q+130*sin(t/610))*(1-smoothstep(-1600,-100,q))
		shape+=.17*fault
		var rise=lift*(scale*shape*(1-erosion-.58*basin)+local*(46+126*young))
		total+=rise
		if report!=null and rise>dominant:
			dominant=rise
			report.merge({"owner":a.key,"form":form,"lift":lift,"spine":spine,"spur":spur,"pass":saddle*spine,"erosion":erosion,"shelf":shelf,"giant":giant},true)
	var detail=sample(details,x,z)*(.22+.68*smoothstep(200,2500,total))
	var y=compress(base+total+detail)
	if report!=null:report.merge({"base":base,"uplift_m":total,"detail":detail,"height":y})
	return y

func compress(raw_height):
	return 15000*tanh(raw_height/15000.)
