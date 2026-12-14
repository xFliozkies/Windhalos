extends SceneTree
func _initialize():
	var base=preload("res://output.gd").path("emerald/AssetSheet.png").get_base_dir()+"/"
	var sheet=Image.create(1920,720,false,Image.FORMAT_RGB8)
	var i=0
	for id in ["Trees_14","Trees_15","Trees_16","Wildflowers_07","Wildflowers_08","Wildflowers_09"]:
		var image=Image.load_from_file(base+id+".png")
		image.convert(Image.FORMAT_RGB8)
		image.resize(640,360,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image,Rect2i(0,0,640,360),Vector2i(i%3*640,i/3*360))
		i+=1
	preload("res://output.gd").save(sheet, "emerald/AssetSheet.png")
	quit()
