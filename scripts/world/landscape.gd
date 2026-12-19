class_name Landscape
extends Node3D
## Everything that is not the player's: terrain, lake, sky, forest, the old railway, weather light.
## The shape of the land comes from Geo.

const TEXEL := 2.0   ## metres per texel of the ground mask
const EDGE := 6200.0 ## metres of painted ground around the land, until it is lost in the haze
const MORNING := 0.318       ## a low warm sun over the trees
const TIME_PASSES := false   ## day and night. Switched off for now: the light stays as it is at `clock`

var ground_mat: ShaderMaterial
var water_mat: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var grass: GrassField
var flora: FloraField
var clutter: ClutterField
var paved: Array = []      ## polygons between roads and buildings, from RoadView
var keep_off := {}         ## name -> polygon where nothing may grow besides what is built; World.ground_changed() makes it count
var clock := MORNING       ## 0..1 through a visual day
var _noise: FastNoiseLite
var _wear: Image
var _wear_tex: ImageTexture
var _land: Relief              ## the corners of the ground, see ground_at()
var _edge_mat: ShaderMaterial
var _small: Dictionary          ## meshes of the small waters, see _small_waters()
var life: Life
var felling := false           ## trees that have to go fall over; off while a factory is being set up
var _railway := false         ## is there a track on the old bed
var _sky_key := Vector2(-1, -1)  ## last clock and drift given to the sky shader
var _drift := 0.0


func _ready() -> void:
	Models.setup()
	_noise = Geo.noise()
	_build_sky()
	_build_terrain()
	_build_water()
	_build_nature()
	grass = GrassField.new(self)
	add_child(grass)
	Settings.changed.connect(_apply_quality)
	_apply_quality()
	_light(0.0)


const EXPOSURE := 1.45
const ROOM := 0.4        ## part of the light that the plain picture keeps, so that bright places are not cut off

## The tone curve. later: the world is drawn plain and Screen3D lays the curve over the finished picture, from a table
## that tests/scenarios/grade.gd writes. Worked out for every surface that is painted it takes 3 ms on Intel graphics.
static func tone(e: Environment, later: bool) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR if later else Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = EXPOSURE * (ROOM if later else 1.0)
	e.tonemap_agx_contrast = 1.2
	e.set_meta("plain", later)


