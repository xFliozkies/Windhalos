extends RefCounted
const Batch=preload("res://world/batch.gd")
const LEVELS=13
const STRIDE=81

# Integer offsets in 0.6 m units relative to the original 48 m cell.
# Adjacent centres differ by at most eight samples of the coarser grid.
static func centres(offset):
	var result=[]
	for level in LEVELS:
		var quantum=16<<level
		result.append(Vector2i((offset/(.6*quantum)).round())*quantum)
	return result

static func ring(f,cx,cz,level,hole=Vector2i.ZERO,previous=[],shift=Vector2i.ZERO,base_half=24.):
	var half=base_half*(1<<level)
	var data
	if previous.is_empty() or maxi(absi(shift.x),absi(shift.y))>=80:
		data=Batch.new(f,cx,cz).ground(half,80)
	else:
		data=scroll(f,cx,cz,half,previous,shift)
	var v=data[Mesh.ARRAY_VERTEX]
	var normals=data[Mesh.ARRAY_NORMAL]
	# Match every odd fine border vertex to the chord of the coarse edge.
	for j in range(1,80,2):
		for pair in [[j,1],[6480+j,1],[j*81,81],[j*81+80,81]]:
			var k=pair[0]
			var d=pair[1]
			v[k]=(v[k-d]+v[k+d])*.5
			normals[k]=(normals[k-d]+normals[k+d]).normalized()
	if level:
		var left=20+hole.x
		var top=20+hole.y
		assert(left>0 and left<40 and top>0 and top<40)
		for j in 41:
			for k in [top*81+left+j,(top+40)*81+left+j,(top+j)*81+left,(top+j)*81+left+40]:
				var x=cx-half+(k%81)*2.*half/80
				var z=cz-half+(k/81)*2.*half/80
				normals[k]=f.slope(x,z)
		var ids=PackedInt32Array()
		for j in 80:
			for i in 80:
				if i>=left and i<left+40 and j>=top and j<top+40:continue
				var k=j*81+i
				ids.append_array(PackedInt32Array([k,k+1,k+81,k+81,k+1,k+82]))
		data[Mesh.ARRAY_INDEX]=ids
	return data

# Reuse exact interior heights and colours. Outer vertices may have been
# snapped to the neighbouring LOD, so never copy them into a new interior.
static func scroll(f,cx,cz,half,old,shift):
	var data=old.duplicate()
	var v=old[Mesh.ARRAY_VERTEX].duplicate()
	var colors=old[Mesh.ARRAY_COLOR].duplicate()
	var norms=old[Mesh.ARRAY_NORMAL].duplicate()
	var old_v=old[Mesh.ARRAY_VERTEX]
	var old_c=old[Mesh.ARRAY_COLOR]
	var step=half/40.
	for j in STRIDE:
		var z=cz-half+j*step
		var row=j+shift.y
		for i in STRIDE:
			var k=j*STRIDE+i
			var col=i+shift.x
			var edge=i==0 or j==0 or i==80 or j==80
			var x=cx-half+i*step
			if row>0 and row<80 and col>0 and col<80:
				var src=row*STRIDE+col
				v[k].y=old_v[src].y
				colors[k]=old_c[src]
			else:
				v[k].y=f.height(x,z)
				colors[k]=Color(f.path(x,z),f.hue(x,z),f.emerald(x,z,v[k].y))
			if edge:norms[k]=f.slope(x,z)
	for j in range(1,80):
		for i in range(1,80):
			var k=j*STRIDE+i
			norms[k]=Vector3(v[k-1].y-v[k+1].y,2*step,v[k-81].y-v[k+81].y).normalized()
	data[Mesh.ARRAY_VERTEX]=v
	data[Mesh.ARRAY_NORMAL]=norms
	data[Mesh.ARRAY_COLOR]=colors
	return data
