extends RefCounted
## Highland hamlet modular architecture kit.
## Coordinates in metres; +Z faces the street/plaza, Y = 0 is pad grade.
## Deep stone plinths extend below grade so gentle terrain blends stay grounded.

const STONE      = Color("8c877c")
const STONE_DARK = Color("5d5a57")
const SLATE      = Color("47515c")
const SLATE_HI   = Color("626e79")
const PLASTER    = Color("e6dac1")
const CREAM      = Color("f3ead5")
const TIMBER     = Color("5c3926")
const CEDAR      = Color("804e32")
const WOOD_LIGHT = Color("a67148")
const CLAY       = Color("a85337")
const CLAY_DARK  = Color("7f3b26")
const JADE       = Color("1c7470")
const BRONZE     = Color("8f542c")
const GOLD       = Color("e0a43b")
const GLOW       = Color("ffd47a")
const HEARTH     = Color("ff9e42")
const DARK       = Color("2d2930")
const SOIL       = Color("4c3728")
const LEAF       = Color("4b7338")
const CANVAS     = Color("d8c49a")

const U = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const ALLOY = preload("res://villages/village.gdshader")
const SILK  = preload("res://shrines/sail.gdshader")

var verts: PackedVector3Array
var norms: PackedVector3Array
var cols: PackedColorArray
var tex: PackedVector2Array
var indices: PackedInt32Array
var detail: int = 0
var trim: RefCounted

func _flush(model: ArrayMesh, shader: Shader) -> void:
	if indices.is_empty():
		return
	var a = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = tex
	a[Mesh.ARRAY_INDEX] = indices
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat = ShaderMaterial.new()
	mat.shader = shader
	if shader == ALLOY:
		mat.set_shader_parameter("gesso", preload("res://stone/gesso.png"))
	model.surface_set_material(model.get_surface_count() - 1, mat)
	verts.clear()
	norms.clear()
	cols.clear()
	tex.clear()
	indices.clear()

