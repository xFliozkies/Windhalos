extends RefCounted

# Mesh indices are part of the saved resource key. IDs 8 and 9 are decorative.
const flower_items={
	0:"daisy",1:"poppy",2:"lupine",3:"fern",4:"mushroom",5:"myrtle",6:"reeds",7:"mistbell orchid",
	10:"lunar lantern",11:"silk plume",12:"sun spear",13:"coral agave"
}

var sources={}
var cache={}
var groups={
	"Stone":["Greycap","Split stone","Boulder field","Twin stone","Slate","Tumbled slate","Shelf","Lichen","Needles","Fells","Pinnacle","Escarpment"],
	"Meadow":["Soft bent","Wind wheat","Shade grass","Fell tuft","Golden oat"],
	"Trees":["Ember maple","Copper maple","Crimson maple","Honey maple","Jade maple","Chartreuse maple","Red pine","Wind pine","Frost fir","Silver birch","Twin birch","Lake willow","Cascading willow","Snag","Cathedral fig","Forked kapok","Rain laurel"],
	"Wildflowers":["Star daisies","Poppies","Lupines","Fern","Toadstools","Myrtle","Reeds","Mistbell Orchid","Bird’s nest","Fan palm","Lunar lantern","Silk plume","Sun spear","Coral agave"],
	"Forage":["Branch","Flint","Pebble"],
	"Relics":["Windhalo","Guide light","Broken pillar"]
}
func _init():
	for pair in [["Forage","world/forage"],["Stone","stone/quarry"],["Trees","canopy/trees"],["Wildflowers","flora/plants"],["Relics","shrines/halos"]]:
		var path="res://"+pair[1]+".gd"
		if ResourceLoader.exists(path): sources[pair[0]]=load(path).new()
	sources.Meadow=sources.Stone
func mesh(group:String,id:int,lod:int=0)->Mesh:
	var key=Vector3i(groups.keys().find(group),id,lod)
	if not cache.has(key):
		cache[key]=sources[group].make(id+(12 if group=="Meadow" else 0),lod)
	return cache[key]
