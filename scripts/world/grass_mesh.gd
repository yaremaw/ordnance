class_name GrassMesh
extends RefCounted
## The clump of grass: solid blades, no textures and nothing see-through. All kinds of plants and all distances share one
## list of blades. The finer meshes only have more of them: grass.gdshader gives every blade its place and shape from the
## numbers here, lets the surplus ones shrink and the others widen on the way to the next mesh, and so the change of the
## mesh itself cannot be seen.
## UV: side of the blade (-1, 1, at the tip 0) and how far up. UV2: number of the blade, phase. CUSTOM0 and VERTEX: dice.

const BLADES: Array[int] = [26, 14, 6]   ## of each level, the same in grass.gdshader
const HEADS := 5
static var _made := {}


static func clump(level: int) -> ArrayMesh:
	if not _made.has(level):
		_made[level] = _build(level)
	return _made[level]


static func _build(level: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var v := PackedVector3Array()
	var c := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in BLADES[level]:
		var dice := Vector3(r.randf(), r.randf(), r.randf())
		# however many are left, they fill the circle evenly
		var col := Color(fposmod(i * 0.381966 + r.randf() * 0.08, 1.0), r.randf(), fposmod(i * 0.618 + 0.3 + r.randf() * 0.1, 1.0), r.randf())
		var phase := r.randf()
		var at := v.size()
		var points := [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 0.58), Vector2(1, 0.58), Vector2(0, 1)] if level == 0 else [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]
		for p: Vector2 in points:
			v.append(dice)
			c.append_array([col.r, col.g, col.b, col.a])
			uv.append(p)
			uv2.append(Vector2(i, phase))
		ix.append_array([at, at + 1, at + 3, at, at + 3, at + 2, at + 2, at + 3, at + 4] if level == 0 else [at, at + 1, at + 2])
	return _mesh(v, c, uv, uv2, ix)


## The heads of the flowers, at the same places above the blades with the same numbers.
static func heads() -> ArrayMesh:
	if _made.has("heads"):
		return _made["heads"]
	var blades := clump(0).surface_get_arrays(0)
	var v := PackedVector3Array()
	var c := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in HEADS:
		var at := v.size()
		for k in 5:   # heart and four petals
			v.append(blades[Mesh.ARRAY_VERTEX][i * 5])
			c.append_array(blades[Mesh.ARRAY_CUSTOM0].slice(i * 20, i * 20 + 4))
			uv.append(Vector2(k, 2))
			uv2.append(blades[Mesh.ARRAY_TEX_UV2][i * 5])
		ix.append_array([at, at + 1, at + 2, at, at + 2, at + 3, at, at + 3, at + 4, at, at + 4, at + 1])
	_made["heads"] = _mesh(v, c, uv, uv2, ix)
	return _made["heads"]


static func _mesh(v: PackedVector3Array, c: PackedFloat32Array, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_CUSTOM0] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