func _vertex(v: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	verts.append(v)
	norms.append(n)
	cols.append(c)
	tex.append(uv)

func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, look: Vector3, m := 0.0, g := 0.0) -> void:
	var n = (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var flip = n.dot(look) > 0.0
	if not flip:
		n = -n
	var i = verts.size()
	var dye = tint.srgb_to_linear()
	for v in [a, b, c]:
		_vertex(v, n, dye, Vector2(m, g))
	if flip:
		indices.append_array([i, i + 2, i + 1])
	else:
		indices.append_array([i, i + 1, i + 2])

func _poly(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, look: Vector3, m := 0.0, g := 0.0) -> void:
	var n = (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var flip = n.dot(look) > 0.0
	if not flip:
		n = -n
	var i = verts.size()
	var dye = tint.srgb_to_linear()
	for v in [a, b, c, d]:
		_vertex(v, n, dye, Vector2(m, g))
	if flip:
		indices.append_array([i, i + 2, i + 1, i + 2, i, i + 3])
	else:
		indices.append_array([i, i + 1, i + 2, i + 2, i + 3, i])

func _box(center: Vector3, size: Vector3, tint: Color, m := 0.0, g := 0.0, bottom := false) -> void:
	var hx = size.x * 0.5
	var hy = size.y * 0.5
	var hz = size.z * 0.5
	var x0 = center.x - hx
	var x1 = center.x + hx
	var y0 = center.y - hy
	var y1 = center.y + hy
	var z0 = center.z - hz
	var z1 = center.z + hz
	var p000 = Vector3(x0, y0, z0)
	var p100 = Vector3(x1, y0, z0)
	var p110 = Vector3(x1, y1, z0)
	var p010 = Vector3(x0, y1, z0)
	var p001 = Vector3(x0, y0, z1)
	var p101 = Vector3(x1, y0, z1)
	var p111 = Vector3(x1, y1, z1)
	var p011 = Vector3(x0, y1, z1)
	_poly(p001, p011, p111, p101, tint, Z, m, g)
	_poly(p100, p110, p010, p000, tint, -Z, m, g)
	_poly(p101, p111, p110, p100, tint, X, m, g)
	_poly(p000, p010, p011, p001, tint, -X, m, g)
	_poly(p011, p010, p110, p111, tint, U, m, g)
	if bottom:
		_poly(p000, p001, p101, p100, tint, -U, m, g)
	elif trim and y0 > 0.0:
		trim._poly(p000, p001, p101, p100, tint, -U, m, g)

func _taper_box(y0: float, y1: float, w0: float, d0: float, w1: float, d1: float, cx: float, cz: float, tint: Color, m := 0.0, g := 0.0, cap_top := true) -> void:
	var a0 = Vector3(cx - w0 * 0.5, y0, cz - d0 * 0.5)
	var b0 = Vector3(cx + w0 * 0.5, y0, cz - d0 * 0.5)
	var c0 = Vector3(cx + w0 * 0.5, y0, cz + d0 * 0.5)
	var d0v = Vector3(cx - w0 * 0.5, y0, cz + d0 * 0.5)
	var a1 = Vector3(cx - w1 * 0.5, y1, cz - d1 * 0.5)
	var b1 = Vector3(cx + w1 * 0.5, y1, cz - d1 * 0.5)
	var c1 = Vector3(cx + w1 * 0.5, y1, cz + d1 * 0.5)
	var d1v = Vector3(cx - w1 * 0.5, y1, cz + d1 * 0.5)
	_poly(d0v, d1v, c1, c0, tint, Z, m, g)
	_poly(b0, b1, a1, a0, tint, -Z, m, g)
	_poly(c0, c1, b1, b0, tint, X, m, g)
	_poly(a0, a1, d1v, d0v, tint, -X, m, g)
	if trim and y0 > 0.0:
		trim._poly(a0, b0, c0, d0v, tint, -U, m, g)
	if cap_top and w1 > 0.002 and d1 > 0.002:
		_poly(d1v, a1, b1, c1, tint, U, m, g)

func _beam(a: Vector3, b: Vector3, r: float, tint: Color, m := 0.0, g := 0.0) -> void:
	var d = b - a
	if d.length_squared() < 1e-8:
		return
	var dir = d.normalized()
	var ref = X if absf(dir.x) < 0.9 else Z
	var s = dir.cross(ref).normalized() * r
	var t = dir.cross(s).normalized() * r
	var ring = [s + t, -s + t, -s - t, s - t]
	for i in 4:
		var k = (i + 1) % 4
		var mid = (ring[i] + ring[k]) * 0.5
		_poly(a + ring[i], a + ring[k], b + ring[k], b + ring[i], tint, mid, m, g)
	_poly(b + ring[0], b + ring[1], b + ring[2], b + ring[3], tint, dir, m, g)
	_poly(a + ring[3], a + ring[2], a + ring[1], a + ring[0], tint, -dir, m, g)

func _prism(o: Vector3, profile: Array, tint: Color, sides := 8, m := 0.0, g := 0.0, cap_top := true) -> void:
	var dirs: Array[Vector3] = []
	for i in sides:
		var a = TAU * (i + 0.5) / sides
		dirs.append(Vector3(sin(a), 0.0, cos(a)))
	for j in range(0, profile.size() - 2, 2):
		var h0: float = profile[j]
		var r0: float = profile[j + 1]
		var h1: float = profile[j + 2]
		var r1: float = profile[j + 3]
		var dy = h1 - h0
		var dr = r1 - r0
		for i in sides:
			var v0 = dirs[i]
			var v1 = dirs[(i + 1) % sides]
			var look = (v0 + v1) * 0.5 * dy - U * dr
			if look.length_squared() < 1e-8:
				look = (v0 + v1) * 0.5
			var a = o + U * h0 + v0 * r0
			var b = o + U * h1 + v0 * r1
			var c = o + U * h1 + v1 * r1
			var d = o + U * h0 + v1 * r0
			if r1 <= 0.002:
				_tri(a, o + U * h1, d, tint, look, m, g)
			elif r0 <= 0.002:
				_tri(o + U * h0, b, c, tint, look, m, g)
			else:
				_poly(a, b, c, d, tint, look, m, g)
	if cap_top:
		var top_h: float = profile[-2]
		var top_r: float = profile[-1]
		if top_r > 0.01:
			var center = o + U * top_h
			for i in sides:
				_tri(center, center + dirs[i] * top_r, center + dirs[(i + 1) % sides] * top_r, tint, U, m, g)

## Sloped gable roof with ridge along X (default) or Z (ridge_z = true).
func _gable_roof(cx: float, cz: float, eave_y: float, span_x: float, span_z: float, rise: float, over: float, roof_col: Color, trim_col: Color, wall_col: Color, ridge_z := false) -> void:
	var thick = 0.24
	if not ridge_z:
		# Ridge runs along X; slopes shed toward +Z and -Z
		var x0 = cx - span_x * 0.5 - over
		var x1 = cx + span_x * 0.5 + over
		var z0 = cz - span_z * 0.5 - over
		var z1 = cz + span_z * 0.5 + over
		var wx0 = cx - span_x * 0.5
		var wx1 = cx + span_x * 0.5
		var wz0 = cz - span_z * 0.5
		var wz1 = cz + span_z * 0.5
		var drop = over * (rise / maxf(span_z * 0.5, 0.5))
		var ey = eave_y - drop
		var ry = eave_y + rise
		# Gable wall triangles
		_tri(Vector3(wx1, eave_y, wz0), Vector3(wx1, ry, cz), Vector3(wx1, eave_y, wz1), wall_col, X)
		_tri(Vector3(wx0, eave_y, wz1), Vector3(wx0, ry, cz), Vector3(wx0, eave_y, wz0), wall_col, -X)
		# Top roof planes
		var r0 = Vector3(x0, ry + thick, cz)
		var r1 = Vector3(x1, ry + thick, cz)
		var f0 = Vector3(x0, ey + thick, z1)
		var f1 = Vector3(x1, ey + thick, z1)
		var b0 = Vector3(x0, ey + thick, z0)
		var b1 = Vector3(x1, ey + thick, z0)
		_poly(f0, r0, r1, f1, roof_col, Vector3(0, span_z * 0.5, rise))
		_poly(b1, r1, r0, b0, roof_col, Vector3(0, span_z * 0.5, -rise))
		# Soffit underside + fascia edges
		var rf0 = Vector3(x0, ry, cz)
		var rf1 = Vector3(x1, ry, cz)
		var sf0 = Vector3(x0, ey, z1)
		var sf1 = Vector3(x1, ey, z1)
		var sb0 = Vector3(x0, ey, z0)
		var sb1 = Vector3(x1, ey, z0)
		_poly(sf1, rf1, rf0, sf0, trim_col, -U)
		_poly(sb0, rf0, rf1, sb1, trim_col, -U)
		_poly(sf0, f0, f1, sf1, trim_col, Z)
		_poly(sb1, b1, b0, sb0, trim_col, -Z)
		# Gable bargeboards
		_poly(sf0, f0, r0, rf0, trim_col, -X)
		_poly(sb0, rf0, r0, b0, trim_col, -X)
		_poly(sf1, rf1, r1, f1, trim_col, X)
		_poly(sb1, b1, r1, rf1, trim_col, X)
		# Ridge cap + finials
		_box(Vector3(cx, ry + thick + 0.06, cz), Vector3(x1 - x0 + 0.16, 0.16, 0.24), trim_col)
		if detail < 2:
			for sx in [x0 - 0.04, x1 + 0.04]:
				_prism(Vector3(sx, ry + thick + 0.12, cz), [0.0, 0.09, 0.26, 0.12, 0.52, 0.01], GOLD, 6, 0.55)
	else:
		# Ridge runs along Z; slopes shed toward +X and -X
		var x0 = cx - span_x * 0.5 - over
		var x1 = cx + span_x * 0.5 + over
		var z0 = cz - span_z * 0.5 - over
		var z1 = cz + span_z * 0.5 + over
		var wx0 = cx - span_x * 0.5
		var wx1 = cx + span_x * 0.5
		var wz0 = cz - span_z * 0.5
		var wz1 = cz + span_z * 0.5
		var drop = over * (rise / maxf(span_x * 0.5, 0.5))
		var ey = eave_y - drop
		var ry = eave_y + rise
		_tri(Vector3(wx0, eave_y, wz1), Vector3(cx, ry, wz1), Vector3(wx1, eave_y, wz1), wall_col, Z)
		_tri(Vector3(wx1, eave_y, wz0), Vector3(cx, ry, wz0), Vector3(wx0, eave_y, wz0), wall_col, -Z)
		var r0 = Vector3(cx, ry + thick, z0)
		var r1 = Vector3(cx, ry + thick, z1)
		var e0 = Vector3(x1, ey + thick, z0)
		var e1 = Vector3(x1, ey + thick, z1)
		var w0 = Vector3(x0, ey + thick, z0)
		var w1 = Vector3(x0, ey + thick, z1)
		_poly(e1, r1, r0, e0, roof_col, Vector3(rise, span_x * 0.5, 0))
		_poly(w0, r0, r1, w1, roof_col, Vector3(-rise, span_x * 0.5, 0))
		var rf0 = Vector3(cx, ry, z0)
		var rf1 = Vector3(cx, ry, z1)
		var se0 = Vector3(x1, ey, z0)
		var se1 = Vector3(x1, ey, z1)
		var sw0 = Vector3(x0, ey, z0)
		var sw1 = Vector3(x0, ey, z1)
		_poly(se0, rf0, rf1, se1, trim_col, -U)
		_poly(sw1, rf1, rf0, sw0, trim_col, -U)
		_poly(se1, e1, e0, se0, trim_col, X)
		_poly(sw0, w0, w1, sw1, trim_col, -X)
		_poly(se1, rf1, r1, e1, trim_col, Z)
		_poly(sw1, w1, r1, rf1, trim_col, Z)
		_poly(se0, e0, r0, rf0, trim_col, -Z)
		_poly(sw0, rf0, r0, w0, trim_col, -Z)
		_box(Vector3(cx, ry + thick + 0.06, cz), Vector3(0.24, 0.16, z1 - z0 + 0.16), trim_col)
		if detail < 2:
			for sz in [z0 - 0.04, z1 + 0.04]:
				_prism(Vector3(cx, ry + thick + 0.12, sz), [0.0, 0.09, 0.24, 0.11, 0.48, 0.01], GOLD, 6, 0.55)

func _lean_roof(cx: float, z_back: float, z_front: float, y_back: float, y_front: float, width: float, roof_col: Color, trim_col: Color) -> void:
	var thick = 0.18
	var x0 = cx - width * 0.5
	var x1 = cx + width * 0.5
	var b0 = Vector3(x0, y_back + thick, z_back)
	var b1 = Vector3(x1, y_back + thick, z_back)
	var f0 = Vector3(x0, y_front + thick, z_front)
	var f1 = Vector3(x1, y_front + thick, z_front)
	var sb0 = Vector3(x0, y_back, z_back)
	var sb1 = Vector3(x1, y_back, z_back)
	var sf0 = Vector3(x0, y_front, z_front)
	var sf1 = Vector3(x1, y_front, z_front)
	_poly(f0, b0, b1, f1, roof_col, Vector3(0, absf(z_front - z_back), y_back - y_front))
	_poly(sf1, sb1, sb0, sf0, trim_col, -U)
	_poly(sf0, f0, f1, sf1, trim_col, Z)
	_poly(sb0, b0, f0, sf0, trim_col, -X)
	_poly(sb1, sf1, f1, b1, trim_col, X)

func _window(pos: Vector3, normal: Vector3, w: float, h: float, warm := 0.76) -> void:
	var n = normal.normalized()
	var right = U.cross(n).normalized()
	var frame = 0.08
	# Frame backing
	var p = pos + n * 0.025
	var a = p - right * (w * 0.5 + frame) - U * (h * 0.5 + frame)
	var b = p - right * (w * 0.5 + frame) + U * (h * 0.5 + frame)
	var c = p + right * (w * 0.5 + frame) + U * (h * 0.5 + frame)
	var d = p + right * (w * 0.5 + frame) - U * (h * 0.5 + frame)
	_poly(a, b, c, d, TIMBER, n)
	# Glowing window glass
	var g = pos + n * 0.055
	var ga = g - right * (w * 0.5) - U * (h * 0.5)
	var gb = g - right * (w * 0.5) + U * (h * 0.5)
	var gc = g + right * (w * 0.5) + U * (h * 0.5)
	var gd = g + right * (w * 0.5) - U * (h * 0.5)
	_poly(ga, gb, gc, gd, GLOW, n, 0.05, warm)
	if detail < 2:
		var left = gb + n * 0.028
		var right_top = gc + n * 0.028
		var bevel = minf(w * 0.28, h * 0.26)
		trim._tri(left, left - U * bevel, left + right * bevel, TIMBER, n)
		trim._tri(right_top, right_top - right * bevel, right_top - U * bevel, TIMBER, n)
		trim._poly(left - right * 0.07, left - right * 0.07 + U * 0.12, right_top + right * 0.07 + U * 0.12, right_top + right * 0.07, STONE, n)
	if detail == 0:
		# Sill and cross mullions
		_box(pos + n * 0.07 - U * (h * 0.5 + 0.08), Vector3(w + 0.24 if absf(n.z) > 0.5 else 0.16, 0.1, 0.16 if absf(n.z) > 0.5 else w + 0.24), STONE)
		_beam(g - U * (h * 0.5) + n * 0.02, g + U * (h * 0.5) + n * 0.02, 0.028, TIMBER)
		_beam(g - right * (w * 0.5) + n * 0.02, g + right * (w * 0.5) + n * 0.02, 0.028, TIMBER)
		# Decorative timber shutters flanking window
		for s in [-1.0, 1.0]:
			var sc = pos + right * (s * (w * 0.5 + 0.22)) + n * 0.04
			_box(sc, Vector3(0.28 if absf(n.z) > 0.5 else 0.07, h + 0.08, 0.07 if absf(n.z) > 0.5 else 0.28), JADE if warm > 0.7 else CEDAR)

func _door(pos: Vector3, normal: Vector3, w := 1.12, h := 2.15) -> void:
	var n = normal.normalized()
	var right = U.cross(n).normalized()
	var p = pos + n * 0.03
	var a = p - right * (w * 0.5 + 0.12)
	var b = p - right * (w * 0.5 + 0.12) + U * (h + 0.14)
	var c = p + right * (w * 0.5 + 0.12) + U * (h + 0.14)
	var d = p + right * (w * 0.5 + 0.12)
	_poly(a, b, c, d, TIMBER, n)
	var dp = pos + n * 0.06
	var da = dp - right * (w * 0.5)
	var db = dp - right * (w * 0.5) + U * h
	var dc = dp + right * (w * 0.5) + U * h
	var dd = dp + right * (w * 0.5)
	_poly(da, db, dc, dd, CEDAR, n)
	if detail == 0:
		# Iron/bronze cross straps and warm transom light
		_box(dp + U * (h * 0.28) + n * 0.02, Vector3(w * 0.9 if absf(n.z) > 0.5 else 0.04, 0.09, 0.04 if absf(n.z) > 0.5 else w * 0.9), BRONZE, 0.45)
		_box(dp + U * (h * 0.72) + n * 0.02, Vector3(w * 0.9 if absf(n.z) > 0.5 else 0.04, 0.09, 0.04 if absf(n.z) > 0.5 else w * 0.9), BRONZE, 0.45)
		_box(dp + right * (w * 0.34) + U * (h * 0.48) + n * 0.04, Vector3(0.08, 0.12, 0.08), GOLD, 0.6)
		_window(pos + U * (h + 0.36), normal, w * 0.72, 0.34, 0.8)

func _lantern(o: Vector3, scale := 1.0) -> void:
	var s = scale
	_prism(o, [-0.14 * s, 0.03 * s, -0.09 * s, 0.14 * s, 0.12 * s, 0.15 * s, 0.18 * s, 0.08 * s], GLOW, 6, 0.06, 1.15)
	_prism(o, [0.14 * s, 0.22 * s, 0.24 * s, 0.12 * s, 0.34 * s, 0.02 * s], BRONZE, 6, 0.52)
	_prism(o, [-0.21 * s, 0.04 * s, -0.13 * s, 0.18 * s, -0.09 * s, 0.18 * s], BRONZE, 6, 0.52)

func _steps(cx: float, z_top: float, y_top: float, width: float, count: int, dir_z := 1.0) -> void:
	var tread = 0.34
	for i in count:
		var top_y = y_top * float(count - i) / float(count + 1)
		var step_z = z_top + dir_z * (tread * (i + 0.5))
		var h = top_y + 1.1
		_box(Vector3(cx, top_y - h * 0.5, step_z), Vector3(width, h, tread + 0.04), STONE_DARK if i % 2 else STONE)

func _timber_frame_wall(cx: float, cz: float, y0: float, y1: float, w: float, d: float) -> void:
	var h = y1 - y0
	var yc = (y0 + y1) * 0.5
	var p = 0.16
	# Corner posts
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(cx + sx * (w * 0.5 + 0.02), yc, cz + sz * (d * 0.5 + 0.02)), Vector3(p, h + 0.06, p), TIMBER)
	# Sill and top wall plates
	_box(Vector3(cx, y0 + 0.08, cz), Vector3(w + 0.12, 0.16, d + 0.12), TIMBER)
	_box(Vector3(cx, y1 - 0.08, cz), Vector3(w + 0.14, 0.18, d + 0.14), TIMBER)
	if detail == 0:
		# Mid rail and subtle knee braces
		_box(Vector3(cx, y0 + h * 0.52, cz), Vector3(w + 0.08, 0.11, d + 0.08), CEDAR)

func _ribbon(o: Vector3, h: float, w: float, phase: float, weight: float) -> void:
	var nx = 6 if detail == 0 else 3
	var ny = 18 if detail == 0 else 8
	var idx = verts.size()
	for j in ny + 1:
		var y = float(j) / ny
		for i in nx + 1:
			var x = float(i) / nx
			var sag = h * y - 0.10 * h * pow(y, 5.0) * (1.0 - absf(x - 0.5) * 2.0)
			_vertex(o + X * w * (x - 0.5) - U * sag + Z * 0.04 * sin(x * 10.0) * smoothstep(0.0, 0.15, y), Z, Color(phase, weight, 0.0), Vector2(x, y))
			if i * j:
				var k = idx + j * (nx + 1) + i
				var t = k - nx - 1
				indices.append_array([k, t - 1, t, k, k - 1, t - 1])

# --- 0: Bell Pavilion (Town Center centerpiece + awakenable bell) ---
func _bell_pavilion() -> void:
	var sides = 8
	# Deep octagonal stone plinth + stepped dais (walkable!)
	_prism(Vector3.ZERO, [-2.4, 4.15, 0.14, 4.15, 0.16, 3.82, 0.32, 3.82, 0.34, 3.45, 0.46, 3.45], STONE, sides)
	# 4 cardinal entry steps
	if detail < 2:
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir = Vector3(sin(a), 0.0, cos(a))
			var right = Vector3(cos(a), 0.0, -sin(a))
			for step in 3:
				var r = 3.55 + step * 0.36
				var top = 0.36 - step * 0.11
				var c = dir * r
				var sx = 1.65 if absf(dir.z) > 0.5 else 0.42
				var sz = 0.42 if absf(dir.z) > 0.5 else 1.65
				_box(Vector3(c.x, top * 0.5 - 0.45, c.z), Vector3(sx, top + 0.9, sz), STONE_DARK if step == 1 else STONE)
				if step == 0 and detail == 0:
					for sgn in [-1.0, 1.0]:
						var bollard = dir * 4.2 + right * sgn * 0.92
						_box(Vector3(bollard.x, 0.36, bollard.z), Vector3(0.28, 0.85, 0.28), STONE)
	# 8 perimeter columns around open sanctuary floor (plenty of walk clearance)
	for i in 8:
		var a = TAU * (i + 0.5) / 8.0
		var pos = Vector3(sin(a), 0.0, cos(a)) * 2.95
		_prism(pos, [0.42, 0.26, 0.95, 0.22, 4.45, 0.17], TIMBER, 6)
		_prism(pos, [0.42, 0.32, 0.84, 0.28], STONE_DARK, 6)
		if detail == 0:
			_prism(pos, [4.25, 0.24, 4.48, 0.28], BRONZE, 6, 0.48)
			# Hanging corner eave lanterns on alternating columns
			if i % 2 == 0:
				var out = Vector3(sin(a), 0.0, cos(a))
				_beam(pos + U * 4.25, pos + out * 0.85 + U * 4.25, 0.055, BRONZE, 0.46)
				_lantern(pos + out * 0.78 + U * 3.88, 0.95)
	# Ring beam + decorative frieze
	_prism(Vector3.ZERO, [4.28, 3.22, 4.66, 3.32], TIMBER, sides)
	_prism(Vector3.ZERO, [4.54, 3.38, 4.72, 3.44], JADE, sides, 0.15)
	# Lower sweeping octagonal roof
	_prism(Vector3.ZERO, [4.46, 4.48, 4.72, 4.44, 6.45, 2.38, 6.62, 2.28], SLATE, sides)
	# Leave the bell well open. The eaves and rafters are visual only.
	for i in sides:
		var a = Z.rotated(U, TAU * (i + 0.5) / sides)
		var b = Z.rotated(U, TAU * (i + 1.5) / sides)
		trim._poly(a * 4.48 + U * 4.46, b * 4.48 + U * 4.46, b * 1.15 + U * 6.38, a * 1.15 + U * 6.38, CEDAR, -U)
		trim._tri(U * 6.38, a * 1.15 + U * 6.38, b * 1.15 + U * 6.38, TIMBER, -U)
		if detail < 2:
			trim._beam(a * 4.4 + U * 4.43, a * 1.1 + U * 6.32, 0.08, TIMBER)
	# Upper lantern drum + glowing clerestory windows (around y = 6.9 m!)
	_prism(Vector3.ZERO, [6.4, 2.15, 7.45, 2.05], PLASTER, sides)
	_prism(Vector3.ZERO, [6.62, 2.19, 7.22, 2.14], GLOW, sides, 0.08, 0.85)
	_prism(Vector3.ZERO, [7.24, 2.28, 7.52, 2.34], BRONZE, sides, 0.48)
	# Upper pavilion roof + Windhalos spire finial
	_prism(Vector3.ZERO, [7.38, 2.95, 7.56, 2.9, 9.15, 0.58, 9.45, 0.22], CLAY, sides)
	_prism(Vector3.ZERO, [9.25, 0.26, 9.55, 0.34, 10.65, 0.02], GOLD, 6, 0.62)
	# Suspended central bronze bell inside open dome (y ≈ 5.1 .. 6.2 m)
	if detail < 2:
		_prism(Vector3.ZERO, [4.95, 0.78, 5.12, 0.74, 5.55, 0.52, 6.08, 0.42, 6.32, 0.18], BRONZE, 12 if detail == 0 else 8, 0.58)
		_prism(Vector3.ZERO, [4.90, 0.83, 5.04, 0.86, 5.12, 0.78], GOLD, 12 if detail == 0 else 8, 0.64)
		_prism(Vector3.ZERO, [4.62, 0.06, 4.82, 0.16, 4.98, 0.06], GLOW, 6, 0.25, 1.4)
		_beam(Vector3(0, 6.25, 0), Vector3(0, 7.4, 0), 0.07, BRONZE, 0.55)

func _bell_pavilion_silk() -> void:
	if detail > 1:
		return
	for i in 4:
		var a = TAU * (i + 0.5) / 4.0
		var pos = Vector3(sin(a), 0.0, cos(a)) * 3.65 + U * 4.42
		_ribbon(pos, 2.15, 0.46, 0.25 * i, 0.42)

# --- 1: Stone Well & Pergola ---
func _stone_well() -> void:
	# Circular flagstone terrace + plinth
	_prism(Vector3.ZERO, [-2.2, 2.35, 0.18, 2.35, 0.22, 2.15], STONE, 10)
	# Well masonry wall
	_prism(Vector3.ZERO, [0.16, 1.18, 1.02, 1.14, 1.10, 1.24, 1.18, 1.22], STONE_DARK, 10)
	# Calm teal water surface inside
	_prism(Vector3.ZERO, [0.76, 0.96, 0.82, 0.96], JADE, 10, 0.12, 0.12)
	# Twin timber roof posts + knee braces
	for s in [-1.0, 1.0]:
		_box(Vector3(s * 1.12, 1.65, 0.0), Vector3(0.22, 2.85, 0.22), TIMBER)
		if detail < 2:
			_beam(Vector3(s * 1.12, 2.35, 0.0), Vector3(s * 0.55, 2.95, 0.0), 0.07, CEDAR)
	# Windlass beam + hanging bucket
	if detail < 2:
		_beam(Vector3(-1.12, 2.05, 0.0), Vector3(1.12, 2.05, 0.0), 0.08, WOOD_LIGHT)
		_beam(Vector3(0.0, 2.05, 0.0), Vector3(0.0, 1.38, 0.0), 0.025, CANVAS)
		_prism(Vector3(0.0, 1.05, 0.0), [0.0, 0.18, 0.34, 0.24], CEDAR, 8)
		_lantern(Vector3(1.42, 2.52, 0.0), 0.78)
		_beam(Vector3(1.12, 2.75, 0.0), Vector3(1.48, 2.75, 0.0), 0.04, BRONZE, 0.5)
	# Pitched shingled roof
	_gable_roof(0.0, 0.0, 2.98, 2.55, 2.15, 1.18, 0.38, SLATE, TIMBER, PLASTER, false)

# --- 2: Highland Cottage (Signature hamlet home with walkable front porch) ---
func _cottage() -> void:
	var w = 5.8
	var d = 4.6
	var body_z = -0.65
	var plinth_h = 0.54
	var wall_h = 2.85
	var eave_y = plinth_h + wall_h
	# Deep stone plinth under house + walkable front porch deck (+Z)
	_box(Vector3(0.0, (plinth_h - 2.4) * 0.5, -0.05), Vector3(w + 0.32, plinth_h + 2.4, d + 1.56), STONE_DARK)
	_box(Vector3(0.0, plinth_h - 0.1, -0.05), Vector3(w + 0.42, 0.2, d + 1.66), STONE)
	# Main plastered house volume
	_box(Vector3(0.0, plinth_h + wall_h * 0.5, body_z), Vector3(w, wall_h, d), PLASTER)
	if detail < 2:
		_timber_frame_wall(0.0, body_z, plinth_h, eave_y, w, d)
	# Walkable front porch (+Z) with steps, posts, railings, and sloping awning roof
	var porch_front_z = body_z + d * 0.5 + 1.48
	_box(Vector3(0.0, plinth_h + 0.04, body_z + d * 0.5 + 0.72), Vector3(w - 0.1, 0.08, 1.44), WOOD_LIGHT)
	_steps(0.0, porch_front_z + 0.04, plinth_h + 0.08, 1.95, 3, 1.0)
	for px in [-w * 0.45, -1.15, 1.15, w * 0.45]:
		_box(Vector3(px, plinth_h + 1.25, porch_front_z - 0.14), Vector3(0.18, 2.45, 0.18), TIMBER)
	if detail < 2:
		# Porch railings flanking the central stairs
		for side in [-1.0, 1.0]:
			var rx0 = side * 1.15
			var rx1 = side * w * 0.45
			_box(Vector3((rx0 + rx1) * 0.5, plinth_h + 0.86, porch_front_z - 0.14), Vector3(absf(rx1 - rx0), 0.1, 0.12), CEDAR)
			_box(Vector3((rx0 + rx1) * 0.5, plinth_h + 0.44, porch_front_z - 0.14), Vector3(absf(rx1 - rx0), 0.08, 0.08), CEDAR)
		# Porch lantern beside door
		_lantern(Vector3(0.95, plinth_h + 2.08, body_z + d * 0.5 + 0.34), 0.72)
	_lean_roof(0.0, body_z + d * 0.5 - 0.1, porch_front_z + 0.25, eave_y - 0.18, plinth_h + 2.38, w + 0.62, CLAY_DARK, TIMBER)
	# Main steep highland pitched gable roof
	_gable_roof(0.0, body_z, eave_y, w, d, 2.35, 0.52, CLAY, TIMBER, CREAM, false)
	# Stone side chimney
	_box(Vector3(w * 0.5 + 0.18, 2.0, body_z - 0.45), Vector3(0.92, 6.2, 1.05), STONE)
	_box(Vector3(w * 0.5 + 0.18, 5.25, body_z - 0.45), Vector3(1.12, 0.24, 1.24), STONE_DARK)
	if detail == 0:
		_box(Vector3(w * 0.5 + 0.18, 5.52, body_z - 0.45), Vector3(0.46, 0.36, 0.52), CLAY_DARK)
	# Door & warm glowing windows
	_door(Vector3(0.0, plinth_h + 0.08, body_z + d * 0.5), Z, 1.12, 2.12)
	_window(Vector3(-1.85, plinth_h + 1.55, body_z + d * 0.5), Z, 0.92, 0.96, 0.78)
	_window(Vector3(1.85, plinth_h + 1.55, body_z + d * 0.5), Z, 0.92, 0.96, 0.78)
	if detail < 2:
		_window(Vector3(-w * 0.5, plinth_h + 1.55, body_z), -X, 0.96, 0.96, 0.72)
		_window(Vector3(0.0, plinth_h + 1.55, body_z - d * 0.5), -Z, 1.05, 0.92, 0.68)

# --- 3: Gabled Longhouse (Town hall / extended highland hall with dormer & veranda) ---
func _longhouse() -> void:
	var w = 8.6
	var d = 5.0
	var body_z = -0.68
	var plinth_h = 0.62
	var wall_h = 3.15
	var eave_y = plinth_h + wall_h
	# Deep stone plinth + broad front veranda
	_box(Vector3(0.0, (plinth_h - 2.4) * 0.5, -0.02), Vector3(w + 0.38, plinth_h + 2.4, d + 1.64), STONE_DARK)
	_box(Vector3(0.0, plinth_h - 0.1, -0.02), Vector3(w + 0.5, 0.22, d + 1.76), STONE)
	# Main hall walls
	_box(Vector3(0.0, plinth_h + wall_h * 0.5, body_z), Vector3(w, wall_h, d), CREAM)
	if detail < 2:
		_timber_frame_wall(0.0, body_z, plinth_h, eave_y, w, d)
		for bx in [-2.1, 2.1]:
			_box(Vector3(bx, plinth_h + wall_h * 0.5, body_z + d * 0.5 + 0.03), Vector3(0.15, wall_h, 0.12), TIMBER)
			_box(Vector3(bx, plinth_h + wall_h * 0.5, body_z - d * 0.5 - 0.03), Vector3(0.15, wall_h, 0.12), TIMBER)
	# Front covered veranda (+Z)
	var porch_z = body_z + d * 0.5 + 1.55
	_box(Vector3(0.0, plinth_h + 0.05, body_z + d * 0.5 + 0.76), Vector3(w - 0.12, 0.1, 1.52), WOOD_LIGHT)
	_steps(0.0, porch_z + 0.06, plinth_h + 0.1, 2.4, 4, 1.0)
	for px in [-w * 0.46, -1.5, 1.5, w * 0.46]:
		_box(Vector3(px, plinth_h + 1.38, porch_z - 0.15), Vector3(0.2, 2.7, 0.2), TIMBER)
	if detail < 2:
		for side in [-1.0, 1.0]:
			var rx0 = side * 1.5
			var rx1 = side * w * 0.46
			_box(Vector3((rx0 + rx1) * 0.5, plinth_h + 0.92, porch_z - 0.15), Vector3(absf(rx1 - rx0), 0.11, 0.12), CEDAR)
			_box(Vector3((rx0 + rx1) * 0.5, plinth_h + 0.46, porch_z - 0.15), Vector3(absf(rx1 - rx0), 0.08, 0.08), CEDAR)
			_lantern(Vector3(side * 1.5, plinth_h + 2.28, porch_z + 0.12), 0.8)
	_lean_roof(0.0, body_z + d * 0.5 - 0.08, porch_z + 0.3, eave_y - 0.22, plinth_h + 2.6, w + 0.72, SLATE, TIMBER)
	# Main roof + central cross-gable dormer
	_gable_roof(0.0, body_z, eave_y, w, d, 2.75, 0.56, SLATE_HI, TIMBER, PLASTER, false)
	if detail < 2:
		_box(Vector3(0.0, eave_y + 0.55, body_z + 1.25), Vector3(2.8, 1.35, 2.35), CREAM)
		_gable_roof(0.0, body_z + 1.35, eave_y + 1.12, 2.8, 2.45, 1.24, 0.34, CLAY, TIMBER, CREAM, true)
		_window(Vector3(0.0, eave_y + 1.15, body_z + 2.44), Z, 0.92, 0.78, 0.86)
	# Twin hearth chimney rising cleanly above the roof ridge
	_box(Vector3(-w * 0.5 - 0.2, 2.95, body_z), Vector3(1.05, 7.9, 1.3), STONE)
	_box(Vector3(-w * 0.5 - 0.2, 7.02, body_z), Vector3(1.28, 0.28, 1.5), STONE_DARK)
	# Double door + wide mullion windows
	_door(Vector3(0.0, plinth_h + 0.1, body_z + d * 0.5), Z, 1.48, 2.28)
	for sx in [-2.85, 2.85]:
		_window(Vector3(sx, plinth_h + 1.68, body_z + d * 0.5), Z, 1.15, 1.05, 0.82)
	if detail < 2:
		_window(Vector3(w * 0.5, plinth_h + 1.68, body_z), X, 1.1, 1.0, 0.75)
		for sx in [-2.3, 2.3]:
			_window(Vector3(sx, plinth_h + 1.68, body_z - d * 0.5), -Z, 1.05, 0.95, 0.7)

# --- 4: Artisan Workshop (Stone craft hall + open covered work deck & hearth) ---
func _workshop() -> void:
	var plinth_h = 0.46
	var body_x = -1.1
	var body_z = -0.35
	var bw = 4.9
	var bd = 5.1
	var wall_h = 3.1
	# Ground plinth spanning workshop + right-side covered craft deck
	_box(Vector3(0.0, (plinth_h - 2.4) * 0.5, 0.0), Vector3(7.6, plinth_h + 2.4, 6.0), STONE_DARK)
	_box(Vector3(0.0, plinth_h - 0.09, 0.0), Vector3(7.76, 0.18, 6.14), STONE)
	# Lower stone masonry + upper plaster craft house
	_box(Vector3(body_x, plinth_h + 0.85, body_z), Vector3(bw + 0.12, 1.7, bd + 0.12), STONE)
	_box(Vector3(body_x, plinth_h + 2.38, body_z), Vector3(bw, 1.44, bd), PLASTER)
	if detail < 2:
		_timber_frame_wall(body_x, body_z, plinth_h + 1.6, plinth_h + wall_h, bw, bd)
	_gable_roof(body_x, body_z, plinth_h + wall_h, bw, bd, 2.25, 0.46, CLAY, TIMBER, CREAM, true)
	# Open covered timber awning on right (+X) side — walkable craft bay!
	var deck_x = 2.48
	_box(Vector3(deck_x, plinth_h + 0.04, 0.05), Vector3(2.45, 0.08, 5.2), WOOD_LIGHT)
	_steps(deck_x, 3.04, plinth_h + 0.08, 2.1, 3, 1.0)
	for pz in [-2.25, 0.1, 2.42]:
		_box(Vector3(3.55, plinth_h + 1.3, pz), Vector3(0.22, 2.55, 0.22), TIMBER)
	# Sloped workshop shed roof shedding right (+X)
	var sh_y0 = plinth_h + 3.05
	var sh_y1 = plinth_h + 2.48
	var sh_x0 = body_x + bw * 0.5 - 0.1
	var sh_x1 = 3.92
	var sh_z0 = -2.85
	var sh_z1 = 2.95
	var t = 0.18
	_poly(Vector3(sh_x1, sh_y1 + t, sh_z1), Vector3(sh_x0, sh_y0 + t, sh_z1), Vector3(sh_x0, sh_y0 + t, sh_z0), Vector3(sh_x1, sh_y1 + t, sh_z0), SLATE, Vector3(sh_y0 - sh_y1, sh_x1 - sh_x0, 0))
	_poly(Vector3(sh_x1, sh_y1, sh_z0), Vector3(sh_x0, sh_y0, sh_z0), Vector3(sh_x0, sh_y0, sh_z1), Vector3(sh_x1, sh_y1, sh_z1), TIMBER, -U)
	_poly(Vector3(sh_x1, sh_y1, sh_z1), Vector3(sh_x1, sh_y1 + t, sh_z1), Vector3(sh_x1, sh_y1 + t, sh_z0), Vector3(sh_x1, sh_y1, sh_z0), TIMBER, X)
	_poly(Vector3(sh_x0, sh_y0, sh_z1), Vector3(sh_x0, sh_y0 + t, sh_z1), Vector3(sh_x1, sh_y1 + t, sh_z1), Vector3(sh_x1, sh_y1, sh_z1), TIMBER, Z)
	_poly(Vector3(sh_x1, sh_y1, sh_z0), Vector3(sh_x1, sh_y1 + t, sh_z0), Vector3(sh_x0, sh_y0 + t, sh_z0), Vector3(sh_x0, sh_y0, sh_z0), TIMBER, -Z)
	# Forge hearth & tall stone chimney
	_box(Vector3(body_x - bw * 0.5 - 0.25, 2.25, body_z - 0.4), Vector3(1.1, 6.5, 1.35), STONE_DARK)
	_box(Vector3(body_x - bw * 0.5 - 0.25, 5.65, body_z - 0.4), Vector3(1.3, 0.26, 1.52), STONE)
	if detail < 2:
		# Glowing craft forge hearth + timber workbench + crates under awning
		_box(Vector3(2.25, plinth_h + 0.56, -1.45), Vector3(1.45, 0.96, 1.15), STONE)
		_box(Vector3(2.25, plinth_h + 0.88, -0.88), Vector3(0.68, 0.42, 0.14), HEARTH, 0.05, 1.35)
		_box(Vector3(2.65, plinth_h + 0.44, 0.65), Vector3(1.1, 0.78, 0.62), CEDAR)
		_box(Vector3(2.65, plinth_h + 0.86, 0.65), Vector3(1.22, 0.1, 0.74), WOOD_LIGHT)
		_box(Vector3(1.95, plinth_h + 0.34, 1.85), Vector3(0.62, 0.58, 0.62), CEDAR)
		_lantern(Vector3(3.55, plinth_h + 2.2, 2.75), 0.78)
	_door(Vector3(body_x + 0.35, plinth_h + 0.04, body_z + bd * 0.5 + 0.065), Z, 1.24, 2.2)
	_steps(body_x + 0.35, body_z + bd * 0.5 + 0.86, plinth_h + 0.06, 1.7, 3, 1.0)
	_window(Vector3(body_x - 1.35, plinth_h + 1.95, body_z + bd * 0.5 + 0.065), Z, 0.96, 0.88, 0.86)
	if detail < 2:
		_window(Vector3(body_x + bw * 0.5, plinth_h + 2.15, body_z + 0.2), X, 1.05, 0.85, 0.8)

# --- 5: Bell Watchtower / Belfry (Highland landmark visible from flight) ---
func _watchtower() -> void:
	# Deep battered stone tower shaft
	_taper_box(-2.4, 0.55, 4.9, 4.9, 4.55, 4.55, 0.0, 0.0, STONE_DARK)
	_taper_box(0.55, 5.95, 4.42, 4.42, 3.65, 3.65, 0.0, 0.0, STONE)
	# Entry porch & steps on +Z
	_box(Vector3(0.0, -0.75, 2.48), Vector3(2.4, 2.55, 1.1), STONE_DARK)
	_steps(0.0, 3.05, 0.52, 1.9, 3, 1.0)
	_door(Vector3(0.0, 0.52, 2.12), Z, 1.1, 2.15)
	# Corbelled stone collar + cantilevered timber belfry chamber
	_taper_box(5.85, 6.45, 3.68, 3.68, 4.45, 4.45, 0.0, 0.0, STONE_DARK)
	_box(Vector3(0.0, 6.58, 0.0), Vector3(4.62, 0.28, 4.62), TIMBER)
	# Belfry corner posts + open glowing lantern core
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * 1.92, 8.15, sz * 1.92), Vector3(0.32, 3.1, 0.32), TIMBER)
	_box(Vector3(0.0, 7.18, 0.0), Vector3(4.15, 1.05, 4.15), PLASTER)
	_box(Vector3(0.0, 8.38, 0.0), Vector3(3.15, 1.45, 3.15), GLOW, 0.05, 0.92)
	if detail < 2:
		# Timber belfry lattice mullions framing the glowing beacon windows
		for m_off in [-0.68, 0.0, 0.68]:
			_box(Vector3(m_off, 8.42, 1.62), Vector3(0.11, 1.65, 0.12), TIMBER)
			_box(Vector3(m_off, 8.42, -1.62), Vector3(0.11, 1.65, 0.12), TIMBER)
			_box(Vector3(1.62, 8.42, m_off), Vector3(0.12, 1.65, 0.11), TIMBER)
			_box(Vector3(-1.62, 8.42, m_off), Vector3(0.12, 1.65, 0.11), TIMBER)
		_box(Vector3(0.0, 8.42, 0.0), Vector3(3.38, 0.12, 3.38), TIMBER)
	_box(Vector3(0.0, 9.52, 0.0), Vector3(4.56, 0.32, 4.56), TIMBER)
	# Tall four-sided highland spire roof + bronze halo finial
	_taper_box(9.42, 9.68, 5.25, 5.25, 5.15, 5.15, 0.0, 0.0, SLATE)
	_taper_box(9.68, 13.15, 5.05, 5.05, 0.32, 0.32, 0.0, 0.0, SLATE_HI)
	_prism(Vector3(0.0, 13.05, 0.0), [0.0, 0.24, 0.32, 0.32, 1.35, 0.02], GOLD, 6, 0.62)
	if detail < 2:
		# Narrow stone arrow-slit windows & bronze band
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var n = Vector3(sin(a), 0.0, cos(a))
			_window(n * 2.02 + U * 4.15, n, 0.42, 0.92, 0.72)
		_box(Vector3(0.0, 9.68, 0.0), Vector3(4.78, 0.16, 4.78), JADE, 0.18)
	_windmill_sails()

