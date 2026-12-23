extends SceneTree

func _init():
	var catalog=preload("catalog.gd").new()
	var file=FileAccess.open(preload("output.gd").path("catalog.csv"),FileAccess.WRITE)
	file.store_csv_line(["Category","Variant","Name","Detail","Triangles","Surface count","X m","Y m","Z m","Preview at LOD 0"])
	for group in catalog.groups:
		for id in catalog.groups[group].size():
			for level in (3 if group in ["Trees","Villages"] else 2):
				var m=catalog.mesh(group,id,level)
				var count=0
				for surface in m.get_surface_count():
					var a=m.surface_get_arrays(surface)
					count+=(a[0].size() if a[Mesh.ARRAY_INDEX]==null else a[Mesh.ARRAY_INDEX].size())/3
				var size=m.get_aabb().size
				file.store_csv_line([group,str(id),catalog.groups[group][id],str(level),str(count),str(m.get_surface_count()),"%.3f"%size.x,"%.3f"%size.y,"%.3f"%size.z,"library/%s_%02d.png"%[group,id]])
	file.close()
	print("CATALOG COMPLETE")
	quit()
