class_name Landscape
extends Node3D
## Everything that is not the player's: terrain, sea, sky, woods, railway, weather light.
## The shape of the land comes from Geo.

const TEXEL := 2.0   ## metres per texel of the ground mask
const TIME_PASSES := false   ## day and night. Switched off for now: the light stays as it is at `clock`

var ground_mat: ShaderMaterial
var water_mat: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var grass_mat: ShaderMaterial
var clock := 0.4           ## 0..1 through a visual day
var _noise: FastNoiseLite
var _rotors: Array[Node3D] = []
var _cars := []
var _trees := {}           ## 10 m square -> [[MultiMesh, index, position]]
var _wear: Image
var _wear_tex: ImageTexture
var _grass: MultiMeshInstance3D
var _woods: Array[GeometryInstance3D] = []
var _sky_key := Vector2(-1, -1)  ## last clock and drift given to the sky shader
var _drift := 0.0


func _ready() -> void:
	Models.setup()
	_noise = Geo.noise()
	_build_sky()
	_build_terrain()
	_build_water()
	_build_lines()
	_build_nature()
	_build_grass()
	_build_extras()
	_build_traffic()
	Settings.changed.connect(_apply_quality)
	_apply_quality()
	_light(0.0)


func _apply_quality() -> void:
	var q: int = Settings.v.quality
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q > 1 else DirectionalLight3D.SHADOW_ORTHOGONAL
	RenderingServer.directional_shadow_atlas_set_size(4096 if q > 1 else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q > 1 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	env.glow_enabled = q > 1
	# with the effects of High the engine grades the whole picture at once, which comes out paler
	env.tonemap_exposure = 1.4 if q > 1 else 1.45
	env.tonemap_agx_contrast = 1.5 if q > 1 else 1.35
	env.ssao_enabled = q > 1
	_grass.visible = q > 0
	_grass.multimesh.visible_instance_count = -1 if q > 1 else 3000
	for w in _woods:
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_sky() -> void:
	sky_mat = Models.shader("sky", ["noise"])
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.45
	env.tonemap_agx_contrast = 1.35
	env.fog_enabled = true
	env.fog_density = 0.00062
	env.fog_aerial_perspective = 0.35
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
	add_child(sun)


func set_shadow_reach(camera_distance: float, least := 110.0) -> void:
	sun.directional_shadow_max_distance = clampf(camera_distance * 2.6, least, 620.0)


## Mesh over the land or the sea. Columns follow the coast, so the shore is a smooth curve. UV.x = distance to the water.
func _sheet(cols: Array, rows: Array, level: Callable) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for z: float in rows:
		var shift := Geo.coast_x(z) - 205.0
		for c: float in cols:
			var x := c + shift * smoothstep(-240.0, 205.0, c)
			v.append(Vector3(x, level.call(x, z), z))
			uv.append(Vector2(Geo.shore(Vector2(x, z)), 0))
	var n := cols.size()
	for j in rows.size() - 1:
		for i in n - 1:
			var a := j * n + i
			ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	for j in rows.size():
		for i in n:
			var w := v[j * n + maxi(i - 1, 0)]
			var e := v[j * n + mini(i + 1, n - 1)]
			var u := v[maxi(j - 1, 0) * n + i]
			var d := v[mini(j + 1, rows.size() - 1) * n + i]
			nrm[j * n + i] = (d - u).cross(e - w).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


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


func _build_terrain() -> void:
	var cols := _axis(-2300, 150, -Geo.HX, 150, 37.5, 12.0, 1.09, 110.0)
	for c: float in [170, 184, 191, 196, 200, 203, 206, 209, 213, 219, 228, 245]:
		cols.append(c)
	var rows := _axis(-2300, 2100, -Geo.HZ, Geo.HZ, 14.0, 12.0, 1.075, 100.0)
	ground_mat = Models.shader("ground", ["land_c", "land_n", "noise"])
	_wear = Image.create(int(Geo.HX * 2 / TEXEL), int(Geo.HZ * 2 / TEXEL), false, Image.FORMAT_RG8)
	_wear_tex = ImageTexture.create_from_image(_wear)
	ground_mat.set_shader_parameter("wear_tex", _wear_tex)
	var mi := MeshInstance3D.new()
	mi.mesh = _sheet(cols, rows, Geo.height)
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_water() -> void:
	water_mat = Models.shader("water", ["water", "noise"])
	var cols := [190, 197, 202, 206, 210, 215, 222, 232, 250, 280, 330, 420, 600, 1000, 1800, 3400]
	var rows := _axis(-3000, 3000, -Geo.HZ, Geo.HZ, 14.0, 14.0, 1.1, 260.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _sheet(cols, rows, func(_x: float, _z: float) -> float: return Geo.WATER)
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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


func _flat(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_lines() -> void:
	# railway: ballast bed, rails with a rusty foot and a polished head, sleepers
	var rail := PackedVector2Array()
	var end := Geo.rail_end()
	var x := -1400.0
	while x < end:
		rail.append(Vector2(x, Geo.rail_z(x)))
		x += 6.0 if x > -520.0 else 14.0
	rail.append(Vector2(end, Geo.rail_z(end)))
	var bed := Ribbon.new()
	bed.profile(rail, [Vector2(-3.3, 0.0), Vector2(-1.75, 0.2), Vector2(1.75, 0.2), Vector2(3.3, 0.0)], Color("a69e93"), 3)
	var cross := PackedVector2Array()
	for k in 7:
		var cx := _crossing().x - 6.0 + k * 2.0
		cross.append(Vector2(cx, Geo.rail_z(cx)))
	bed.add(cross, -2.5, 2.5, 0.33, Color("8f8d88"), 4)
	_flat(bed.commit())
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color("4f3d31")
	rust.roughness = 0.9
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("a9a6a0")
	steel.metallic = 0.85
	steel.roughness = 0.35
	for s: float in [-0.72, 0.72]:
		for p: Array in [[0.08, 0.0, 0.33, rust], [0.037, 0.33, 0.45, steel]]:
			var rr := Ribbon.new()
			rr.profile(rail, [Vector2(s - p[0], p[1]), Vector2(s - p[0], p[2]), Vector2(s + p[0], p[2]), Vector2(s + p[0], p[1])], Color.WHITE, 0)
			_flat(rr.commit()).material_override = p[3]
	var xfs := []
	x = -480.0
	while x < end - 0.5:
		var d := Geo.rail_dir(x)
		xfs.append(Transform3D(Basis(Vector3.UP, -d.angle()), Vector3(x, 0.22, Geo.rail_z(x))))
		x += 0.68 * d.x
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.14, 2.5)
	var sleeper := StandardMaterial3D.new()
	sleeper.albedo_color = Color("6f685d")
	sleeper.roughness = 0.95
	bm.material = sleeper
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var ms := MultiMeshInstance3D.new()
	ms.multimesh = mm
	ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ms)
	var buffer := BoxMesh.new()
	buffer.size = Vector3(1, 1.3, 2.6)
	buffer.material = rust
	var b := MeshInstance3D.new()
	b.mesh = buffer
	b.position = Vector3(end, 0.6, Geo.rail_z(end))
	add_child(b)


## Where the railway crosses the highway.
static func _crossing() -> Vector2:
	var p := Vector2(-246, -190)
	for i in 8:
		p = Vector2(Geo.road_x(p.y), Geo.rail_z(p.x))
	return p


static func _xf(p: Vector3, yaw: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)


func _spot_free(p: Vector2, margin: float) -> bool:
	return Geo.road_distance(p) > 8.0 + margin and Geo.rail_distance(p) > 5.0 + margin and Geo.shore(p) > 13.0


func _build_nature() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var near := {"tree_pine": [], "tree_pine2": [], "tree_leaf": [], "tree_leaf2": [], "bush": []}
	var far := {"tree_pine_far": [], "tree_leaf_far": []}
	# woods around the land: dense patches with clearings, thinner towards the plant
	var tries := 0
	var count := 0
	while count < 3600 and tries < 60000:
		tries += 1
		var p := Vector2(r.randf_range(-1150, 560), r.randf_range(-1150, 900))
		var out := maxf(absf(p.x) - Geo.HX, absf(p.y) - Geo.HZ)
		if out < 4.0 or r.randf() < smoothstep(120.0, 1100.0, out) * 0.75 or not _spot_free(p, 4.0):
			continue
		var f := _noise.get_noise_2d(p.x * 1.6 + 500, p.y * 1.6) + 0.5 * _noise.get_noise_2d(p.x * 6.0, p.y * 6.0 + 70)
		if f < 0.0:
			continue
		var h := Geo.height(p.x, p.y)
		if h > 190.0:
			continue
		var leafy := _noise.get_noise_2d(p.x * 2.4, p.y * 2.4 + 900) > h * 0.004
		var t := _xf(Vector3(p.x, h - 0.25, p.y), r.randf() * TAU, r.randf_range(0.8, 1.55))
		if out < 85:
			near[("tree_leaf" if leafy else "tree_pine") + ("2" if r.randf() < 0.4 else "")].append(t)
			if r.randf() < 0.35:
				near.bush.append(_xf(Vector3(p.x + r.randf_range(-4, 4), h - 0.2, p.y + r.randf_range(-4, 4)), r.randf() * TAU, r.randf_range(1.2, 2.4)))
		else:
			far["tree_leaf_far" if leafy else "tree_pine_far"].append(t.scaled_local(Vector3.ONE * 1.2))
		count += 1
	for k: String in near:
		_woods.append(Models.multi(k, near[k], self, false))
	for k: String in far:
		Models.multi(k, far[k], self, false)
	# groves on the building land; they are cleared when something is built there
	var kinds := ["tree_pine", "tree_leaf", "tree_leaf2", "bush", "tree_pine2"]
	var lists := {}
	for k: String in kinds:
		lists[k] = [[], []]
	var n := 0
	for i in 9000:
		if n > 760:
			break
		var p := Vector2(r.randf_range(-Geo.HX, Geo.HX), r.randf_range(-Geo.HZ, Geo.HZ))
		var f := _noise.get_noise_2d(p.x * 3.1, p.y * 3.1 + 90) + r.randf_range(-0.12, 0.12)
		var rim := smoothstep(70.0, 0.0, minf(Geo.HX - absf(p.x), Geo.HZ - absf(p.y))) * 0.22
		if f + rim < 0.2 or not _spot_free(p, 2.0):
			continue
		n += 1
		var kind := r.randf()
		var k: String = kinds[0] if kind < 0.18 else kinds[1] if kind < 0.42 else kinds[2] if kind < 0.6 else kinds[3] if kind < 0.9 else kinds[4]
		lists[k][0].append(_xf(Vector3(p.x, 0, p.y), r.randf() * TAU, r.randf_range(0.8, 1.7) if k == "bush" else r.randf_range(0.75, 1.3)))
		lists[k][1].append(p)
	for k: String in kinds:
		var mm := Models.multi(k, lists[k][0], self).multimesh
		for i in lists[k][1].size():
			var p: Vector2 = lists[k][1][i]
			var c := Vector2i((p / 10.0).floor())
			if not _trees.has(c):
				_trees[c] = []
			_trees[c].append([mm, i, p])
	# boulders in clusters along the shore and in the shallows
	var rocks := []
	var z := -700.0
	while z < 700.0:
		z += r.randf_range(0.8, 7.0)
		var f := _noise.get_noise_2d(z * 5.0, 40.0)
		if f < 0.05:
			continue
		var x := Geo.coast_x(z) + r.randf_range(-8, 14) * (0.5 + f)
		rocks.append(_xf(Vector3(x, Geo.height(x, z) - 0.1, z), r.randf() * TAU, r.randf_range(0.4, 1.4) * (1.0 + f * 1.6)))
	for i in 70:
		var p := Vector2(r.randf_range(-Geo.HX - 260, Geo.HX - 120), r.randf_range(-460, 460))
		if maxf(absf(p.x) - Geo.HX, absf(p.y) - Geo.HZ) > 3.0 and _spot_free(p, 3.0):
			rocks.append(_xf(Vector3(p.x, Geo.height(p.x, p.y) - 0.3, p.y), r.randf() * TAU, r.randf_range(0.6, 2.4)))
	Models.multi("rock", rocks, self, false)


## Grass tufts that follow the camera focus, see grass.gdshader.
func _build_grass() -> void:
	grass_mat = Models.shader("grass", ["leaves", "noise"])
	grass_mat.set_shader_parameter("wear_tex", _wear_tex)
	var shore := Image.create(256, 1, false, Image.FORMAT_RF)
	for i in 256:
		shore.set_pixel(i, 0, Color(Geo.coast_x((i + 0.5) / 256.0 * Geo.HZ * 2.0 - Geo.HZ), 0, 0))
	grass_mat.set_shader_parameter("coast_tex", ImageTexture.create_from_image(shore))
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var xfs := []
	for i in 5200:
		xfs.append(_xf(Vector3(r.randf_range(-45, 45), 0, r.randf_range(-45, 45)), r.randf() * TAU, r.randf_range(0.55, 1.15)))
	_grass = Models.multi("grass_tuft", xfs, self, false)
	_grass.material_override = grass_mat
	_grass.custom_aabb = AABB(Vector3(-400, -2, -400), Vector3(800, 6, 800))


## Called by the world every frame: where the camera looks and from how far.
func set_focus(at: Vector3, distance: float) -> void:
	_grass.visible = Settings.v.quality > 0 and distance < 130.0
	if _grass.visible:
		grass_mat.set_shader_parameter("focus", Vector2(at.x, at.z))
		grass_mat.set_shader_parameter("span", 56.0 if distance < 48.0 else 90.0)


## Removes the trees for which the test returns true.
func clear_trees(box: Rect2, test: Callable) -> void:
	var a := Vector2i((box.position / 10.0).floor())
	var b := Vector2i((box.end / 10.0).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var list: Array = _trees.get(Vector2i(x, y), [])
			for i in range(list.size() - 1, -1, -1):
				if test.call(list[i][2]):
					list[i][0].set_instance_transform(list[i][1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0)))
					list.remove_at(i)


func clear_building(b: Building) -> void:
	clear_trees(Geo.bounds(b.poly(), 5.0), func(p: Vector2) -> bool: return b.distance(p) < 3.5)


func clear_line(pts: PackedVector2Array, width: float) -> void:
	clear_trees(Geo.bounds(pts, width), func(p: Vector2) -> bool: return Geo.distance_to_line(p, pts) < width)


func clear_poly(poly: PackedVector2Array) -> void:
	clear_trees(Geo.bounds(poly), func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, poly))