func _windmill_sails() -> void:
	var hub = Vector3(0.0, 9.72, 2.77)
	trim._beam(Vector3(0.0, 9.50, 2.18), hub, 0.18, TIMBER)
	trim._beam(hub - Z * 0.13, hub + Z * 0.12, 0.15, BRONZE, 0.48)
	for i in 4:
		var angle = PI * 0.18 + i * PI * 0.5
		var out = Vector3(cos(angle), sin(angle), 0.0)
		var cross = Z.cross(out)
		var root = hub + out * 0.69
		var tip = hub + out * 2.92
		var hem = tip - out * 0.10 + cross * 0.56
		var foot = root + out * 0.15 + cross * 0.43
		if detail < 2:
			trim._beam(hub, tip, 0.052, CEDAR)
		else:
			var edge = cross * 0.052
			trim._poly(hub - edge, tip - edge, tip + edge, hub + edge, CEDAR, Z)
			trim._poly(hub - edge, tip - edge, tip + edge, hub + edge, CEDAR, -Z)
		trim._poly(root, tip, hem, foot, CANVAS, Z)
		trim._poly(root, tip, hem, foot, CANVAS, -Z)
		if detail == 0:
			trim._beam(foot, hem, 0.027, TIMBER)
			for t in [0.0, 0.56]:
				trim._beam(root.lerp(tip, t), foot.lerp(hem, t), 0.027, WOOD_LIGHT)

