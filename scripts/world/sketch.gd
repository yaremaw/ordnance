class_name Sketch
extends RefCounted
## Flat see-through shapes on the ground, for previews and selection marks.

var _v := PackedVector3Array()
var _c := PackedColorArray()


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color, y: float) -> void:
	for p: Vector2 in [a, b, c]:
		_v.append(Vector3(p.x, y + 0.14, p.y))   # over the kerbs
		_c.append(col.srgb_to_linear())


func poly(p: PackedVector2Array, col: Color, y := 0.3) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	for i in range(0, t.size(), 3):
		_tri(p[t[i]], p[t[i + 1]], p[t[i + 2]], col, y)


func line(p: PackedVector2Array, width: float, col: Color, y := 0.34, closed := false) -> void:
	var n := p.size()
	if n < 2:
		return
	var h := width * 0.5
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in n:
		var d0 := (p[i] - p[(i - 1 + n) % n]).normalized() if closed or i > 0 else Vector2.ZERO
		var d1 := (p[(i + 1) % n] - p[i]).normalized() if closed or i < n - 1 else Vector2.ZERO
		var d := (d0 + d1).normalized()
		var s := Vector2(-d.y, d.x) * h / maxf(0.4, d.dot(d1 if d1 != Vector2.ZERO else d0))
		a.append(p[i] + s)
		b.append(p[i] - s)
	for i in (n if closed else n - 1):
		var k := (i + 1) % n
		_tri(a[i], a[k], b[k], col, y)
		_tri(a[i], b[k], b[i], col, y)


func dashes(a: Vector2, b: Vector2, width: float, col: Color, on := 2.0, off := 1.6) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / maxf(l, 0.001)
	var s := 0.0
	while s < l:
		line(PackedVector2Array([a + d * s, a + d * minf(s + on, l)]), width, col, 0.38)
		s += on + off


func disc(c: Vector2, r: float, col: Color, y := 0.36) -> void:
	for i in 24:
		_tri(c, c + Vector2.from_angle(TAU * i / 24.0) * r, c + Vector2.from_angle(TAU * (i + 1) / 24.0) * r, col, y)


func ring(c: Vector2, r: float, width: float, col: Color, y := 0.34) -> void:
	var p := PackedVector2Array()
	for i in 72:
		p.append(c + Vector2.from_angle(TAU * i / 72.0) * r)
	line(p, width, col, y, true)


func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