func _build_extras() -> void:
	for p: Vector2 in [Vector2(-700, -520), Vector2(-560, -690), Vector2(-820, -330), Vector2(-420, -800)]:
		var t := Models.make("wind_turbine")
		t.position = Vector3(p.x, Geo.height(p.x, p.y) - 1.0, p.y)
		t.rotation.y = 0.5
		t.scale = Vector3.ONE * 2.4
		add_child(t)
		_rotors.append(t.find_child("rotor"))


func _build_traffic() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var cols := ["#b9bec2", "#8c2f28", "#30465f", "#e6e4dc", "#2d3033", "#5a6f5d"]
	for i in 9:
		var truck := i % 3 == 0
		var n := Models.make("supply_truck" if truck else "car", "" if truck else cols[i % cols.size()])
		var dir := 1.0 if i % 2 == 0 else -1.0
		add_child(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cars.append({"n": n, "z": r.randf_range(-600, 600), "dir": dir, "v": r.randf_range(13, 19)})


func _process(dt: float) -> void:
	for t in _rotors:
		t.rotate_object_local(Vector3.FORWARD, dt * 0.7)
	for c: Dictionary in _cars:
		c.z += c.dir * c.v * dt
		if absf(c.z) > 620:
			c.z = -signf(c.z) * 620.0
		var ahead := Vector2(Geo.road_x(c.z + 3.0) - Geo.road_x(c.z - 3.0), 6.0).normalized() * float(c.dir)
		c.n.position = Vector3(Geo.road_x(c.z) - ahead.y * 1.95, 0.05, c.z + ahead.x * 1.95)
		c.n.rotation.y = atan2(-ahead.x, -ahead.y)
	_light(dt)


func _light(dt: float) -> void:
	if not TIME_PASSES:
		pass
	elif Settings.v.day_night:
		clock = fmod(clock + dt / 600.0, 1.0)
	else:
		clock = move_toward(clock, 0.4, dt * 0.2)
	# day runs 0.22..0.82, night is shorter than day on purpose
	var t := inverse_lerp(0.22, 0.82, clock)
	var day := clampf(sin(clampf(t, 0.0, 1.0) * PI) * 2.6, 0.0, 1.0) if t > 0.0 and t < 1.0 else 0.0
	var low := 1.0 - clampf(sin(clampf(t, 0, 1) * PI) * 1.7, 0.0, 1.0)
	if day > 0.0:
		sun.rotation = Vector3(-lerpf(0.2, 0.98, sin(t * PI)), lerpf(1.9, -0.9, t) + 0.35, 0)
		sun.light_color = Color(1.0, 0.95, 0.87).lerp(Color(1.0, 0.62, 0.36), low)
		sun.light_energy = 2.9 * day
	else:
		sun.rotation = Vector3(-0.9, 0.6, 0)
		sun.light_color = Color(0.55, 0.68, 1.0)
		sun.light_energy = 0.0
	if day <= 0.15:
		sun.light_energy = maxf(sun.light_energy, 0.95 * clampf((0.15 - day) * 9, 0, 1))
		if day <= 0.0:
			sun.light_color = Color(0.55, 0.68, 1.0)
	env.ambient_light_color = Color(0.34, 0.44, 0.72).lerp(Color(0.74, 0.8, 0.9), day)
	env.ambient_light_energy = lerpf(2.6, 0.95, day)
	var hz := Color(0.055, 0.08, 0.15).lerp(Color(0.62, 0.72, 0.82), day).lerp(Color(0.93, 0.58, 0.36), low * day * 0.75)
	var top := Color(0.014, 0.025, 0.065).lerp(Color(0.13, 0.29, 0.56), day)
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
	env.fog_light_energy = 0.85
	water_mat.set_shader_parameter("light", lerpf(0.1, 1.0, day))
	water_mat.set_shader_parameter("sky_low", hz)
	water_mat.set_shader_parameter("sky_high", top)
	Models.glass.set_shader_parameter("night", 1.0 - clampf(day * 1.6, 0, 1))


func _stamp(poly: PackedVector2Array, value: float, channel: int) -> void:
	var r := Geo.bounds(poly)
	var o := Vector2(Geo.HX, Geo.HZ)
	var a := Vector2i(((r.position + o) / TEXEL).floor()).clamp(Vector2i.ZERO, _wear.get_size() - Vector2i.ONE)
	var b := Vector2i(((r.end + o) / TEXEL).ceil()).clamp(Vector2i.ZERO, _wear.get_size() - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) * TEXEL - o, poly):
				var c := _wear.get_pixel(x, y)
				c[channel] = maxf(c[channel], value)
				_wear.set_pixel(x, y, c)