func _watchtower_silk() -> void:
	if detail > 1:
		return
	for s in [-1.0, 1.0]:
		_ribbon(Vector3(s * 2.38, 9.35, 0.0), 2.85, 0.52, 0.35 + s * 0.2, 0.48)

# --- 6: Market Canopy / Stall ---
func _market_stall() -> void:
	var w = 4.2
	var d = 2.8
	# Low flagstone plinth
	_box(Vector3(0.0, -0.95, 0.0), Vector3(w + 0.45, 2.2, d + 0.45), STONE)
	# 4 timber posts (taller at back so awning slopes forward toward buyers)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var ph = 2.28 if sz > 0 else 2.74
			_box(Vector3(sx * (w * 0.46), 0.15 + ph * 0.5, sz * (d * 0.42)), Vector3(0.18, ph, 0.18), TIMBER)
	# Wooden counter + goods
	_box(Vector3(0.0, 0.58, 0.58), Vector3(w - 0.36, 0.86, 0.78), CEDAR)
	_box(Vector3(0.0, 1.04, 0.58), Vector3(w - 0.16, 0.1, 0.94), WOOD_LIGHT)
	if detail < 2:
		# Back storage shelf, clay jars, woven baskets & lantern
		_box(Vector3(0.0, 0.62, -0.78), Vector3(w - 0.55, 0.92, 0.65), TIMBER)
		for bx in [-1.25, -0.45, 0.55, 1.32]:
			_prism(Vector3(bx, 1.08, 0.55), [0.0, 0.18, 0.24, 0.24, 0.36, 0.16], CLAY if bx < 0 else CANVAS, 8)
		_lantern(Vector3(w * 0.46, 2.08, d * 0.42 + 0.22), 0.72)
	# Sloped woven awning roof shedding forward (striped warm terracotta + cream/jade panels)
	_lean_roof(0.0, -d * 0.5 - 0.35, d * 0.5 + 0.48, 2.86, 2.34, w + 0.76, CLAY, TIMBER)
	if detail == 0:
		for sx in [-1.35, 0.0, 1.35]:
			_lean_roof(sx, -d * 0.5 - 0.34, d * 0.5 + 0.47, 2.90, 2.38, 0.62, CANVAS if sx == 0.0 else JADE, TIMBER)

