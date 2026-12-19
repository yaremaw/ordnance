class_name FloraField
extends Node3D
## The trees and bushes: the forest on the land and around it, and the hills far away. What grows where is in FloraRules.
## As with the grass the land is divided into squares. A square near the camera has a MultiMesh for every kind in it, with
## the models of FloraMesh; the shader takes away their leaves with the distance, and then every tree turns into a picture
## of itself, for which bigger squares have one MultiMesh of cards for all kinds together. Nothing is done for a single
## tree while playing, and the nodes for the near squares come from a store.

const SIDE := 64.0        ## metres, of a near square
const FAR := 192.0        ## of one with pictures
const WIDE := 640.0       ## the same far outside the land
const SHADE := 160.0      ## of one with shadows
const STEP := 4.0         ## metres the camera moves before the squares are looked at again
const ROW := 16
const CELL := 4.0
const CANOPY := Rect2(-640, -310, 1760, 1040)   ## land covered by the picture of the canopy
const CANOPY_TEXEL := 4.0

class Square:
	var key: Vector2i
	var bufs := {}        ## kind -> PackedFloat32Array
	var ranks := {}       ## kind -> PackedFloat32Array: which of them a lower setting leaves out
	var box: AABB
	var nodes := {}       ## kind -> MultiMeshInstance3D, only near the camera
	var state := -1       ## what is shown of it
	var kept := {}        ## kind -> MultiMesh, from the first time on

## A tree on the building land, which may have to go.
class Plant:
	var p: Vector2
	var kind: int
	var square: Square
	var i: int
	var far: MultiMesh
	var far_i := -1
	var shade: MultiMesh
	var shade_i := -1

var land: Landscape
var near_mat: ShaderMaterial
var far_mat: ShaderMaterial
var plants := {}                      ## 10 m square -> Array[Plant]
var canopy: Image                     ## how much is above the ground, for the floor of the woods; see CANOPY
var total := 0                        ## planted, without the stands on the hills
var _squares := {}
var _far: Array[MultiMeshInstance3D] = []
var _far_ranks: Array[PackedFloat32Array] = []
var _shades: Array[MultiMeshInstance3D] = []
var _shade_ranks: Array[PackedFloat32Array] = []
var _free: Array[MultiMeshInstance3D] = []
var _q := {}
var _eye := Vector3.INF
var _open := Vector3.ZERO
var _taken := {}                      ## cells of CELL metres with what stands in them
var _list := []                       ## while planting: [kind, transform, tone, position, on the building land, rank]


func _init(l: Landscape) -> void:
	land = l
	name = "Flora"
	near_mat = Models.shader("tree", ["flora", "noise"])
	far_mat = Models.shader("tree_far", ["flora_far", "noise"])
	var sizes := PackedVector2Array()
	for k: Dictionary in FloraRules.KINDS:
		sizes.append(frame(k))
	far_mat.set_shader_parameter("size", sizes)


func _ready() -> void:
	canopy = Image.create(int(CANOPY.size.x / CANOPY_TEXEL), int(CANOPY.size.y / CANOPY_TEXEL), false, Image.FORMAT_R8)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	if not _recall():
		_woods(r)
		_verges(r)
		_isles(r)
		_beyond(r)
		_list.sort_custom(func(a: Array, b: Array) -> bool: return a[5] < b[5])
	_sort(r)
	_remember()
	_taken.clear()
	_list.clear()
	for i in 220:   # so that none is made while playing
		_free.append(_node())


## Half the side of the picture of a kind, and the height of its middle.
static func frame(k: Dictionary) -> Vector2:
	return Vector2(maxf(float(k.h) * 0.5, float(k.crown)) * 1.16, float(k.h) * 0.5)


# ================================================================ planting ==
const MEMORY := "user://forest.bin"
var _known := false       ## planted before, see _recall()


## Planting takes some seconds and always gives the same forest, so it is kept until one of these files changes.
static func _stamp() -> String:
	return "".join(["res://scripts/data/geo.gd", "res://scripts/data/flora_rules.gd", "res://scripts/world/flora_field.gd", "res://scripts/world/landscape.gd"].map(
		func(f: String) -> String: return FileAccess.get_md5(f)))


