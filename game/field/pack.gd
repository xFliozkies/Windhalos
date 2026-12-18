extends RefCounted
const recipes={
	"binding":[{"reeds":2},"Twist shoreline reeds into cord"],
	"axe":[{"branch":1,"flint":1,"binding":1},"Fell trees and split logs"],
	"shears":[{"flint":2,"branch":1,"binding":1},"Take a living cutting"],
	"hammer":[{"pebble":1,"branch":1,"binding":1},"Break freestanding boulders"],
	"timber":[{"log":1},"Select the axe to split a log into four"],
	"bucket":[{"timber":3,"binding":1},"Carry four measures of water"],
	"chest":[{"timber":6,"binding":2},"Store eighteen stacks"],
	"planter":[{"timber":2},"Display blooms or root a cutting"],
	"stone planter":[{"stone":4},"Grow a cutting in carved stone"],
	"violet dye":[{"lupine":2,"water":1},"Tint your mantle with lupines"],
	"coral dye":[{"poppy":2,"water":1},"Tint your mantle with poppies"],
	"sun dye":[{"daisy":2,"water":1},"Tint your mantle with daisies"]
}
const tools=["axe","hammer","shears","bucket"]
const blooms=["lupine","daisy","poppy","mistbell orchid","lunar lantern","silk plume","sun spear","coral agave"]
const vessels=["planter","stone planter"]
const sites=["chest","planter","stone planter","sapling","fig sapling","kapok sapling","laurel sapling"]
const dyes={"violet dye":"a278ff","coral dye":"f55547","sun dye":"ffbe38"}
var r
var bag
var chest=[]
var selected=-1
var split=false
var status=""
var focus=0
var filter=""
var recipe="binding"
var amount=1
static func slots(n):
	var a=[]
	for i in n:a.append({})
	return a
func _init(data,fresh=false):
	r=data
	r.merge({"bag":slots(36),"slot":0,"sites":{},"pin":"","serial":0,"tint":"09aaa1","track":"","damage":{}})
	bag=r.bag
	if fresh:
		add(stack("axe"))
		add(stack("hammer"))
func held():return bag[r.slot].get("id","")
# Keep existing IDs for recipes and older saves. Untagged wood defaults to Ember maple.
const rainforest=["fig sapling","kapok sapling","laurel sapling"]
static func sapling(tree):
	return rainforest[tree-14] if tree>=14 else "sapling"
static func species(a):
	var id=a.get("id",a.get("kind",""))
	if id in rainforest:return 14+rainforest.find(id)
	if id=="sapling" or id=="log" or id=="stump":return clampi(a.get("tree",0),0,16)
	return -1
static func label(a,catalog):
	var id=a.get("id","")
	var tree=species(a)
	if tree<0:return id.capitalize()
	return catalog.groups.Trees[tree]+(" Log" if id=="log" else " Sapling")
static func matches(a,b):
	return a.id==b.id and species(a)==species(b)
func stack(id,n=1,water=0,tree=-1):
	var item={"id":id,"n":n,"water":water}
	if tree>=0:item.tree=tree
	return item
func limit(id):return 1 if id in tools else 64
func count(id,inv=bag):
	var total=0
	for a in inv:
		if id=="water":total+=a.get("water",0)
		elif a.get("id")==id:total+=a.n
	return total
func room(id,tree=-1):
	var incoming=stack(id,1,0,tree)
	var space=0
	for item in bag:
		if not item or matches(item,incoming):space+=limit(id)-item.get("n",0)
	return space
func add(item,inv=bag):
	var left=item.n
	for empty in [false,true]:
		for i in inv.size():
			var a=inv[i]
			if a.is_empty()!=empty:continue
			if not empty and not matches(a,item):continue
			var n=mini(left,limit(item.id)-a.get("n",0))
			if empty:inv[i]=stack(item.id,n,item.water,species(item))
			else:a.n+=n
			left-=n
			if left==0:return 0
	return left
func take(id,n,inv):
	for i in inv.size():
		var a=inv[i]
		if a.is_empty():continue
		if id=="water":
			var q=mini(n,a.water)
			n-=q
			a.water-=q
		elif id==a.id:
			var q=mini(n,a.n)
			n-=q
			a.n-=q
			if not a.n:inv[i]={}
		if not n:break
func consume():
	bag[r.slot].n-=1
	if not bag[r.slot].n:bag[r.slot]={}
func possible(id):
	if id=="timber" and held()!="axe":return 0
	var n=999
	for k in recipes[id][0]:n=mini(n,count(k)/recipes[id][0][k])
	return n
func craft(id):
	if possible(id)<1:
		status="Select your axe first" if id=="timber" and held()!="axe" else "Gather the missing ingredients"
		return false
	var copy=bag.duplicate(true)
	for k in recipes[id][0]:take(k,recipes[id][0][k],copy)
	if add(stack(id,4 if id=="timber" else 1),copy):
		status="Make space in the pack"
		return false
	bag.assign(copy)
	status="Made "+id
	return true
func get_item(i):return bag[i] if i<36 else chest[i-36]
func put(i,a):
	if i<36:bag[i]=a
	else:chest[i-36]=a
func click(i,half=false,quick=false):
	var a=get_item(i)
	if selected<0:
		if a.is_empty():return
		if quick and chest.size():
			var other=chest if i<36 else bag
			var left=add(a,other)
			if left:status="No more room"
			if left==0:put(i,{})
			else:a.n=left
			return
		selected=i
		split=half
		return
	var j=selected
	selected=-1
	if i==j:return
	var b=get_item(j)
	if b.is_empty():return
	if b.id=="bucket" and a.get("id")=="bucket" and (split or half):
		var q=mini(b.water,4-a.water)
		if half:q=mini(q,1)
		a.water+=q
		b.water-=q
		status="Poured %d / 4"%q
	elif not a.is_empty() and (not matches(a,b) or a.n==limit(b.id)):
		if not split and not half:
			put(j,a)
			put(i,b)
	else:
		var q=mini(1 if half else (ceili(b.n*.5) if split else b.n),limit(b.id)-a.get("n",0))
		if a.is_empty():put(i,stack(b.id,q,b.water,species(b)))
		else:a.n+=q
		b.n-=q
		if b.n<=0:put(j,{})