# --- 7: Terraced Garden Bed (Windhalos gardening motif) ---
func _garden_bed() -> void:
	var w = 4.8
	var d = 3.6
	# Mortared stone retaining terrace + deep base
	_box(Vector3(0.0, -0.95, 0.0), Vector3(w, 2.76, d), STONE)
	_box(Vector3(0.0, 0.46, 0.0), Vector3(w + 0.16, 0.12, d + 0.16), STONE_DARK)
	# Tilled soil beds flanking central stone path
	for sx in [-1.22, 1.22]:
		_box(Vector3(sx, 0.46, 0.0), Vector3(1.88, 0.16, d - 0.56), SOIL)
		if detail < 2:
			for rz in [-0.95, 0.0, 0.95]:
				_prism(Vector3(sx, 0.52, rz), [0.0, 0.42, 0.28, 0.36, 0.48, 0.12], LEAF, 6)
				if detail == 0:
					_prism(Vector3(sx + 0.18, 0.84, rz), [0.0, 0.08, 0.14, 0.12, 0.22, 0.02], GOLD if rz == 0.0 else CREAM, 5, 0.05, 0.22)
	# Timber garden trellis arbor across the back
	for sx in [-1.9, 1.9]:
		_box(Vector3(sx, 1.38, -d * 0.38), Vector3(0.16, 1.95, 0.16), TIMBER)
	_box(Vector3(0.0, 2.34, -d * 0.38), Vector3(4.35, 0.14, 0.26), CEDAR)
	if detail == 0:
		for gx in [-1.2, -0.4, 0.4, 1.2]:
			_box(Vector3(gx, 1.48, -d * 0.38), Vector3(0.06, 1.65, 0.06), WOOD_LIGHT)
		_lantern(Vector3(0.0, 2.02, -d * 0.38 + 0.14), 0.65)

