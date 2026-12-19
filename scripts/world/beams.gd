class_name Beams
extends RefCounted
## Builds steelwork from square beams and plates in the look of the static models: galleries, masts.

const METAL := 5
const PLAIN := 0
const GALV := Color("979d9f")
const STEEL := Color("5c6367")
const DARK := Color("33383b")

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()


## Beam from a to b. up tells which way its height h points.
func beam(a: Vector3, b: Vector3, w: float, h: float, col := STEEL, layer := METAL, up := Vector3.UP, caps := false) -> void:
	var z := b - a
	var l := z.length()
	if l < 0.01:
		return
	z /= l
	var x := z.cross(up if absf(z.dot(up)) < 0.98 else Vector3.RIGHT).normalized()
	var y := x.cross(z)
	var c := [x * w * 0.5 + y * h * 0.5, -x * w * 0.5 + y * h * 0.5, -x * w * 0.5 - y * h * 0.5, x * w * 0.5 - y * h * 0.5]
	var n := [y, -x, -y, x]
	var s := [w, h, w, h]
	for k in 4:
		_quad(a + c[k], b + c[k], b + c[(k + 1) % 4], a + c[(k + 1) % 4], n[k], l, s[k], col, layer)
	if caps:
		_quad(a + c[0], a + c[1], a + c[2], a + c[3], -z, w, h, col, layer)
		_quad(b + c[1], b + c[0], b + c[3], b + c[2], z, w, h, col, layer)


## Round pipe from a to b, open at its ends.
func tube(a: Vector3, b: Vector3, r: float, col := GALV, layer := METAL, seg := 8) -> void:
	var z := b - a
	var l := z.length()
	if l < 0.01:
		return
	z /= l
	var x := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := x.cross(z)
	for k in seg:
		var u0 := x * cos(TAU * k / seg) + y * sin(TAU * k / seg)
		var u1 := x * cos(TAU * (k + 1) / seg) + y * sin(TAU * (k + 1) / seg)
		var o := _v.size()
		_quad(a + u0 * r, b + u0 * r, b + u1 * r, a + u1 * r, (u0 + u1).normalized(), l, TAU * r / seg, col, layer)
		for e: Array in [[o, u0], [o + 1, u0], [o + 2, u1], [o + 3, u1]]:
			_n[e[0]] = e[1]


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, l: float, w: float, col: Color, layer: int) -> void:
	var o := _v.size()
	_v.append_array([a, b, c, d])
	_n.append_array([n, n, n, n])
	var t := (b - a).normalized()
	var side := 1.0 if (d - a).dot(n.cross(t)) < 0.0 else -1.0
	for k in 4:
		_t.append_array([t.x, t.y, t.z, side])
	_c.append_array([col, col, col, col])
	_uv.append_array([Vector2(0, 0), Vector2(l, 0), Vector2(l, w), Vector2(0, w)])
	var u := Vector2(layer, 0.5)
	_uv2.append_array([u, u, u, u])
	_i.append_array([o, o + 1, o + 2, o, o + 2, o + 3] if (b - a).cross(c - a).dot(n) < 0.0 else [o, o + 2, o + 1, o, o + 3, o + 2])


func empty() -> bool:
	return _v.is_empty()


## The surface as plain numbers. Safe to call away from the main thread.
func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_TANGENT] = _t
	a[Mesh.ARRAY_INDEX] = _i
	return a


func commit(into: ArrayMesh = null) -> ArrayMesh:
	var m := into if into else ArrayMesh.new()
	if not _v.is_empty():
		add_to(m, arrays())
	return m


static func add_to(m: ArrayMesh, a: Array) -> void:
	Models.setup()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(m.get_surface_count() - 1, Models.body)
