class_name Ribbon
extends RefCounted
## Builds flat or profiled strips along a curve: roads, painted lines, ballast, rails.

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()


## Strip between two offsets from the centre line. layer = land texture, paint = worn painted line.
func add(line: PackedVector2Array, from: float, to: float, y: float, col: Color, layer: int, paint := false) -> void:
	profile(line, [Vector2(from, y), Vector2(to, y)], col, layer, paint)


## Extrudes a cross section [(offset, height), ...], listed from left to right.
func profile(line: PackedVector2Array, section: Array, col: Color, layer: int, paint := false, rise := PackedFloat32Array()) -> void:
	if line.size() < 2:
		return
	var side := Way.sides(line)
	var c := col.srgb_to_linear()
	for k in section.size() - 1:
		var a: Vector2 = section[k]
		var b: Vector2 = section[k + 1]
		var base := _v.size()
		var l := 0.0
		var up := Vector2(a.y - b.y, b.x - a.x).normalized()
		for i in line.size():
			if i > 0:
				l += line[i].distance_to(line[i - 1])
			for e in 2:
				var s: Vector2 = [a, b][e]
				var p := line[i] + side[i] * s.x
				_v.append(Vector3(p.x, s.y + (0.0 if rise.is_empty() else rise[i]), p.y))
				_n.append(Vector3(side[i].x * up.x, up.y, side[i].y * up.x).normalized())
				_c.append(c)
				_uv.append(Vector2(e, l))
				_uv2.append(Vector2(layer, 1.0 if paint else 0.0))
			if i > 0:
				var q := base + i * 2
				_i.append_array([q - 2, q + 1, q - 1, q - 2, q, q + 1])


func empty() -> bool:
	return _v.is_empty()


func commit(mat: Material = null) -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	Models.setup()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat if mat else Models.strip)
	return m