# --- 8: Lantern Post ---
func _lantern_post() -> void:
	_prism(Vector3.ZERO, [-1.4, 0.34, 0.48, 0.28, 0.62, 0.20], STONE, 6)
	_prism(Vector3.ZERO, [0.58, 0.13, 3.35, 0.095], TIMBER, 6)
	_box(Vector3(0.0, 3.42, 0.38), Vector3(0.11, 0.11, 0.98), TIMBER)
	if detail < 2:
		_beam(Vector3(0.0, 2.75, 0.08), Vector3(0.0, 3.36, 0.58), 0.045, CEDAR)
	_lantern(Vector3(0.0, 3.04, 0.78), 1.05)
	trim._box(Vector3(0.0, 3.34, 0.0), Vector3(0.21, 0.22, 0.20), BRONZE, 0.54)
	trim._prism(Vector3.ZERO, [3.43, 0.12, 3.50, 0.13, 3.64, 0.0], GOLD, 6, 0.56)
	var hook = Vector3(0.0, 3.39, 0.78)
	trim._prism(hook, [-0.09, 0.10, -0.04, 0.055, 0.10, 0.082, 0.14, 0.04], BRONZE, 8, 0.55)
	for i in 6:
		var angle = TAU * (i + 0.5) / 6.0
		var out = Vector3(sin(angle), 0.0, cos(angle))
		var edge = U.cross(out) * 0.018
		var base = hook - U * 0.47 + out * 0.16
		var crown = hook - U * 0.18 + out * 0.18
		trim._poly(base - edge, crown - edge, crown + edge, base + edge, BRONZE, out, 0.48)
	if detail < 2:
		trim._prism(Vector3.ZERO, [-0.22, 0.37, 0.08, 0.37, 0.17, 0.30], STONE_DARK, 6)
		trim._prism(Vector3.ZERO, [0.53, 0.245, 0.62, 0.245, 0.68, 0.16, 0.82, 0.135], BRONZE, 6, 0.52)
	if detail == 0:
		trim._prism(Vector3.ZERO, [2.66, 0.12, 2.71, 0.13, 2.84, 0.12], BRONZE, 6, 0.52)
		trim._prism(Vector3(0, 2.83, 0.78), [-0.11, 0.01, -0.03, 0.075, 0.04, 0.04], GOLD, 6, 0.54)

# --- 9: Stone Garden Wall ---
func _stone_wall() -> void:
	_box(Vector3(0.0, -0.15, 0.0), Vector3(3.4, 2.25, 0.52), STONE)
	_box(Vector3(0.0, 1.02, 0.0), Vector3(3.48, 0.12, 0.62), STONE_DARK)
	for sx in [-1.62, 1.62]:
		_box(Vector3(sx, 0.05, 0.0), Vector3(0.68, 2.55, 0.68), STONE_DARK)
		_box(Vector3(sx, 1.38, 0.0), Vector3(0.78, 0.14, 0.78), SLATE)
	if detail == 0:
		_box(Vector3(0.0, 1.26, 0.0), Vector3(3.15, 0.08, 0.1), CEDAR)

# --- 10: Plaza Bench & Waypost ---
func _bench() -> void:
	for sx in [-0.88, 0.88]:
		_box(Vector3(sx, -0.32, 0.0), Vector3(0.28, 1.56, 0.54), STONE)
	_box(Vector3(0.0, 0.48, 0.02), Vector3(2.2, 0.1, 0.58), WOOD_LIGHT)
	_box(Vector3(0.0, 0.86, -0.24), Vector3(2.15, 0.24, 0.09), CEDAR)
	if detail == 0:
		for sx in [-0.82, 0.82]:
			_box(Vector3(sx, 0.68, -0.24), Vector3(0.09, 0.42, 0.09), TIMBER)
		_prism(Vector3(1.42, 0.0, -0.05), [-0.8, 0.22, 0.78, 0.18, 0.92, 0.12], STONE_DARK, 6)
		_lantern(Vector3(1.42, 1.08, -0.05), 0.62)

func _scarecrow() -> void:
	_prism(Vector3.ZERO, [-0.45, 0.075, 2.02, 0.055], TIMBER, 6)
	trim._beam(Vector3(-1.06, 1.52, 0), Vector3(1.06, 1.52, 0), 0.047, CEDAR)
	trim._prism(Vector3.ZERO, [0.67, 0.35, 1.0, 0.22, 1.49, 0.32, 1.66, 0.12], CLAY_DARK)
	trim._prism(Vector3.ZERO, [0.94, 0.25, 1.04, 0.25], TIMBER)
	trim._prism(Vector3.ZERO, [1.63, 0.12, 1.75, 0.22, 1.97, 0.21, 2.07, 0.1], CANVAS)
	trim._prism(Vector3.ZERO, [1.96, 0.46, 2.02, 0.42, 2.06, 0.24, 2.27, 0.17, 2.3, 0.08], GOLD, 12)
	trim._prism(Vector3.ZERO, [2.05, 0.25, 2.12, 0.23], TIMBER)
	trim._prism(Vector3.ZERO, [1.55, 0.23, 1.68, 0.19], JADE)
	for side in [-1.0, 1.0]:
		trim._beam(Vector3(side * 0.16, 1.48, 0), Vector3(side * 0.79, 1.49, 0), 0.135, CLAY)
		trim._box(Vector3(side * 0.08, 1.85, 0.2), Vector3(0.045, 0.056, 0.035), DARK)
		if detail == 0:
			for j in range(-2, 3):
				trim._beam(Vector3(side * 0.77, 1.46, 0), Vector3(side * (0.95 + 0.03 * j), 1.44 + j * 0.05, j * 0.03), 0.018, GOLD)
	trim._beam(Vector3(-0.08, 1.61, 0.2), Vector3(-0.22, 1.16, 0.3), 0.066, JADE)

# --- 12: Walkable Timber Footbridge (6 m along Z, 2.4 m wide, deck top at Y = 0) ---
func _footbridge() -> void:
	# Thin walkable plank deck: X [-1.2, 1.2], Y [-0.18, 0.0], Z [-3.0, 3.0]
	_box(Vector3(0.0, -0.09, 0.0), Vector3(2.4, 0.18, 6.0), WOOD_LIGHT, 0.0, 0.0, true)
	for end in [-1.0, 1.0]:
		var lip = Z * end * 3.0
		var toe = Z * end * 4.8 - U * 0.82
		_poly(lip - X * 1.15, lip + X * 1.15, toe + X * 1.15, toe - X * 1.15, CEDAR, U)
	# Support pilings extending well below grade into deep basin beds
	for pz in [-2.6, 0.0, 2.6]:
		for sx in [-1.04, 1.04]:
			_box(Vector3(sx, -4.84, pz), Vector3(0.22, 9.32, 0.22), TIMBER)
	# Open-ended side rail posts and handrails
	for sx in [-1.12, 1.12]:
		_box(Vector3(sx, 0.92, 0.0), Vector3(0.16, 0.10, 5.84), CEDAR)
		for pz in [-2.82, -0.94, 0.94, 2.82]:
			_box(Vector3(sx, 0.46, pz), Vector3(0.16, 0.96, 0.16), TIMBER)
	# Visual underside stringers
	for sx in [-0.88, 0.88]:
		trim._box(Vector3(sx, -0.27, 0.0), Vector3(0.18, 0.18, 5.86), TIMBER, 0.0, 0.0, true)
	if detail < 2:
		for sx in [-1.12, 1.12]:
			trim._box(Vector3(sx, 0.48, 0.0), Vector3(0.10, 0.08, 5.76), CEDAR)
		for sx in [-1.02, 1.02]:
			trim._box(Vector3(sx, 0.04, 0.0), Vector3(0.12, 0.08, 5.92), CEDAR)
		for pz in [-2.6, 0.0, 2.6]:
			trim._box(Vector3(0.0, -0.27, pz), Vector3(2.26, 0.16, 0.18), TIMBER, 0.0, 0.0, true)
			for sx in [-1.04, 1.04]:
				trim._prism(Vector3(sx, 0.0, pz), [-9.5, 0.16, -0.82, 0.14], STONE_DARK, 6)
	if detail == 0:
		for sx in [-1.12, 1.12]:
			for pz in [-2.82, -0.94, 0.94, 2.82]:
				trim._box(Vector3(sx, 0.99, pz), Vector3(0.16, 0.06, 0.16), BRONZE, 0.5)
			for bz in [-1.88, 0.0, 1.88]:
				trim._box(Vector3(sx, 0.46, bz), Vector3(0.08, 0.88, 0.08), WOOD_LIGHT)
		for pz in [-2.6, 0.0, 2.6]:
			for sx in [-1.0, 1.0]:
				trim._beam(Vector3(sx * 1.02, -0.88, pz), Vector3(sx * 0.42, -0.22, pz), 0.06, CEDAR)
		for pz in [-2.0, 2.0]:
			for sx in [-1.02, 1.02]:
				trim._beam(Vector3(sx, -0.82, pz + (0.58 if pz > 0.0 else -0.58)), Vector3(sx, -0.22, pz), 0.055, TIMBER)

