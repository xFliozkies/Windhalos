extends SceneTree
func _init():
	for code in 1500:
		var f=preload("atlas.gd").new(code)
		if f.height(45,-218)<76 or f.height(0,-128)<0 or f.height(60,-98)<1 or f.height(10,-95)<1:continue
		if f.height(-100,-100)>25:continue
		print(code," ",f.height(45,-218)," ",f.height(0,-128)," ",f.height(70,0)," ",f.height(85,80))
	quit()