func _stamp_line(pts: PackedVector2Array, width: float, value: float) -> void:
	var o := Vector2(Geo.HX, Geo.HZ)
	var k := ceili(width / TEXEL)
	for p in Geo.resample(pts, 2.5):
		var c := Vector2i((p + o) / TEXEL)
		for y in range(c.y - k, c.y + k + 1):
			for x in range(c.x - k, c.x + k + 1):
				if x < 0 or y < 0 or x >= _wear.get_width() or y >= _wear.get_height():
					continue
				var v := value * (1.0 - smoothstep(width * 0.5, width, (Vector2(x + 0.5, y + 0.5) * TEXEL - o).distance_to(p)))
				var q := _wear.get_pixel(x, y)
				if v > q.r:
					q.r = v
					_wear.set_pixel(x, y, q)


func _wear_building(b: Building) -> void:
	if b.def.cat == "range":
		_stamp(b.poly(1.0), 0.45, 0)
		return
	_stamp(b.poly(6.5), 0.3, 0)
	_stamp(b.poly(3.5), 0.62, 0)
	_stamp(b.poly(), 1.0, 0)


## Adds something new to the worn ground: a Building, or the line of a road. Much quicker than update_wear.
func add_wear(what: Array) -> void:
	for x: Variant in what:
		if x is Building:
			_wear_building(x)
		else:
			_stamp_line(x[0], x[1], x[2])
	_wear_tex.update(_wear)


static func road_wear(pts: PackedVector2Array) -> Array:
	return [pts, Geo.ROAD_W + 2.6, 0.7]


## Marks where the ground is worn (red) and where the proving ground is (green).
func update_wear(sim: Sim) -> void:
	_wear.fill(Color.BLACK)
	for b: Building in sim.buildings.values():
		_wear_building(b)
	for r: Dictionary in sim.roads.values():
		_stamp_line(r.pts, Geo.ROAD_W + 2.6, 0.7)
	for y: Dictionary in sim.transport.all_bays():
		_stamp(sim.transport.pad(y), 0.7, 0)
	for z: PackedVector2Array in sim.zones.values():
		_stamp(z, 1.0, 1)
	_wear_tex.update(_wear)