# --- 13: Highland Lookout Watchtower (slender octagonal stone-and-timber beacon tower, r <= 3 m) ---
func _highland_watchtower() -> void:
	var sides = 8
	# Deep battered octagonal stone plinth extending to -2.2 m
	_prism(Vector3.ZERO, [-2.2, 2.42, 0.55, 2.15, 0.65, 2.24], STONE_DARK, sides)
	# Slender tapered stone shaft
	_prism(Vector3.ZERO, [0.65, 1.96, 5.45, 1.58], STONE, sides)
	# Compact entry landing & door on +Z (stays within r <= 3 m)
	_box(Vector3(0.0, -0.75, 2.02), Vector3(1.56, 2.65, 0.72), STONE_DARK)
	_door(Vector3(0.0, 0.58, 1.82), Z, 0.96, 2.02)
	# Corbelled collar + cantilevered timber lookout platform
	_prism(Vector3.ZERO, [5.35, 1.62, 6.05, 2.38], STONE_DARK, sides)
	_prism(Vector3.ZERO, [6.05, 2.52, 6.32, 2.52], WOOD_LIGHT, sides)
	# Timber lookout parapet & 8 perimeter gallery posts supporting the slate roof
	_prism(Vector3.ZERO, [6.30, 2.44, 7.18, 2.44], CEDAR, sides, 0.0, 0.0, false)
	for i in sides:
		var a = TAU * (i + 0.5) / sides
		var pos = Vector3(sin(a), 0.0, cos(a)) * 2.22
		_prism(pos, [6.30, 0.14, 9.02, 0.12], TIMBER, 6)
	_prism(Vector3.ZERO, [8.88, 2.42, 9.16, 2.48], TIMBER, sides)
	# Central glowing highland beacon brazier inside the open lookout gallery
	_prism(Vector3.ZERO, [6.32, 0.72, 7.22, 0.56], STONE_DARK, sides)
	_prism(Vector3.ZERO, [7.18, 0.54, 7.52, 0.84, 7.58, 0.78], BRONZE, sides, 0.52)
	_prism(Vector3.ZERO, [7.46, 0.62, 7.78, 0.42, 8.08, 0.12], HEARTH, 6, 0.05, 1.35)
	_prism(Vector3.ZERO, [7.62, 0.34, 7.98, 0.22, 8.24, 0.04], GLOW, 6, 0.05, 1.45)
	# Steep octagonal highland slate roof + finial + flagpole
	_prism(Vector3.ZERO, [9.02, 2.86, 9.24, 2.82], SLATE, sides)
	_prism(Vector3.ZERO, [9.24, 2.78, 12.15, 0.18], SLATE_HI, sides)
	_prism(Vector3.ZERO, [12.08, 0.22, 12.34, 0.28, 12.56, 0.10], GOLD, 6, 0.6)
	_prism(Vector3.ZERO, [12.48, 0.065, 14.65, 0.04], TIMBER, 6)
	# Roof soffit underside & streaming highland pennant flag in trim
	for i in sides:
		var a = Z.rotated(U, TAU * (i + 0.5) / sides)
		var b = Z.rotated(U, TAU * (i + 1.5) / sides)
		trim._poly(a * 2.84 + U * 9.02, b * 2.84 + U * 9.02, b * 2.18 + U * 9.08, a * 2.18 + U * 9.08, CEDAR, -U)
	var fp0 = Vector3(0.05, 13.78, 0.0)
	var fp1 = Vector3(0.05, 14.52, 0.0)
	var fp2 = Vector3(1.52, 14.22, 0.06)
	var fp3 = Vector3(1.32, 13.94, 0.04)
	trim._poly(fp0, fp1, fp2, fp3, CLAY, Z)
	trim._poly(fp0, fp1, fp2, fp3, CLAY, -Z)
	if detail < 2:
		trim._prism(Vector3.ZERO, [14.62, 0.07, 14.78, 0.02], GOLD, 6, 0.62)
		trim._prism(Vector3.ZERO, [7.16, 2.52, 7.26, 2.52], TIMBER, sides, 0.0, 0.0, false)
		for i in sides:
			var a = TAU * (i + 0.5) / sides
			var out = Vector3(sin(a), 0.0, cos(a))
			trim._beam(out * 1.58 + U * 4.62, out * 2.36 + U * 6.06, 0.075, TIMBER)
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var n = Vector3(sin(a), 0.0, cos(a))
			_window(n * 1.76 + U * 3.35, n, 0.34, 0.88, 0.78)
		trim._beam(Vector3(2.18, 8.92, 0.0), Vector3(2.68, 8.92, 0.0), 0.045, BRONZE, 0.5)
	if detail == 0:
		trim._prism(Vector3.ZERO, [9.06, 2.54, 9.20, 2.58], JADE, sides, 0.16)
		trim._poly(Vector3(0.05, 14.08, 0.01), Vector3(0.05, 14.22, 0.01), Vector3(1.42, 14.12, 0.06), Vector3(1.38, 14.02, 0.05), GOLD, Z, 0.5)
		trim._poly(Vector3(0.05, 14.08, -0.01), Vector3(0.05, 14.22, -0.01), Vector3(1.42, 14.12, 0.04), Vector3(1.38, 14.02, 0.03), GOLD, -Z, 0.5)
		_lantern(Vector3(0.0, 8.46, 2.52), 0.78)
		trim._beam(Vector3(0.0, 8.88, 2.18), Vector3(0.0, 8.88, 2.56), 0.04, BRONZE, 0.5)

func _highland_watchtower_silk() -> void:
	if detail > 1:
		return
	_ribbon(Vector3(2.50, 8.88, 0.0), 2.35, 0.44, 0.42, 0.46)

# --- 14: Split-Timber Field Fence (2.3 m span along X, grounded posts) ---
func _field_fence() -> void:
	var weather = TIMBER.lerp(STONE, 0.28)
	var rail = CEDAR.lerp(STONE, 0.22)
	for sx in [-1.10, 1.10]:
		_box(Vector3(sx, 0.34, 0.0), Vector3(0.15, 1.48, 0.15), TIMBER)
	_box(Vector3(0.0, 0.86, 0.0), Vector3(2.32, 0.10, 0.08), rail)
	_box(Vector3(0.0, 0.44, 0.0), Vector3(2.32, 0.10, 0.08), weather)
	if detail < 2:
		for sx in [-1.10, 1.10]:
			trim._box(Vector3(sx, 1.10, 0.0), Vector3(0.18, 0.05, 0.18), weather)
		trim._beam(Vector3(-1.04, 0.46, 0.02), Vector3(0.0, 0.84, 0.02), 0.036, weather)
	if detail == 0:
		for sx in [-1.10, 1.10]:
			for ry in [0.44, 0.86]:
				trim._box(Vector3(sx, ry, 0.06), Vector3(0.05, 0.05, 0.06), WOOD_LIGHT)
			trim._prism(Vector3(sx, 0.0, 0.08), [-0.18, 0.13, 0.06, 0.09], STONE_DARK, 5)

# --- 15: Weathered Broken Field Fence (2.3 m span along X) ---
func _broken_fence() -> void:
	var weather = TIMBER.lerp(STONE, 0.44)
	var pale = WOOD_LIGHT.lerp(STONE, 0.40)
	_box(Vector3(-1.10, 0.30, 0.0), Vector3(0.15, 1.40, 0.15), weather)
	_beam(Vector3(1.10, -0.35, 0.0), Vector3(1.18, 0.62, 0.08), 0.072, weather)
	_beam(Vector3(-1.12, 0.84, 0.0), Vector3(-0.34, 0.78, 0.03), 0.048, pale)
	_beam(Vector3(-0.10, 0.10, 0.14), Vector3(0.95, 0.46, 0.04), 0.046, weather)
	_beam(Vector3(-1.12, 0.42, 0.0), Vector3(1.14, 0.28, 0.05), 0.046, weather)
	if detail < 2:
		trim._beam(Vector3(-0.62, 0.06, 0.24), Vector3(0.32, 0.04, 0.34), 0.042, pale)
		trim._prism(Vector3(-1.10, 0.0, 0.08), [-0.18, 0.14, 0.07, 0.10], STONE_DARK, 5)
	if detail == 0:
		trim._beam(Vector3(-0.36, 0.78, 0.03), Vector3(-0.18, 0.82, 0.05), 0.022, pale)
		trim._beam(Vector3(-0.36, 0.76, 0.02), Vector3(-0.22, 0.71, 0.01), 0.020, weather)
		trim._box(Vector3(-1.10, 1.02, 0.0), Vector3(0.17, 0.05, 0.17), STONE_DARK)

# --- 16: Tied Wheat Sheaf Stack (3 cinched sheaves clustered into a harvest stook) ---
func _wheat_sheaf() -> void:
	var straw = GOLD.lerp(CANVAS, 0.24)
	var twine = TIMBER
	var sides = 8 if detail == 0 else (6 if detail == 1 else 5)
	var offsets = [
		[Vector3(0.0, 0.0, 0.24), 1.24, 1.0],
		[Vector3(-0.22, 0.0, -0.15), 1.16, 0.94],
		[Vector3(0.22, 0.0, -0.14), 1.18, 0.96],
	]
	for cfg in offsets:
		var o: Vector3 = cfg[0]
		var h: float = cfg[1]
		var r: float = cfg[2]
		_prism(o, [-0.18, 0.28 * r, 0.18, 0.26 * r, 0.56, 0.14 * r, 0.96, 0.25 * r, h, 0.05 * r], straw, sides)
		_prism(o, [0.51, 0.165 * r, 0.60, 0.165 * r], twine, sides)
	if detail < 2:
		for i in 3:
			var o: Vector3 = offsets[i][0]
			var h: float = offsets[i][1]
			var out = Vector3(o.x, 0.0, o.z).normalized()
			trim._beam(o + U * (h * 0.78), o + out * 0.22 + U * (h + 0.10), 0.032, GOLD)
		trim._beam(Vector3(0.32, 0.02, 0.22), Vector3(0.06, 0.86, 0.08), 0.11, straw)
		trim._beam(Vector3(0.20, 0.42, 0.16), Vector3(0.18, 0.48, 0.15), 0.125, twine)
	if detail == 0:
		for i in 3:
			var o: Vector3 = offsets[i][0]
			var h: float = offsets[i][1]
			var out = Vector3(o.x, 0.0, o.z).normalized()
			var side = U.cross(out)
			trim._beam(o + U * (h * 0.82), o + (out + side * 0.5).normalized() * 0.24 + U * (h + 0.08), 0.022, GOLD)
			trim._beam(o + U * (h * 0.82), o + (out - side * 0.5).normalized() * 0.24 + U * (h + 0.06), 0.022, GOLD)
			trim._box(o + out * 0.16 + U * 0.55, Vector3(0.06, 0.06, 0.06), CEDAR)

