extends RefCounted
# Developer captures only. Player photographs use user://screenshots/ in the photo HUD.
static func path(relative: String) -> String:
	var base = OS.get_environment("WINDHALOS_OUTPUT")
	if base.is_empty():
		base = ProjectSettings.globalize_path("user://artifacts" if OS.has_feature("template") else "res://../artifacts")
	var dest = base.path_join(relative)
	if DirAccess.make_dir_recursive_absolute(dest.get_base_dir()) != OK:
		push_error("Cannot create output directory for " + dest)
	return dest

static func save(image: Image, relative: String):
	var dest = path(relative)
	if image.save_png(dest) != OK:
		push_error("Cannot write " + dest)
	else:
		print("CAPTURE ", relative)

static func png(viewport: Viewport, relative: String):
	save(viewport.get_texture().get_image(), relative)