func _recall() -> bool:
	if not FileAccess.file_exists(MEMORY) or _stamp() == "":
		return false
	var f := FileAccess.open_compressed(MEMORY, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_pascal_string() != _stamp():
		return false
	var d: Variant = f.get_var()
	if not d is Dictionary or not d.has_all(["n", "canopy"]) or d.canopy.size() != canopy.get_data().size():
		return false
	var n: PackedFloat32Array = d.n
	for i in range(0, n.size(), 18):
		var o := Vector3(n[i + 10], n[i + 11], n[i + 12])
		_list.append([int(n[i]), Transform3D(Vector3(n[i + 1], n[i + 2], n[i + 3]), Vector3(n[i + 4], n[i + 5], n[i + 6]), Vector3(n[i + 7], n[i + 8], n[i + 9]), o),
			Color(n[i + 13], n[i + 14], n[i + 15]), Vector2(o.x, o.z), n[i + 16] > 0.5, n[i + 17]])
	canopy = Image.create_from_data(canopy.get_width(), canopy.get_height(), false, Image.FORMAT_R8, d.canopy)
	_known = true
	return true


func _remember() -> void:
	if _known or _stamp() == "":
		return
	var n := PackedFloat32Array()
	for e: Array in _list:
		var t: Transform3D = e[1]
		n.append_array([e[0], t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z,
			t.origin.x, t.origin.y, t.origin.z, e[2].r, e[2].g, e[2].b, 1.0 if e[4] else 0.0, e[5]])
	var f := FileAccess.open_compressed(MEMORY, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f:
		f.store_pascal_string(_stamp())
		f.store_var({"n": n, "canopy": canopy.get_data()})


static func _pick(often: Dictionary, x: float) -> int:
	var all := 0.0
	for v: float in often.values():
		all += v
	x *= all
	for id: String in often:
		x -= often[id]
		if x < 0.0:
			return FloraRules.index(id)
	return 0


## Is there room? Crowns may touch, trunks keep their distance.
func _room(p: Vector2, wide: float) -> bool:
	var c := Vector2i((p / CELL).floor())
	for y in range(c.y - 2, c.y + 3):
		for x in range(c.x - 2, c.x + 3):
			for q: Vector3 in _taken.get(Vector2i(x, y), []):
				if Vector2(q.x, q.y).distance_squared_to(p) < pow((wide + q.z) * 0.62, 2.0):
					return false
	return true


func _add(kind: int, p: Vector2, r: RandomNumberGenerator, inside := false, scale_ := 1.0) -> bool:
	var k: Dictionary = FloraRules.KINDS[kind]
	if not k.get("near", false):
		var foot: float = k.get("foot", k.crown)
		if not _room(p, foot):
			return false
		_taken.get_or_add(Vector2i((p / CELL).floor()), []).append(Vector3(p.x, p.y, foot))
	var s := scale_ * r.randf_range(0.82, 1.2)
	var tall := s * r.randf_range(0.9, 1.12)
	var g := land.ground_at(p)
	var b := Basis.from_euler(Vector3(r.randfn(0, 0.035), r.randf() * TAU, r.randfn(0, 0.035))).scaled_local(Vector3(s, tall, s))
	var tone := Color(r.randf_range(0.82, 1.12), r.randf_range(0.94, 1.06), r.randf_range(0.82, 1.1)) * r.randf_range(0.84, 1.08)
	var turned: float = FloraRules.TURNED.get(k.id, 0.0)
	if turned > 0.0 and r.randf() < turned * (FloraRules.TURNED_PATCH if Geo.noise().get_noise_2d(p.x * 3.7 + 410, p.y * 3.7) > 0.12 else FloraRules.TURNED_ELSE):
		var to: Array = FloraRules.TURNS[k.id]
		var c: Color = FloraRules.AUTUMN[to[r.randi() % to.size()]]
		tone *= Color(c.r / k.tint.r, c.g / k.tint.g, c.b / k.tint.b)
	if k.get("near", false):   # in the shade of the others
		tone *= 0.66
	var sink := 0.05 + 0.5 * Vector2(g.y, g.z).length() * float(k.get("stem", 0.3))   # on a slope the foot goes a little deeper
	_list.append([kind, Transform3D(b, Vector3(p.x, g.x - sink, p.y)), tone, p, inside, 0.0 if inside else r.randf()])
	return true


func _free_spot(p: Vector2, margin: float) -> bool:
	if p.distance_squared_to(Geo.road_point(4.0)) < 400.0 or (p.x > Geo.GATE.x - 4.0 and p.x < Geo.GLADE.x and absf(p.y - Geo.GATE.y + (p.x - Geo.GATE.x) * 0.3) < 15.0):
		return false   # the gate can be seen from the plant
	return Geo.road_distance(p) > Geo.HIGHWAY_W + 1.6 + margin and Geo.shore(p) > 5.0


## How thick the woods are at a place, the same noise as the profile "woods" of the grass.
static func thick(p: Vector2) -> float:
	var noise := Geo.noise()
	return noise.get_noise_2d(p.x * 1.6 + 500, p.y * 1.6) + 0.5 * noise.get_noise_2d(p.x * 6.0, p.y * 6.0 + 70)


## The boreal forest, on the building land and around it: spruce and pine with birches between them, young trees below,
## small clearings, and the big one at the end of the road. What stands on level land can be cleared.
func _woods(r: RandomNumberGenerator) -> void:
	var noise := Geo.noise()
	var all := Geo.LAND.grow(FloraRules.NEAR)
	var y := all.position.y
	while y < all.end.y:
		var x := all.position.x
		while x < all.end.x:
			var p := Vector2(x, y) + Vector2(r.randf(), r.randf()) * FloraRules.STEP * 1.1
			x += FloraRules.STEP
			var open := Geo.glade(p)
			if (open > 0.0 and r.randf() < open * 1.04) or not _free_spot(p, r.randf() * 1.6):
				continue
			var out := Geo.outside(p)
			var ours := out < 0.0 or Geo.rail_distance(p) < 12.0
			var wet := Geo.bog(p)
			if wet > 0.05 and r.randf() < wet * 0.94:   # in a bog: only now and then a stunted pine, a small spruce or a dead tree
				if r.randf() < 0.05:
					_add(FloraRules.index(["young spruce", "dead tree", "pine", "young tree"][r.randi() % 4]), p, r, ours, r.randf_range(0.45, 0.8))
				continue
			var inner := smoothstep(-0.52, -0.26, thick(p))
			if noise.get_noise_2d(p.x * 4.3 + 33, p.y * 4.3) > 0.33:   # a clearing
				inner *= 0.14
			inner *= 1.0 - smoothstep(0.02, 0.3, open)
			var leafy := noise.get_noise_2d(p.x * 2.4, p.y * 2.4 + 900) + r.randf_range(-0.14, 0.14) > 0.17
			if r.randf() < maxf(inner * 0.95, 0.16):
				if inner > 0.6 and r.randf() < inner:
					_add(_pick(FloraRules.CORE_LEAFY if leafy else FloraRules.CORE_DARK, r.randf()), p, r, ours, 1.05)
				else:
					_add(_pick(FloraRules.EDGE_LEAFY if leafy else FloraRules.EDGE_DARK, r.randf()), p, r, ours)
			if inner > 0.25 and out < 40.0 and r.randf() < FloraRules.BELOW:   # what grows below them, seen only from nearby
				_add(FloraRules.index("fern" if r.randf() < 0.75 else "scrub"), p + Vector2(r.randfn(0, 2.4), r.randfn(0, 2.4)), r, ours)
		y += FloraRules.STEP


func _isles(r: RandomNumberGenerator) -> void:
	for k: Array in Geo.ISLES:
		for i in int(k[1] * k[1] * 0.2):
			var p: Vector2 = k[0] + Vector2.from_angle(r.randf() * TAU) * k[1] * sqrt(r.randf()) * 1.2
			if Geo.shore(p) > 6.0:
				_add(_pick(FloraRules.CORE_DARK, r.randf()), p, r, false, 0.95)


## Somewhere around the streets of the old works.
static func _by_site(r: RandomNumberGenerator, near: float, far: float) -> Vector2:
	var i := r.randi_range(0, Geo.site.size() - 2)
	return Geo.site[i].lerp(Geo.site[i + 1], r.randf()) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(near, far)


## Scrub beside the road and around the clearing, in uneven groups.
func _verges(r: RandomNumberGenerator) -> void:
	var noise := Geo.noise()
	for i in 1300:
		var u := r.randf_range(0.0, RoadNet.AWAY + 40.0)
		var d := Geo.road_dir(u)
		var p := Geo.road_point(u) + Vector2(-d.y, d.x) * (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(Geo.HIGHWAY_W + 1.2, Geo.HIGHWAY_W + 5.0)
		if i % 3 == 2:
			p = _by_site(r, 32.0, 58.0)
		if noise.get_noise_2d(p.x * 9.0 + 70, p.y * 9.0) < 0.02 + r.randf() * 0.12 or Geo.road_distance(p) < Geo.HIGHWAY_W + 1.0:
			continue
		var big := r.randf() < 0.14 and _free_spot(p, 0.5)
		_add(FloraRules.index(["young spruce", "hazel", "rowan"][i % 3] if big else "scrub" if r.randf() < 0.6 else "fern"), p, r, true, 0.85)


## The endless forest around: every picture is a group of trees. Further away they stand further apart, and their feet are
## below the painted forest that the ground has become there.
func _beyond(r: RandomNumberGenerator) -> void:
	var noise := Geo.noise()
	for ring: Array in FloraRules.RINGS:
		var step: float = FloraRules.STAND * ring[2]
		var all := Geo.LAND.grow(FloraRules.NEAR + ring[1])
		var y := all.position.y
		while y < all.end.y:
			var x := all.position.x
			while x < all.end.x:
				var p := Vector2(x, y) + Vector2(r.randf(), r.randf()) * step
				x += step
				var out := Geo.outside(p) - FloraRules.NEAR
				if out < ring[0] - 3.0 or out >= ring[1] or Geo.road_distance(p) < 13.0 or Geo.rail_distance(p) < 9.0 or Geo.shore(p) < 9.0:
					continue
				if r.randf() > smoothstep(-0.6, -0.3, thick(p)) or r.randf() < Geo.bog(p) * 0.97:
					continue
				var leafy := noise.get_noise_2d(p.x * 2.4, p.y * 2.4 + 900)
				var id := "leafy stand" if leafy > 0.42 else "mixed stand" if leafy > 0.2 else "spruce stand"
				_add(FloraRules.index(id), p, r, false, r.randf_range(0.9, 1.2) * ring[3])
			y += step


## Puts what was planted into the squares. Trees on the building land come first: a lower setting shows fewer of the
## others, but never hides one of these.
func _sort(r: RandomNumberGenerator) -> void:
	var far := {}
	var shades := {}   # square and shape -> [transforms, ranks, plants]
	for e: Array in _list:
		var k: Dictionary = FloraRules.KINDS[e[0]]
		var t: Transform3D = e[1]
		var p: Vector2 = e[3]
		var tone: Color = e[2]
		var own := r.randf() * 0.99
		var plant: Plant = null
		if e[4]:
			plant = Plant.new()
			plant.p = p
			plant.kind = e[0]
			plants.get_or_add(Vector2i((p / 10.0).floor()), []).append(plant)
		if k.form != "stand":
			total += 1
			var key := Vector2i((p / SIDE).floor())
			var s: Square = _squares.get(key)
			if s == null:
				s = Square.new()
				s.key = key
				s.box = AABB(t.origin, Vector3.ZERO)
				_squares[key] = s
			s.box = s.box.merge(AABB(t.origin - Vector3(5, 1, 5), Vector3(10, float(k.h) * 1.4 + 1.0, 10)))
			if not s.bufs.has(e[0]):
				s.bufs[e[0]] = PackedFloat32Array()
				s.ranks[e[0]] = PackedFloat32Array()
			if plant:
				plant.square = s
				plant.i = s.bufs[e[0]].size() / ROW
			var o := t.origin - Vector3(key.x * SIDE, 0, key.y * SIDE)
			var c: Color = k.tint
			s.bufs[e[0]].append_array(PackedFloat32Array([
				t.basis.x.x, t.basis.y.x, t.basis.z.x, o.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, o.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, o.z,
				c.r * tone.r, c.g * tone.g, c.b * tone.b, own + (1.0 if k.get("near", false) else 0.0)]))
			s.ranks[e[0]].append(e[5])
			if not _known:
				_shade_ground(p, float(k.crown) * t.basis.x.length(), float(k.h))
		if k.get("near", false):
			continue
		var off := Geo.outside(p) > 420.0
		var l: Array = far.get_or_add([off, Vector2i((p / (WIDE if off else FAR)).floor())], [])
		if plant:
			plant.far_i = l.size()
		l.append([t, Color(tone.r, tone.g, tone.b, int(e[0]) + own), e[5], plant])
		if Geo.outside(p) < 30.0:
			var q: Array = shades.get_or_add(Vector3i(0 if k.form == "cone" else 1, floori(p.x / SHADE), floori(p.y / SHADE)), [[], PackedFloat32Array(), []])
			if plant:
				plant.shade_i = q[0].size()
				q[2].append(plant)
			q[0].append(t * _shade_shape(k))
			q[1].append(e[5])
	var quad := _quad()
	for l: Array in far.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = l.size()
		var box := AABB(l[0][0].origin, Vector3.ZERO)
		var ranks := PackedFloat32Array()
		for i in l.size():
			mm.set_instance_transform(i, l[i][0])
			mm.set_instance_color(i, l[i][1])
			ranks.append(l[i][2])
			box = box.merge(AABB(l[i][0].origin - Vector3(16, 2, 16), Vector3(32, 44, 32)))
			if l[i][3]:
				l[i][3].far = mm
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = far_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = box
		add_child(mi)
		_far.append(mi)
		_far_ranks.append(ranks)
	for key: Vector3i in shades:
		var node := _shade_node(key.x == 0, shades[key][0])
		_shades.append(node)
		_shade_ranks.append(shades[key][1])
		for q: Plant in shades[key][2]:
			q.shade = node.multimesh


static func _quad() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(1, 1, 0), Vector3.UP])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ================================================================= shadows ==
## Leaf by leaf shadows would cost more than the trees themselves. They come from simple round bodies inside the crowns.
static func _shade_shape(k: Dictionary) -> Transform3D:
	var h: float = k.h
	var wide: float = float(k.crown) * (0.5 if k.get("thin", false) else 0.8)
	if k.form == "cone":
		var from: float = float(k.low) * 0.7
		return Transform3D(Basis().scaled(Vector3(wide, (h - from) * 0.95, wide)), Vector3(0, (h + from) * 0.5, 0))
	var low: float = float(k.get("low", 0.0)) * 0.8
	return Transform3D(Basis().scaled(Vector3(wide, (h - low) * 0.9, wide)), Vector3(0, (h + low) * 0.49, 0))


func _shade_node(cone: bool, xfs: Array) -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := CylinderMesh.new()
	c.top_radius = 0.04 if cone else 0.07
	c.bottom_radius = 1.0 if cone else 0.08
	c.height = 1.0 if cone else 0.6
	c.radial_segments = 6 if cone else 4
	c.rings = 0
	c.cap_top = false
	c.cap_bottom = cone
	st.append_from(c, 0, Transform3D() if cone else Transform3D(Basis(), Vector3(0, -0.6, 0)))   # or a trunk down to the ground
	if not cone:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.0
		s.radial_segments = 6
		s.rings = 2
		st.append_from(s, 0, Transform3D())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Models.hot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(mi)
	return mi


func _shade_ground(p: Vector2, wide: float, h: float) -> void:
	if h < 1.2:
		return
	var o := (p - CANOPY.position) / CANOPY_TEXEL
	var rad := wide * 1.25 / CANOPY_TEXEL
	for y in range(maxi(0, int(o.y - rad)), mini(canopy.get_height(), int(o.y + rad) + 2)):
		for x in range(maxi(0, int(o.x - rad)), mini(canopy.get_width(), int(o.x + rad) + 2)):
			var v := (1.0 - smoothstep(0.0, rad + 0.6, Vector2(x + 0.5, y + 0.5).distance_to(o))) * 0.75
			canopy.set_pixel(x, y, Color(minf(1.0, canopy.get_pixel(x, y).r + v), 0, 0))


# ================================================================= picture ==
func _node() -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.material_override = near_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func apply_quality() -> void:
	var q: Dictionary = FloraRules.QUALITY[clampi(Settings.v.grass, 0, FloraRules.QUALITY.size() - 1)]
	if q == _q:
		return
	_q = q
	for m: ShaderMaterial in [near_mat, far_mat]:
		m.set_shader_parameter("reach", q.reach)
	near_mat.set_shader_parameter("small", q.small)
	near_mat.set_shader_parameter("wind", q.wind)
	near_mat.set_shader_parameter("wind_end", q.wind_end)
	for i in _far.size():
		_far[i].multimesh.visible_instance_count = _far_ranks[i].bsearch(q.share, false)
	for i in _shades.size():
		_shades[i].multimesh.visible_instance_count = _shade_ranks[i].bsearch(q.share, false)
	for s: Square in _squares.values():
		_hide(s)
	_eye = Vector3.INF


## Called for every picture with the place of the camera. Does something only after it has moved.
func follow(eye: Vector3) -> void:
	if eye.distance_squared_to(_eye) < STEP * STEP or _q.is_empty() or DisplayServer.get_name() == "headless":
		return
	_eye = eye
	var r: Vector4 = _q.reach
	for s: Square in _squares.values():
		var d := eye.distance_to(eye.clamp(s.box.position, s.box.end))
		if d < r.w + STEP:
			_show(s, d)
		elif not s.nodes.is_empty():
			_hide(s)
	for mi in _far:   # nothing but models in the whole square: no need to draw pictures of them
		var b := mi.custom_aabb
		mi.visible = ((eye - b.get_center()).abs() + b.size * 0.5).length() > r.z


func _show(s: Square, d: float) -> void:
	var r: Vector4 = _q.reach
	# the shader has taken the surplus leaves away before the shorter mesh comes
	var level := 0 if d < r.y + STEP else 1 if d < r.z + STEP else 2
	var state := level * 2 + (1 if d > float(_q.small) + STEP else 0)
	if state == s.state:
		return
	s.state = state
	for kind: int in s.bufs:
		var little: bool = FloraRules.KINDS[kind].get("near", false)
		var node: MultiMeshInstance3D = s.nodes.get(kind)
		if little and d > float(_q.small) + STEP:
			if node:
				_give(node)
				s.nodes.erase(kind)
			continue
		var mesh := FloraMesh.mesh(kind, 0 if little else level)
		if node == null:
			node = _free.pop_back() if not _free.is_empty() else _node()
			var mm: MultiMesh = s.kept.get(kind)
			if mm == null:
				mm = MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = mesh
				mm.instance_count = s.bufs[kind].size() / ROW
				mm.buffer = s.bufs[kind]
				s.kept[kind] = mm
			elif mm.mesh != mesh:
				mm.mesh = mesh
			mm.visible_instance_count = s.ranks[kind].bsearch(_q.share, false)
			node.multimesh = mm
			node.position = Vector3(s.key.x * SIDE, 0, s.key.y * SIDE)
			node.custom_aabb = AABB(s.box.position - node.position, s.box.size)
			node.visible = true
			s.nodes[kind] = node
		elif node.multimesh.mesh != mesh:
			node.multimesh.mesh = mesh


func _hide(s: Square) -> void:
	for n: MultiMeshInstance3D in s.nodes.values():
		_give(n)
	s.nodes.clear()
	s.state = -1


func _give(n: MultiMeshInstance3D) -> void:
	n.visible = false
	n.multimesh = null
	_free.append(n)


# ================================================================ clearing ==
const FALLS := 34         ## trees that are seen to fall at once, the others are just gone

var _fall_mat: ShaderMaterial


func _fall(t: Plant, from: Vector2, i: int) -> void:
	if _fall_mat == null:   # they do not step aside for the pointer
		_fall_mat = near_mat.duplicate()
	_fall_mat.set_shader_parameter("open", Vector3.ZERO)
	_fall_mat.set_shader_parameter("reach", Vector4(400, 500, 600, 700))
	var xf := transform_of(t)
	var mi := single(t)
	mi.material_override = _fall_mat
	mi.transform = xf
	add_child(mi)
	var dir := ((t.p - from).normalized() + Vector2.from_angle(randf() * TAU) * 0.5).normalized()
	var axis := Vector3.UP.cross(Geo.v3(dir)).normalized()
	var lean := func(a: float) -> void: mi.basis = Basis(axis, a) * xf.basis
	var tw := mi.create_tween()
	tw.tween_interval(i * 0.035 + randf() * 0.2)
	tw.tween_method(lean, 0.0, 0.12, 0.35).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_method(lean, 0.12, 1.5, 0.95).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(lean, 1.5, 1.43, 0.12)
	tw.tween_method(lean, 1.43, 1.5, 0.12)
	tw.tween_property(mi, "position:y", -2.4, 1.1).set_delay(0.9).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func transform_of(t: Plant) -> Transform3D:
	var b: PackedFloat32Array = t.square.bufs[t.kind]
	var a := t.i * ROW
	return Transform3D(Basis(Vector3(b[a], b[a + 4], b[a + 8]), Vector3(b[a + 1], b[a + 5], b[a + 9]), Vector3(b[a + 2], b[a + 6], b[a + 10])),
		Vector3(b[a + 3] + t.square.key.x * SIDE, b[a + 7], b[a + 11] + t.square.key.y * SIDE))


## One tree for itself, to fall over.
func single(t: Plant) -> MultiMeshInstance3D:
	var b: PackedFloat32Array = t.square.bufs[t.kind]
	var a := t.i * ROW
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = FloraMesh.mesh(t.kind)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	mm.set_instance_color(0, Color(b[a + 12], b[a + 13], b[a + 14], b[a + 15]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = near_mat
	return mi


var _yard_mat: ShaderMaterial

## Trees and bushes on the grounds of a building, at the places that its model names. They stay whole from afar.
func garden(parent: Node3D, spots: Array) -> void:
	if _yard_mat == null:
		_yard_mat = near_mat.duplicate()
		_yard_mat.set_shader_parameter("open", Vector3.ZERO)
		_yard_mat.set_shader_parameter("reach", Vector4(14, 45, 110, 600))
		_yard_mat.set_shader_parameter("small", 160.0)
	var sorted := {}    # kind and modernisation that takes the place -> spots
	for e: Dictionary in spots:
		sorted.get_or_add([FloraRules.index(e.id), e.get("bare", "")], []).append(e)
	for key: Array in sorted:
		var k: Dictionary = FloraRules.KINDS[key[0]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = FloraMesh.mesh(key[0], 1)
		mm.instance_count = sorted[key].size()
		for i in mm.instance_count:
			var e: Dictionary = sorted[key][i]
			var own := fposmod(float(e.p[0]) * 0.737 + float(e.p[2]) * 0.391, 1.0)
			var light := 0.86 + 0.24 * fposmod(own * 7.3, 1.0)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, own * TAU).scaled(Vector3.ONE * float(e.s)), Vector3(e.p[0], e.p[1] - 0.04, e.p[2])))
			mm.set_instance_color(i, Color(k.tint.r * light, k.tint.g * light, k.tint.b * light, own * 0.98 + (1.0 if k.h < 3.0 else 0.0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _yard_mat
		mi.visibility_range_end = 600.0 if k.h > 3.0 else 170.0
		if key[1] != "":
			mi.set_meta("bare", key[1])
		parent.add_child(mi)


## Round the place where the player is building the trees step aside, or nobody would see the ground. radius 0: nowhere.
func open(at: Vector2, radius: float) -> void:
	if _open == Vector3(at.x, at.y, radius) or (radius <= 0.0 and _open.z <= 0.0):
		return
	_open = Vector3(at.x, at.y, radius)
	near_mat.set_shader_parameter("open", _open)
	far_mat.set_shader_parameter("open", _open)


## Takes a tree out of the land, with its shadow and its picture.
func take(t: Plant) -> void:
	plants[Vector2i((t.p / 10.0).floor())].erase(t)
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0))
	for i in 12:
		t.square.bufs[t.kind][t.i * ROW + i] = 0.0
	if t.square.kept.has(t.kind):
		t.square.kept[t.kind].set_instance_transform(t.i, none)
	if t.far_i >= 0:
		t.far.set_instance_transform(t.far_i, none)
	if t.shade_i >= 0:
		t.shade.set_instance_transform(t.shade_i, none)


## Removes the trees for which the test returns true.
## falling: some of them are seen to fall, away from the middle of the box.
func clear(box: Rect2, test: Callable, falling := false) -> void:
	var shown := 0
	var a := Vector2i((box.position / 10.0).floor())
	var b := Vector2i((box.end / 10.0).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for t: Plant in plants.get(Vector2i(x, y), []).duplicate():
				if test.call(t.p):
					if falling and shown < FALLS and FloraRules.KINDS[t.kind].h > 2.5 and _eye.distance_to(Geo.v3(t.p)) < 420.0:
						_fall(t, box.get_center(), shown)
						shown += 1
					take(t)
	if shown > 2:
		Sfx.play("tree_fall", 0.6)


## For GrassDebug and the tests.
func count(cam: Camera3D) -> Dictionary:
	var out := {"squares": 0, "models": 0, "pictures": 0, "nodes": 0}
	var planes := cam.get_frustum()
	for n: Node in get_children():
		var mi := n as MultiMeshInstance3D
		if mi == null or not mi.visible or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		out.nodes += 1
		var b := mi.custom_aabb
		var c := mi.position + b.get_center()
		if planes.any(func(e: Plane) -> bool: return e.distance_to(c) > b.size.length() * 0.5):
			continue
		out.squares += 1
		out["pictures" if mi.material_override == far_mat else "models"] += mi.multimesh.visible_instance_count
	return out