# --- 17: Farmer Cottage (Highland cottage + harvest grain/hay details) ---
func _farmer_cottage() -> void:
	_cottage()
	var straw = GOLD.lerp(CANVAS, 0.22)
	var bale = GOLD.lerp(WOOD_LIGHT, 0.30)
	# Grounded harvest bale & grain crate tucked beside the -X wall (within cottage footprint)
	_box(Vector3(-3.16, 0.34, -0.85), Vector3(0.56, 0.72, 1.38), bale)
	_box(Vector3(2.26, 0.90, 2.28), Vector3(0.58, 0.54, 0.56), CEDAR)
	# Rustic timber hay rack canopy along -X side + tied porch wheat sheaves in trim
	trim._box(Vector3(-3.18, 0.88, -0.85), Vector3(0.66, 0.08, 1.56), TIMBER)
	for sz in [-1.52, -0.18]:
		trim._box(Vector3(-3.36, 0.44, sz), Vector3(0.10, 0.92, 0.10), TIMBER)
	if detail < 2:
		# Tied harvest sheaves on the left porch corner & gold fascia trim
		for sx in [-2.22, -1.82]:
			trim._prism(Vector3(sx, 0.56, 2.30), [0.0, 0.20, 0.42, 0.11, 0.86, 0.19, 1.04, 0.04], straw, 6)
			trim._prism(Vector3(sx, 0.56, 2.30), [0.38, 0.13, 0.46, 0.13], TIMBER, 6)
		trim._box(Vector3(0.0, 2.94, 3.16), Vector3(6.28, 0.12, 0.10), GOLD)
		trim._prism(Vector3(2.26, 1.18, 2.28), [0.0, 0.22, 0.26, 0.14], CANVAS, 6)
	if detail == 0:
		# Leaned wooden rake/pitchfork & extra stacked grain sack by porch
		trim._beam(Vector3(-2.62, 0.60, 2.48), Vector3(-2.46, 2.18, 1.72), 0.028, WOOD_LIGHT)
		trim._box(Vector3(-2.46, 2.18, 1.72), Vector3(0.38, 0.05, 0.05), TIMBER)
		trim._box(Vector3(-3.16, 0.74, -0.50), Vector3(0.42, 0.28, 0.62), straw)
		trim._beam(Vector3(-3.36, 0.54, -1.52), Vector3(-2.90, 0.85, -1.52), 0.04, CEDAR)
		trim._beam(Vector3(-3.36, 0.54, -0.18), Vector3(-2.90, 0.85, -0.18), 0.04, CEDAR)

# --- 18: Fisher Cottage (Highland cottage + net drying rack, barrels & oars) ---
func _fisher_cottage() -> void:
	_cottage()
	var net_col = CANVAS.lerp(SLATE_HI, 0.35)
	var fish_col = SLATE_HI.lerp(CREAM, 0.35)
	# Timber fish barrels on porch + drying rack posts on -X wall (within cottage footprint)
	_prism(Vector3(2.26, 0.58, 2.28), [0.0, 0.26, 0.34, 0.29, 0.68, 0.25], CEDAR, 8 if detail < 2 else 6)
	_box(Vector3(-3.24, 0.82, -0.65), Vector3(0.14, 1.72, 0.14), TIMBER)
	_box(Vector3(-3.24, 0.82, 0.75), Vector3(0.14, 1.72, 0.14), TIMBER)
	# Drying rack crossbar & draped net panel in trim
	trim._box(Vector3(-3.24, 1.62, 0.05), Vector3(0.10, 0.10, 1.56), WOOD_LIGHT)
	trim._poly(
		Vector3(-3.28, 1.56, -0.60), Vector3(-3.28, 1.56, 0.70),
		Vector3(-3.18, 0.62, 0.62), Vector3(-3.18, 0.62, -0.52),
		net_col, -X
	)
	trim._poly(
		Vector3(-3.28, 1.56, 0.70), Vector3(-3.28, 1.56, -0.60),
		Vector3(-3.18, 0.62, -0.52), Vector3(-3.18, 0.62, 0.62),
		net_col, X
	)
	if detail < 2:
		# Jade maritime porch fascia trim + leaned wooden oars + second barrel
		trim._box(Vector3(0.0, 2.94, 3.16), Vector3(6.28, 0.12, 0.10), JADE)
		trim._prism(Vector3(1.76, 0.58, 2.38), [0.0, 0.21, 0.26, 0.23, 0.52, 0.20], TIMBER, 6)
		for sx in [-2.70, -2.48]:
			trim._beam(Vector3(sx, 0.60, 2.52), Vector3(sx + 0.14, 2.32, 1.78), 0.030, WOOD_LIGHT)
			trim._box(Vector3(sx + 0.14, 2.26, 1.80), Vector3(0.14, 0.48, 0.04), CEDAR)
	if detail == 0:
		# Hanging dried fish silhouettes on the rack + bronze barrel hoops & coiled rope
		for fz in [-0.36, 0.02, 0.40]:
			trim._prism(Vector3(-3.32, 1.18, fz), [0.0, 0.04, 0.18, 0.08, 0.34, 0.03], fish_col, 5)
		trim._prism(Vector3(2.26, 0.58, 2.28), [0.16, 0.295, 0.21, 0.295], BRONZE, 8, 0.5)
		trim._prism(Vector3(2.26, 0.58, 2.28), [0.50, 0.285, 0.55, 0.285], BRONZE, 8, 0.5)
		trim._prism(Vector3(-1.55, 0.60, 2.34), [0.0, 0.22, 0.12, 0.20], CANVAS, 8)

# --- 19: Walkable Timber Fishing / Boat Dock (+Z extends out over water, deck top at Y = 0) ---
func _fishing_dock() -> void:
	# Walkable timber pier deck: X [-1.25, 1.25], Y [-0.18, 0.0], Z [-2.6, 3.6]
	_box(Vector3(0.0, -0.09, 0.5), Vector3(2.5, 0.18, 6.2), WOOD_LIGHT, 0.0, 0.0, true)
	# Walkable shore approach ramp at -Z connecting cleanly to bank terrain
	var lip = Vector3(0.0, 0.0, -2.6)
	var toe = Vector3(0.0, -0.56, -4.0)
	_poly(lip - X * 1.18, lip + X * 1.18, toe + X * 1.18, toe - X * 1.18, CEDAR, U)
	_box(Vector3(0.0, -1.25, -2.95), Vector3(2.44, 2.15, 0.92), STONE_DARK)
	# Deep timber pilings extending well below water surface into lake/inlet bed
	for pz in [-2.2, 0.6, 3.25]:
		for sx in [-1.06, 1.06]:
			_box(Vector3(sx, -4.59, pz), Vector3(0.24, 8.82, 0.24), TIMBER)
	# Visual underside stringers, edge curbs, and mooring bollards
	for sx in [-0.90, 0.90]:
		trim._box(Vector3(sx, -0.26, 0.5), Vector3(0.18, 0.16, 6.0), TIMBER, 0.0, 0.0, true)
	for pz in [-2.2, 0.6, 3.25]:
		trim._box(Vector3(0.0, -0.26, pz), Vector3(2.36, 0.16, 0.20), TIMBER, 0.0, 0.0, true)
	for sx in [-1.14, 1.14]:
		for pz in [-1.8, 0.85, 3.32]:
			trim._box(Vector3(sx, 0.34, pz), Vector3(0.20, 0.68, 0.20), TIMBER)
	if detail < 2:
		# Low edge curb rails (walkable, open sides for fishing/boarding) + dockhead lantern post
		for sx in [-1.18, 1.18]:
			trim._box(Vector3(sx, 0.05, 0.5), Vector3(0.10, 0.10, 6.08), CEDAR)
		trim._prism(Vector3(1.08, 0.0, 3.28), [0.0, 0.10, 2.55, 0.08], TIMBER, 6)
		trim._box(Vector3(1.08, 2.58, 3.52), Vector3(0.09, 0.09, 0.62), TIMBER)
		trim._lantern(Vector3(1.08, 2.27, 3.74), 0.82)
	if detail == 0:
		# Bronze bollard caps, coiled mooring rope, and fish crate on far-left corner
		for sx in [-1.14, 1.14]:
			for pz in [-1.8, 0.85, 3.32]:
				trim._box(Vector3(sx, 0.71, pz), Vector3(0.22, 0.06, 0.22), BRONZE, 0.52)
		trim._box(Vector3(-0.78, 0.26, 3.05), Vector3(0.54, 0.46, 0.54), CEDAR)
		trim._prism(Vector3(-0.78, 0.0, 2.38), [0.0, 0.22, 0.12, 0.20], CANVAS, 8)
		trim._beam(Vector3(1.08, 2.02, 3.30), Vector3(1.08, 2.54, 3.66), 0.04, CEDAR)

func make(variant_id: int, lod: int = 0) -> Mesh:
	var model = ArrayMesh.new()
	detail = clampi(lod, 0, 2)
	trim = get_script().new()
	match variant_id:
		0: _bell_pavilion()
		1: _stone_well()
		2: _cottage()
		3: _longhouse()
		4: _workshop()
		5: _watchtower()
		6: _market_stall()
		7: _garden_bed()
		8: _lantern_post()
		9: _stone_wall()
		11: _scarecrow()
		12: _footbridge()
		13: _highland_watchtower()
		14: _field_fence()
		15: _broken_fence()
		16: _wheat_sheaf()
		17: _farmer_cottage()
		18: _fisher_cottage()
		19: _fishing_dock()
		_: _bench()
	_flush(model, ALLOY)
	# Surface zero is used for collision by world/solid.gd.
	trim._flush(model, ALLOY)
	trim = null
	if variant_id == 0:
		_bell_pavilion_silk()
	elif variant_id == 5:
		_watchtower_silk()
	elif variant_id == 13:
		_highland_watchtower_silk()
	_flush(model, SILK)
	return model