func _apply_quality() -> void:
	var q: int = Settings.v.quality
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q > 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
	RenderingServer.directional_shadow_atlas_set_size(4096 if q > 1 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q > 1 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	env.glow_enabled = q > 1
	# with the effects of High the engine grades the whole picture at once, which comes out paler
	tone(env, q < 2)
	if q > 1:
		env.tonemap_exposure = 1.4
		env.tonemap_agx_contrast = 1.35
	env.ssao_enabled = q > 1
	grass.apply_quality()
	flora.apply_quality()
	clutter.apply_quality()


func _build_sky() -> void:
	sky_mat = Models.shader("sky", ["noise"])
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH   # clear nearby, and the horizon melts into the sky
	env.fog_density = 1.0
	env.fog_depth_begin = 50.0
	env.fog_depth_end = 5200.0
	env.fog_aerial_perspective = 0.0   # reads the sky for every pixel: 3 ms
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.glow_intensity = 0.45
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.directional_shadow_max_distance = 330
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.55
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.0
	sun.shadow_opacity = 1.0   # the sky light fills the shade, not a see-through shadow
	add_child(sun)


func set_shadow_reach(camera_distance: float, least := 110.0) -> void:
	sun.directional_shadow_max_distance = clampf(camera_distance * 2.1, least, 560.0)


## A net of points over the land and far beyond it.
class Relief:
	var cols: PackedFloat32Array
	var rows: PackedFloat32Array
	var tops := PackedFloat32Array()
	var paint := PackedFloat32Array()   ## the same with the painted forest on top

	func _init(c: Array, r: Array) -> void:
		cols = PackedFloat32Array(c)
		rows = PackedFloat32Array(r)

	## UV.x = distance to the water, UV.y = 1 where the forest is only painted. There the ground is lifted to the tops of
	## the trees, so that the woods go on to the horizon without a tree.
	func mesh() -> ArrayMesh:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		var n := cols.size()
		var small := PackedFloat32Array()
		for z in rows:
			for x in cols:
				var y := Geo.height(x, z)
				var wood := smoothstep(520.0, 900.0, Geo.outside(Vector2(x, z)))
				tops.append(y)
				paint.append(y + wood * 13.0)
				v.append(Vector3(x, y + wood * 13.0, z))
				var lake := Geo.lake_shore(Vector2(x, z))
				small.append(Geo.small_shore(Vector2(x, z)))
				uv.append(Vector2(minf(lake, small[-1]), wood))
				small[-1] = minf(small[-1], 99.0) if lake > 40.0 else -99.0   # under the lake: a hole either way
		for j in rows.size() - 1:
			for i in n - 1:
				var a := j * n + i
				if uv[a].x < 40.0 and uv[a + 1].x < 40.0 and uv[a + n].x < 40.0 and uv[a + n + 1].x < 40.0 and maxf(maxf(small[a], small[a + 1]), maxf(small[a + n], small[a + n + 1])) < Landscape.HOLE:
					continue   # the waters have meshes of their own, see rings(), lake_rings() and _small_waters()
				ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
		return Landscape._net(v, uv, ix, n)

	## Height at a point and how it rises along x and z.
	func at(p: Vector2, painted := false) -> Vector3:
		var tops := paint if painted else tops
		var j := clampi(rows.bsearch(p.y, false) - 1, 0, rows.size() - 2)
		var i := clampi(cols.bsearch(p.x, false) - 1, 0, cols.size() - 2)
		var deep := rows[j + 1] - rows[j]
		var wide := cols[i + 1] - cols[i]
		var fz := clampf((p.y - rows[j]) / deep, 0.0, 1.0)
		var fx := clampf((p.x - cols[i]) / wide, 0.0, 1.0)
		var n := cols.size()
		var a := tops[j * n + i]
		var d := tops[(j + 1) * n + i + 1]
		if fx >= fz:   # the two triangles of a field, as in mesh()
			var b := tops[j * n + i + 1]
			return Vector3(a + fx * (b - a) + fz * (d - b), (b - a) / wide, (d - b) / deep)
		var c := tops[(j + 1) * n + i]
		return Vector3(a + fz * (c - a) + fx * (d - c), (d - c) / wide, (c - a) / deep)


## A mesh from rows of n points. round_: the last point of a row is also its first.
static func _net(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array, n: int, round_ := false) -> ArrayMesh:
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	var rows := v.size() / n
	for j in rows:
		for i in n:
			var w := v[j * n + (maxi(i - 1, 0) if not round_ else posmod(i - 1, n - 1))]
			var e := v[j * n + (mini(i + 1, n - 1) if not round_ else (i + 1) % (n - 1))]
			var u := v[maxi(j - 1, 0) * n + i]
			var d := v[mini(j + 1, rows - 1) * n + i]
			var q := (d - u).cross(e - w).normalized()
			nrm[j * n + i] = q if q.y >= 0.0 else -q
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Rings around a piece of water or an island, so that the shore is a smooth curve. radii: metres from the middle for an
## angle, from the inside out. level: the height, INF for that of the land. pool: the ground leaves a hole where the
## banks of the waters before this pool lie, see Geo.shore_before(); -1 for none.
static func rings(middle: Vector2, radii: Callable, steps: int, level := INF, pool := -1) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var by := []
	for i in steps + 1:
		by.append(radii.call(TAU * i / steps))
	var n := steps + 1
	for j in by[0].size():
		for i in n:
			var p := middle + Vector2.from_angle(TAU * i / steps) * maxf(by[i][j], 0.02)
			v.append(Geo.v3(p, Geo.height(p.x, p.y) if level == INF else level))
			uv.append(Vector2(Geo.shore(p), 0))
	_quads(v, ix, n, by[0].size(), steps, pool, [0, n, n + 1, 0, n + 1, 1])
	return _net(v, uv, ix, n, true)


## The triangles of a net of rows of n points, cols of them used each, without those that lie all near the waters
## before the pool, which make their own banks there.
static func _quads(v: PackedVector3Array, ix: PackedInt32Array, n: int, rows: int, cols: int, pool: int, tri: Array) -> void:
	var near := PackedFloat32Array()
	if pool >= 0:
		for q in v:
			near.append(Geo.shore_before(Geo.v2(q), pool))
	for j in rows - 1:
		for i in cols:
			var a: int = j * n + i
			if pool >= 0 and maxf(maxf(near[a], near[a + 1]), maxf(near[a + n], near[a + n + 1])) < HOLE:
				continue
			for k: int in tri:
				ix.append(a + k)


## Positions that get wider apart with the distance from the building land.
static func _axis(lo: float, hi: float, core_lo: float, core_hi: float, core: float, first: float, grow: float, most: float) -> Array:
	var a := []
	var x := core_lo
	while x < core_hi:
		a.append(x)
		x += core
	a.append(core_hi)
	var step := first
	x = core_lo
	while x > lo:
		x -= step
		step = minf(step * grow, most)
		a.append(x)
	step = first
	x = core_hi
	while x < hi:
		x += step
		step = minf(step * grow, most)
		a.append(x)
	a.sort()
	return a


## Bands along the shore of the lake. offs: metres from the water line, from the inside out; above -1 and below 0 parts of the way
## from the middle, -INF the middle itself.
static func lake_rings(offs: Callable, steps: int, level := INF, pool := -1) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var n := steps + 1
	var list: Array = offs.call(0.0)
	var parts: bool = list[0] == -INF
	for o: float in list:
		for i in n:
			var a := TAU * (i % steps) / steps
			var p := Geo.lake_point(a, o) if not parts or o < -1.0 and o != -INF else Geo.lake_part(a, 0.0 if o == -INF else 1.0 + o)
			v.append(Geo.v3(p, Geo.height(p.x, p.y) if level == INF else level))
			uv.append(Vector2(Geo.shore(p), 0))
	_quads(v, ix, n, list.size(), steps, pool, [0, n, n + 1, 0, n + 1, 1])
	return _net(v, uv, ix, n, true)


## Metres from a small water within which the net of the ground has a hole; their own banks reach to BANK. A square
## of the net that is left has one corner at least HOLE away, and so none of it reaches the water.
const HOLE := 30.0
const BANK := 48.0

## Meshes of all small lakes, pools of the bogs and rivers, one of each kind so that they cost three draws:
## ground (the banks and the bed), open (deep water) and edge (the shallow rim that fades over the stones).
static func _small_waters() -> Dictionary:
	var ground := []
	var open := []
	var edge := []
	var banks := [-9.0, -6.0, -3.5, -1.5, 0.0, 1.5, 3.5, 6.5, 10.0, 15.0, 22.0, 30.0, 39.0, BANK]
	for pool in Geo.pools.size():
		var k: Array = Geo.pools[pool]
		var r: float = k[1]
		var steps := clampi(int(TAU * r / 3.2), 28, 180)
		var by := func(offs: Array) -> Callable:
			return func(a: float) -> Array:
				var e := Geo.pool_r(k, a)
				return offs.map(func(o: float) -> float: return 0.0 if o == -INF else maxf(e + o, 0.0))
		ground.append(rings(k[0], by.call([-INF, -r * 0.55] + banks), steps, INF, pool))
		if r > 11.0:
			open.append(rings(k[0], by.call([-INF, -r * 0.5, -7.0]), steps, Geo.WATER))
		edge.append(rings(k[0], by.call(([-7.0] if r > 11.0 else [-INF]) + [-5.0, -3.0, -1.0, 1.0]), steps, Geo.WATER))
	var sides := func(offs: Array) -> Array:   # from the water outwards: the left side from outside in, the middle, the right
		var out := offs.duplicate()
		out.reverse()
		out.append(INF)
		out.append_array(offs)
		return out
	for st: Dictionary in Geo.streams:
		var pts: PackedVector2Array = st.pts
		var last := pts.size() - 1
		var wet := range(pts.size()).filter(func(i: int) -> bool: return Geo.still_shore(pts[i]) > -4.0)
		ground.append(_ribbon(st, 0, last, sides.call(banks)))
		edge.append(_ribbon(st, wet[0], wet[-1], sides.call([-7.0, -5.0, -3.0, -1.0, 1.0]), Geo.WATER))
	return {"ground": _join(ground), "open": _join(open), "edge": _join(edge)}


## A band along a river, from point first to last. cols: across it from the left bank to the right one, metres from the
## water line, positive on land; INF is the middle.
static func _ribbon(st: Dictionary, first: int, last: int, cols: Array, level := INF) -> ArrayMesh:
	var pts: PackedVector2Array = st.pts
	var w: PackedFloat32Array = st.w
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var n := cols.size()
	for i in range(first, last + 1):
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var across := Vector2(d.y, -d.x)   # turned so that the triangles face up, as in the net
		for c in n:
			var o: float = cols[c]
			var p := pts[i] if o == INF else pts[i] + across * (-1.0 if c < n / 2 else 1.0) * maxf(w[i] + o, 0.0)
			v.append(Geo.v3(p, Geo.height(p.x, p.y) if level == INF else level))
			uv.append(Vector2(Geo.shore(p), 0))
	for j in last - first:
		for c in n - 1:
			var a := j * n + c
			ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	return _net(v, uv, ix, n)


## One mesh out of many with the same layout.
static func _join(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for m: ArrayMesh in list:
		var a := m.surface_get_arrays(0)
		var base := v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		nrm.append_array(a[Mesh.ARRAY_NORMAL])
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
		var more: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in more.size():
			more[i] += base
		ix.append_array(more)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _build_terrain() -> void:
	ground_mat = Models.shader("ground", ["land_c", "land_n", "noise"])
	ground_mat.render_priority = 1   # last, so that nothing is painted under houses and trees
	_wear = Image.create(int(Geo.LAND.size.x / TEXEL), int(Geo.LAND.size.y / TEXEL), false, Image.FORMAT_RGBA8)
	_wear_tex = ImageTexture.create_from_image(_wear)
	ground_mat.set_shader_parameter("wear_tex", _wear_tex)
	ground_mat.set_shader_parameter("land", Vector4(Geo.LAND.position.x, Geo.LAND.position.y, Geo.LAND.size.x, Geo.LAND.size.y))
	var bogs := PackedVector3Array()
	for i in 8:
		bogs.append(Vector3(Geo.BOGS[i][0].x, Geo.BOGS[i][0].y, Geo.BOGS[i][1]) if i < Geo.BOGS.size() else Vector3.ZERO)
	ground_mat.set_shader_parameter("bogs", bogs)
	for c: Array in [["lush", GrassRules.LUSH], ["warm", GrassRules.WARM], ["straw", GrassRules.STRAW]]:
		ground_mat.set_shader_parameter(c[0], Vector3(c[1].r, c[1].g, c[1].b))
	var a := Geo.LAND.position
	var b := Geo.LAND.end
	var wet := Geo.lake_bounds(80.0).merge(Geo.small_bounds(60.0))   # the fine net goes on as far as the waters do
	var c := a.min(a + ((wet.position - a) / 20.0).floor() * 20.0)
	var d := b.max(b + ((wet.end - b) / 20.0).ceil() * 20.0)
	_land = Relief.new(_axis(a.x - EDGE, b.x + EDGE, c.x, d.x, 20.0, 22.0, 1.12, 420.0), _axis(a.y - EDGE, b.y + EDGE, c.y, d.y, 20.0, 22.0, 1.12, 420.0))
	Geo.relief = ground_at
	_ground(_land.mesh())
	var bank := [-60.0, -42.0, -28.0, -19.0, -13.0, -8.0, -4.5, -2.0, 1.0, 4.0, 7.0, 10.0, 16.0, 22.0, 32.0, 42.0, 52.0, 62.0]
	_ground(lake_rings(func(_t: float) -> Array: return bank, 900, INF, Geo.pools.size()))
	for k: Array in Geo.ISLES:
		_ground(rings(k[0], func(t: float) -> Array:
			var r := Geo.isle_r(k, t)
			return [0.0, r * 0.35, r * 0.65, r - 9.0, r - 6.0, r - 3.0, r, r + 2.5, r + 5.0, r + 9.0, r + 16.0, r + 26.0], 80))
	_small = _small_waters()
	_ground(_small.ground)


var _grounds: Array[Mesh] = []

func _ground(m: Mesh) -> void:
	_grounds.append(m)
	_flat(m).material_override = ground_mat


## The triangles of the ground in a part of the land, for the physics.
func faces(box: Rect2) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m: Mesh in _grounds:
		var arr := m.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var a := v[ix[i]]
			if box.grow(30.0).has_point(Geo.v2(a)):
				out.append_array([a, v[ix[i + 1]], v[ix[i + 2]]])
	return out


## Height of the painted ground and how it rises along x and z. Safe on any thread.
func ground_at(p: Vector2) -> Vector3:
	if Geo.is_level(p):
		return Vector3.ZERO
	if Geo.shore(p) > 50.0:
		return _land.at(p)
	var h := Geo.height(p.x, p.y)
	return Vector3(h, Geo.height(p.x + 0.5, p.y) - Geo.height(p.x - 0.5, p.y), Geo.height(p.x, p.y + 0.5) - Geo.height(p.x, p.y - 0.5))


## How high road and railway lie at a place: level in their valley, and far outside over the painted forest.
func over(p: Vector2) -> float:
	var out := Geo.outside(p)
	return 0.0 if out < 30.0 else maxf(_land.at(p, true).x, 0.0) * smoothstep(30.0, 80.0, out) + 0.0035 * (out - 30.0)


## Two meshes: the open water, and a strip along the shore that fades out over the stones.
func _build_water() -> void:
	water_mat = Models.shader("water", ["water", "noise"])
	_edge_mat = water_mat.duplicate()
	var sh := Shader.new()
	sh.code = water_mat.shader.code.replace("//EDGE", "ALPHA = max(smoothstep(1.9, 6.5, shore + (a.a - 0.5) * 1.6), reed);")
	_edge_mat.shader = sh
	for m: ShaderMaterial in [water_mat, _edge_mat]:
		m.set_shader_parameter("shore_tex", _shore_picture())
		m.set_shader_parameter("shore_rect", Vector4(_wet.position.x, _wet.position.y, _wet.size.x, _wet.size.y))
	_flat(lake_rings(func(_t: float) -> Array: return [-INF, -0.85, -0.7, -0.55, -0.4, -0.28, -0.18, -0.1, -0.05, -7.0], 450, Geo.WATER)).material_override = water_mat
	_flat(lake_rings(func(_t: float) -> Array: return [-7.0, -5.0, -3.0, -1.0, 1.0], 900, Geo.WATER)).material_override = _edge_mat
	_flat(_small.open).material_override = water_mat
	_flat(_small.edge).material_override = _edge_mat
	_flat(_reeds()).material_override = _reed_mat()


var _wet: Rect2

## How far the next shore is, for the mirrored woods: 0 on land, 1 at 255 m from it.
func _shore_picture() -> ImageTexture:
	if _wet.has_area():
		return water_mat.get_shader_parameter("shore_tex")
	var lake := Geo.lake_bounds(40.0)
	_wet = lake.merge(Geo.small_bounds(10.0))
	var size := Vector2i(_wet.size / 6.0)
	var step := _wet.size / Vector2(size)
	var lo := Vector2i(((lake.position - _wet.position) / step).floor()).max(Vector2i.ZERO)
	var hi := Vector2i(((lake.end - _wet.position) / step).ceil()).min(size - Vector2i.ONE)
	var far := PackedFloat32Array()
	for y in size.y:
		for x in size.x:
			var p := _wet.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * step
			if x < lo.x or x > hi.x or y < lo.y or y > hi.y:
				far.append(maxf(-Geo.small_shore(p, 0.0), 0.0))   # small waters are narrow: their distance is right as it is
				continue
			var s := -Geo.shore(p)
			far.append(clampf(s, 0.0, 7.0) if s < 7.0 else 999.0)
	# over the big lake, from texel to texel, there and back: the real distance, which the sums of Geo only have near the shore
	var w := hi.x - lo.x + 1
	var cells := w * (hi.y - lo.y + 1)
	for turn in 2:
		for n in cells:
			var m := n if turn == 0 else cells - 1 - n
			var x := lo.x + m % w
			var y := lo.y + m / w
			var i := y * size.x + x
			var k := -1 if turn == 0 else 1
			for q: Array in [[k, 0, 6.0], [0, k, 6.0], [k, k, 8.5], [-k, k, 8.5]]:
				var a: int = x + q[0]
				var b: int = y + q[1]
				if a >= 0 and a < size.x and b >= 0 and b < size.y:
					far[i] = minf(far[i], far[b * size.x + a] + float(q[2]))
	var bytes := PackedByteArray()
	bytes.resize(far.size())
	for i in far.size():
		bytes[i] = clampi(roundi(far[i]), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, bytes))


## Reeds from afar: strips along the shore with a picture of stalks. Close by the clumps of GrassField take their place.
func _reeds() -> ArrayMesh:
	const STEPS := 1400
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var noise := Models.noise().get_image()
	if noise.is_compressed():
		noise.decompress()
	var rims := [[func(t: float, off: float) -> Vector2: return Geo.lake_point(TAU * t, off), STEPS, 2.0]]
	for k: Array in Geo.pools:
		rims.append([func(t: float, off: float) -> Vector2: return k[0] + Vector2.from_angle(TAU * t) * maxf(Geo.pool_r(k, TAU * t) + off, 0.5), clampi(int(TAU * k[1] / 1.6), 16, 400), 1.4])
	for st: Dictionary in Geo.streams:
		var pts: PackedVector2Array = st.pts
		var w: PackedFloat32Array = st.w
		var keep := range(pts.size()).filter(func(i: int) -> bool: return Geo.still_shore(pts[i]) > w[i] + 3.0)
		for side: float in [-1.0, 1.0]:
			rims.append([func(t: float, off: float) -> Vector2:
				var i: int = keep[roundi(t * (keep.size() - 1))]
				var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
				return pts[i] + Vector2(d.y, -d.x) * side * maxf(w[i] + off, 0.5), keep.size() - 1, 1.6])
	for rim: Array in rims:
		var at: Callable = rim[0]
		var steps: int = rim[1]
		for k: Array in [[1.2, 0.0], [-1.4, 0.35], [-4.2, -0.3]]:   # metres from the water line, lean
			_reed_strip(at, steps, k, rim[2], noise, v, uv, ix)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## One band of reeds along a shore. at: the place for a part of the way round and the metres from the water line.
static func _reed_strip(at: Callable, steps: int, k: Array, tall: float, noise: Image, v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> void:
	var size := noise.get_size()
	var run := 0.0
	var last := Vector2.INF
	for i in steps + 1:
		var p: Vector2 = at.call(float(i) / steps, k[0])
		var out: Vector2 = (at.call(float(i) / steps, k[0] + 1.0) - p).normalized()
		run += p.distance_to(last) if last.is_finite() else 0.0
		var q := Vector2(p.x * 0.0083 + 0.2, p.y * 0.0083 + 0.6)
		var thick := noise.get_pixel(posmod(int(q.x * size.x), size.x), posmod(int(q.y * size.y), size.y)).g
		var y := maxf(Geo.height(p.x, p.y), Geo.WATER - 0.3)
		var h := tall * smoothstep(0.5, 0.58, thick)
		v.append(Geo.v3(p, y))
		v.append(Geo.v3(p + out * float(k[1]) * h, y + h))
		uv.append(Vector2(run, 1.0))
		uv.append(Vector2(run, 0.0))
		if i > 0 and h > 0.0 and p.distance_to(last) < 40.0:
			var b := v.size() - 4
			ix.append_array([b, b + 1, b + 3, b, b + 3, b + 2])
		last = p


static func _reed_mat() -> ShaderMaterial:
	return Models.shader("reeds", ["noise"])


## Flat quads: [x0, z0, x1, z1, y, colour]. With a land texture: [..., tint (half grey = unchanged), layer, 1 for painted lines]
static func quads(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in list:
		st.set_color((q[5] as Color).srgb_to_linear())
		st.set_uv2(Vector2(q[6], q[7]) if q.size() > 7 else Vector2.ZERO)
		st.set_normal(Vector3.UP)
		var a := Vector3(q[0], q[4], q[1])
		var b := Vector3(q[2], q[4], q[1])
		var c := Vector3(q[2], q[4], q[3])
		var d := Vector3(q[0], q[4], q[3])
		for v: Vector3 in [a, b, c, a, c, d]:
			st.add_vertex(v)
	Models.setup()
	st.set_material(Models.strip if not list.is_empty() and list[0].size() > 7 else Models.vcol)
	return st.commit()


func _flat(mesh: Mesh, to: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


## The old line through the woods is laid again as soon as there is a station, see RailView.
func show_railway() -> void:
	if _railway:
		return
	_railway = true
	var x := Geo.LAND.position.x - FloraRules.NEAR
	while x < Geo.LAND.end.x + FloraRules.NEAR:
		clear_line(PackedVector2Array([Vector2(x, Geo.rail_z(x)), Vector2(x + 20.0, Geo.rail_z(x + 20.0))]), Geo.RAIL_W + 2.8)
		x += 20.0


static func _xf(p: Vector3, yaw: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)


func _build_nature() -> void:
	flora = FloraField.new(self)
	add_child(flora)
	ground_mat.set_shader_parameter("canopy_tex", ImageTexture.create_from_image(flora.canopy))
	ground_mat.set_shader_parameter("canopy_rect", Vector4(FloraField.CANOPY.position.x, FloraField.CANOPY.position.y, FloraField.CANOPY.size.x, FloraField.CANOPY.size.y))
	clutter = ClutterField.new(self)
	add_child(clutter)
	life = Life.new(self)
	add_child(life)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	# boulders in clusters along the shore and in the shallows
	var rocks := []
	for k: Array in [[Geo.LAKE, 1500]] + Geo.ISLES:
		for i in (k[1] if k[1] is int else 44):
			var a := r.randf() * TAU
			var f := _noise.get_noise_2d(a * 260.0, 40.0)
			if k[1] is int and f < 0.02:
				continue
			var off := r.randf_range(-9, 5)
			var p: Vector2 = Geo.lake_point(a, off) if k[1] is int else k[0] + Vector2.from_angle(a) * (Geo.isle_r(k, a) + off)
			rocks.append(_xf(Vector3(p.x, ground_at(p).x - 0.12, p.y), r.randf() * TAU, r.randf_range(0.35, 1.3) * (1.0 + f * 1.4)))
	for i in 420:   # and in the woods around the land
		var p := Geo.LAND.position - Vector2.ONE * 120.0 + (Geo.LAND.size + Vector2.ONE * 240.0) * Vector2(r.randf(), r.randf())
		if Geo.outside(p) > 6.0 and Geo.road_distance(p) > 9.0 and Geo.rail_distance(p) > 6.0 and Geo.shore(p) > 10.0:
			rocks.append(_xf(Vector3(p.x, ground_at(p).x - 0.3, p.y), r.randf() * TAU, r.randf_range(0.5, 2.2)))
	_spread("rock", rocks, 150.0)
	# the gate of the works, across the road where the land of the plant begins
	var gate := Models.make("works_gate")
	var d := Geo.road_dir(7.0)
	gate.position = Geo.v3(Geo.road_point(7.0))
	gate.rotation.y = atan2(d.y, -d.x)
	add_child(gate)


## Many of the same in squares: the ones out of the picture cost nothing, and far squares get by with fewer triangles.
func _spread(id: String, xfs: Array, side: float) -> void:
	var parts := {}
	for q: Transform3D in xfs:
		parts.get_or_add(Vector2i((Geo.v2(q.origin) / side).floor()), []).append(q)
	for l: Array in parts.values():
		Models.multi(id, l, self, false)


## Called by the world every frame with the place of the camera.
func set_focus(eye: Vector3) -> void:
	env.fog_depth_curve = lerpf(0.6, 1.15, smoothstep(15.0, 220.0, eye.y))   # a little mist between the trees, a clear view from above
	life.follow(eye)
	grass.follow(eye)
	flora.follow(eye)
	clutter.follow(eye)


## Removes the trees for which the test returns true.
func clear_trees(box: Rect2, test: Callable) -> void:
	flora.clear(box, test, felling)


func clear_building(b: Building) -> void:
	clear_trees(Geo.bounds(b.poly(), 5.0), func(p: Vector2) -> bool: return b.distance(p) < 3.5)


func clear_line(pts: PackedVector2Array, width: float) -> void:
	clear_trees(Geo.bounds(pts, width), func(p: Vector2) -> bool: return Geo.distance_to_line(p, pts) < width)


func clear_poly(poly: PackedVector2Array) -> void:
	clear_trees(Geo.bounds(poly), func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, poly))


func _process(dt: float) -> void:
	if _wear_job and WorkerThreadPool.is_task_completed(_wear_job.task):
		WorkerThreadPool.wait_for_task_completion(_wear_job.task)
		_use_wear()
		if _wear_again:
			update_wear(_sim)
	_light(dt)


func _light(dt: float) -> void:
	if not TIME_PASSES:
		pass
	elif Settings.v.day_night:
		clock = fmod(clock + dt / 600.0, 1.0)
	else:
		clock = move_toward(clock, MORNING, dt * 0.2)
	# day runs 0.22..0.82, night is shorter than day on purpose
	var t := inverse_lerp(0.22, 0.82, clock)
	var day := clampf(sin(clampf(t, 0.0, 1.0) * PI) * 2.6, 0.0, 1.0) if t > 0.0 and t < 1.0 else 0.0
	var low := 1.0 - clampf(sin(clampf(t, 0, 1) * PI) * 1.7, 0.0, 1.0)
	if day > 0.0:
		sun.rotation = Vector3(-lerpf(0.2, 0.98, sin(t * PI)), lerpf(1.9, -0.9, t) + 0.35, 0)
		sun.light_color = Color(1.0, 0.9, 0.74).lerp(Color(1.0, 0.62, 0.36), low)
		sun.light_energy = 3.3 * day   # the sun carries the picture, the sky only fills the shade (user, 2026-12-17)
	else:
		sun.rotation = Vector3(-0.9, 0.6, 0)
		sun.light_color = Color(0.55, 0.68, 1.0)
		sun.light_energy = 0.0
	if day <= 0.15:
		sun.light_energy = maxf(sun.light_energy, 0.95 * clampf((0.15 - day) * 9, 0, 1))
		if day <= 0.0:
			sun.light_color = Color(0.55, 0.68, 1.0)
	if not sun.shadow_enabled:
		sun.light_energy *= LOW_SUN
		sun.light_color = sun.light_color.lerp(Color(0.9, 0.95, 1.0), 0.6)   # this strong it would turn concrete orange
	env.ambient_light_color = Color(0.34, 0.44, 0.72).lerp(Color(0.62, 0.72, 0.88), day)   # shade is lit by the blue sky
	env.ambient_light_energy = lerpf(2.6, 3.0, day)   # shaded walls kept their colour and grain, not black (user, 2026-12-18)
	var hz := Color(0.055, 0.08, 0.15).lerp(Color(0.67, 0.75, 0.81), day).lerp(Color(0.93, 0.58, 0.36), low * day * 0.75)
	var top := Color(0.014, 0.025, 0.065).lerp(Color(0.16, 0.32, 0.56), day)
	# the sky costs a new set of reflections whenever it changes, so it moves in steps
	_drift += dt * 0.0012
	if absf(clock - _sky_key.x) > 0.0012 or absf(_drift - _sky_key.y) > 0.0012:
		_sky_key = Vector2(clock, _drift)
		sky_mat.set_shader_parameter("top", top)
		sky_mat.set_shader_parameter("low", hz)
		sky_mat.set_shader_parameter("sun_col", sun.light_color)
		sky_mat.set_shader_parameter("sun_dir", sun.global_basis.z)
		sky_mat.set_shader_parameter("day", day)
		sky_mat.set_shader_parameter("drift", _drift)
		sky_mat.set_shader_parameter("cover", 0.45)
	env.fog_light_color = hz
	env.fog_light_energy = 1.0
	for m: ShaderMaterial in [water_mat, _edge_mat]:
		m.set_shader_parameter("light", lerpf(0.1, 1.0, day))
		m.set_shader_parameter("sky_low", hz)
		m.set_shader_parameter("sky_high", top)
	Models.glass.set_shader_parameter("daylight", lerpf(0.1, 1.0, day))
	Models.glass.set_shader_parameter("sky_low", hz)
	Models.glass.set_shader_parameter("sky_high", top)
	Models.glass.set_shader_parameter("night", maxf(0.45, 1.0 - clampf(day * 1.6, 0, 1)))   # under tall trees lamps are always on


# ============================================================= worn ground ==
## The mask is drawn on another thread: it takes a third of a second, and every new loading bay needs a new one.
class WearJob:
	var stamps := []   ## [polygon, strength, channel] or, for a road, [line, half width, strength]
	var img: Image
	var task := -1

	func run() -> void:
		img = Image.create(int(Geo.LAND.size.x / TEXEL), int(Geo.LAND.size.y / TEXEL), false, Image.FORMAT_RGBA8)
		for s: Array in stamps:
			if s[2] is int:
				_area(s[0], s[1], s[2])
			else:
				_line(s[0], s[1], s[2])

	func _area(poly: PackedVector2Array, value: float, channel: int) -> void:
		var r := Geo.bounds(poly)
		var o := -Geo.LAND.position
		var a := Vector2i(((r.position + o) / TEXEL).floor()).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
		var b := Vector2i(((r.end + o) / TEXEL).ceil()).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) * TEXEL - o, poly):
					var c := img.get_pixel(x, y)
					c[channel] = maxf(c[channel], value)
					img.set_pixel(x, y, c)

	func _line(pts: PackedVector2Array, width: float, value: float) -> void:
		var o := -Geo.LAND.position
		var k := ceili(width / TEXEL)
		for p in Geo.resample(pts, 2.5):
			var c := Vector2i((p + o) / TEXEL)
			for y in range(c.y - k, c.y + k + 1):
				for x in range(c.x - k, c.x + k + 1):
					if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
						continue
					var v := value * (1.0 - smoothstep(width * 0.5, width, (Vector2(x + 0.5, y + 0.5) * TEXEL - o).distance_to(p)))
					var q := img.get_pixel(x, y)
					if v > q.r or (v > 0.2 and q.a > 0.0):
						q.r = maxf(q.r, v)
						if v > 0.2:
							q.a = 0.0   # no weeds on a road
						img.set_pixel(x, y, q)


## With shadows the engine adds the sun in a second go to the finished colours, which makes a much brighter picture than
## both at once. Without them the sun has to make up for it, measured with the scenario low_light.
const LOW_SUN := 2.9
var _wear_job: WearJob
var _wear_again := false
var _sim: Sim


## Marks where the ground is worn (red), the proving ground (green), keep_off (blue) and the surroundings of buildings (alpha).
## The first time at once, later it takes some pictures until it shows.
func update_wear(sim: Sim) -> void:
	var first := _sim != sim
	_sim = sim
	if _wear_job:
		if not first:
			_wear_again = true
			return
		WorkerThreadPool.wait_for_task_completion(_wear_job.task)
	_wear_again = false
	_wear_job = WearJob.new()
	var l := _wear_job.stamps
	for b: Building in sim.buildings.values():
		if b.def.cat == "range":
			l.append([b.poly(1.0), 0.45, 0])
			continue
		l.append_array([[b.poly(14.0), 1.0, 3], [b.poly(0.8), 0.4, 0], [b.poly(), 1.0, 0]])   # no worn yard round the house
	for r: Dictionary in sim.roads.values():
		l.append([r.pts.duplicate(), Geo.ROAD_W - 0.2, 0.7])
	for t: Dictionary in sim.rail.tracks.values():   # trodden verges beside the ballast, the meadow comes back slowly
		l.append([t.pts.duplicate(), 5.2, 0.55])
	if sim.count_def("rail_station"):
		for k in 3:
			var reach := sim.trains.rails.reach(k)
			var line := PackedVector2Array()
			var x := maxf(reach.x, Geo.LAND.position.x)
			while x < minf(reach.y, Geo.LAND.end.x):
				line.append(Vector2(x, sim.trains.rails.track_z(k, x)))
				x += 8.0
			if line.size() > 1:
				l.append([line, 5.6, 0.5])
	for n in sim.net.nodes:   # no grass on the corners of junctions
		if n.arms.size() != 2 or n.main.is_empty():
			var rim := PackedVector2Array()
			for c: Dictionary in n.corners:
				rim.append_array(c.run)
			if rim.size() > 2:
				for p: PackedVector2Array in Geometry2D.offset_polygon(rim, 0.2):
					l.append([p, 1.0, 2])
	for pad: PackedVector2Array in paved:
		l.append([pad, 0.7, 0])
		for p: PackedVector2Array in Geometry2D.offset_polygon(pad, 0.5):
			l.append([p, 1.0, 2])
	for z: PackedVector2Array in sim.zones.values():
		l.append([z.duplicate(), 1.0, 1])
	for p: PackedVector2Array in keep_off.values():
		l.append([p.duplicate(), 1.0, 2])
	if first:
		_wear_job.run()
		_use_wear()
	else:
		_wear_job.task = WorkerThreadPool.add_task(_wear_job.run, true, "ground")


func _use_wear() -> void:
	_wear = _wear_job.img
	_wear_job = null
	_wear_tex.update(_wear)
	grass.set_mask(_wear)
	clutter.arrange(_sim)


func _exit_tree() -> void:
	if _wear_job and _wear_job.task >= 0:
		WorkerThreadPool.wait_for_task_completion(_wear_job.task)
		_wear_job = null
