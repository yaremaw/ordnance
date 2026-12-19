class_name Models
extends RefCounted
## Loads the generated GLB models and gives every surface one of a few shared materials.

const TEX := "res://assets/textures/"
## Camouflage colours per specification: [second colour, third colour].
const CAMO := {
	"": [Color("5a4a33"), Color("22251c")],
	"arctic": [Color("aeb6b8"), Color("8d989b")],
	"desert": [Color("8c6f4a"), Color("a89a78")],
}

const PLAIN := "#3d452b"   ## everything is one dull green all over

static var _scenes := {}
static var _meshes := {}
static var _paints := {}
static var _shadows := {}  ## model -> merged mesh used only for its shadow
static var body: ShaderMaterial
static var glass: ShaderMaterial
static var hot: StandardMaterial3D
static var strip: ShaderMaterial
static var vcol: StandardMaterial3D


static func noise() -> Texture2D:
	return load(TEX + "noise.png")


static func shader(name: String, textures: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for t: String in textures:
		m.set_shader_parameter({"noise": "noise_tex", "water": "water_tex"}.get(t, t), load(TEX + t + ".png"))
	return m


static func setup() -> void:
	if body:
		return
	body = shader("body", ["surf_c", "surf_n", "noise"])
	glass = shader("glass", ["noise"])
	strip = shader("strip", ["land_c", "land_n", "noise"])
	hot = StandardMaterial3D.new()
	hot.albedo_color = Color(1.0, 0.45, 0.12)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.36, 0.06)
	hot.emission_energy_multiplier = 1.6
	vcol = StandardMaterial3D.new()
	vcol.vertex_color_use_as_albedo = true
	vcol.roughness = 0.8
	vcol.metallic_specular = 0.25


static func paint(spec: String) -> ShaderMaterial:
	setup()
	if not _paints.has(spec):
		var m: ShaderMaterial = body.duplicate()
		m.set_shader_parameter("tint", Defs.SPECS[spec].paint if Defs.SPECS.has(spec) else Color(spec))
		m.set_shader_parameter("tint_amount", 1.0)
		if CAMO.has(spec):
			m.set_shader_parameter("camo", 1.0)
			m.set_shader_parameter("camo_a", CAMO[spec][0])
			m.set_shader_parameter("camo_b", CAMO[spec][1])
		elif spec != "":
			m.set_shader_parameter("dirt", 0.35)
		_paints[spec] = m
	return _paints[spec]


static func _is_paint(m: Material) -> bool:
	return m == paint("") or m == paint(PLAIN)


static func _material(name: String, id := "") -> Material:
	match name:
		"glass":
			return glass
		"hot":
			return hot
		"paint":
			return paint(PLAIN)
		"baked":
			return _baked(id)
	return body


static var _baked_mats := {}
## Darker than the shader's own 0.66: the plaster office of 2026-12-19 is painted twice as light as the log house.
const BAKED_SHADE := {"site_office": 0.5}

## A model with textures of its own, made from a Tripo model: assets/textures/baked/<model>_c, _n and _rm.
static func _baked(id: String) -> ShaderMaterial:
	if not _baked_mats.has(id):
		var m := shader("baked", ["noise"])
		for k: String in ["c", "n", "rm"]:
			m.set_shader_parameter("baked_" + k, load(TEX + "baked/%s_%s.png" % [id, k]))
		if BAKED_SHADE.has(id):
			m.set_shader_parameter("shade", BAKED_SHADE[id])
		_baked_mats[id] = m
	return _baked_mats[id]


static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		setup()
		var file := "res://assets/models/%s.glb" % id
		if not ResourceLoader.exists(file) and Defs.BUILDINGS.has(id):
			file = "res://assets/models/%s.glb" % Company.role_of(id)
		var ps: PackedScene = load(file)
		var inst := ps.instantiate()
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				mi.mesh.surface_set_material(i, _material(m.resource_name if m else "body", file.get_file().get_basename()))
		inst.free()
		_scenes[id] = ps
	return _scenes[id]


## New instance. spec picks the paint: a specification id or a html colour.
static func make(id: String, spec := "") -> Node3D:
	var n: Node3D = scene(id).instantiate()
	var own := n.find_child("shadow", true, false)   # a model's own shadow caster: only for simple_shadow()
	if own:
		own.visible = false
	if spec != "":
		var pm := paint(spec)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				if _is_paint(mi.mesh.surface_get_material(i)):
					mi.set_surface_override_material(i, pm)
	return n


## First mesh of a model, for MultiMesh use.
static func mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		var n := scene(id).instantiate()
		_meshes[id] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _meshes[id]


static var _coarse := {}

const COARSE := 190.0    ## metres from where buildings go without bolts, rails and thin pipes

## Gives the larger parts of a building a second mesh for far cameras, without what is smaller than a point of the screen there.
static func coarse(n: Node3D) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() == 0 or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not String(mi.name) in ["body", "shell", "inside"]:
			continue
		if not _coarse.has(mi.mesh):
			_coarse[mi.mesh] = _without_trifles(mi.mesh)
		if _coarse[mi.mesh] == null:
			continue
		var far := MeshInstance3D.new()
		far.mesh = _coarse[mi.mesh]
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.custom_aabb = mi.mesh.get_aabb()   # so both change places at the same moment
		far.visibility_range_begin = COARSE
		mi.visibility_range_end = COARSE
		mi.add_child(far)


static func _without_trifles(src: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	var had := 0
	var has_ := 0
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep_ := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			var p := v[ix[t]]
			var q := v[ix[t + 1]]
			var r := v[ix[t + 2]]
			var most := maxf(p.distance_squared_to(q), maxf(q.distance_squared_to(r), r.distance_squared_to(p)))
			if most > 0.25 and (q - p).cross(r - p).length_squared() > 0.0081 * most:   # 50 cm long and 9 cm wide
				keep_.append(ix[t])
				keep_.append(ix[t + 1])
				keep_.append(ix[t + 2])
		had += ix.size()
		has_ += keep_.size()
		if keep_.is_empty():
			continue
		a[Mesh.ARRAY_INDEX] = keep_
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		st.set_material(src.surface_get_material(i))
		st.commit(out)
	return out if has_ < had * 0.85 and out.get_surface_count() > 0 else null


## More than the side of a rail or a thin pipe?
static func _wide(p: Vector3, q: Vector3, r: Vector3) -> bool:
	var most := maxf(p.distance_squared_to(q), maxf(q.distance_squared_to(r), r.distance_squared_to(p)))
	return (q - p).cross(r - p).length_squared() > 0.0256 * most   # 16 cm over its longest edge


## Lets a model cast its shadow through one merged mesh without railings, bolts and other small parts.
## That takes a fifth of the draw calls in the shadow pass, and nobody can tell from the shadow.
## use: which parts take part. Returns the shadow caster.
static func simple_shadow(n: Node3D, id: String, use := Callable()) -> MeshInstance3D:
	if not _shadows.has(id):
		var out := PackedVector3Array()
		var own := n.find_child("shadow", true, false) as MeshInstance3D   # a model may bring its shadow along, all of it counts
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if own and mi != own:
				continue
			if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or (use.is_valid() and not use.call(String(mi.name))):
				continue
			var xf := mi.transform
			var up := mi.get_parent()
			while up != n:
				xf = (up as Node3D).transform * xf
				up = up.get_parent()
			for i in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(i)
				var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for t in range(0, ix.size(), 3):
					var p := v[ix[t]]
					var q := v[ix[t + 1]]
					var r := v[ix[t + 2]]
					if own or maxf(p.distance_squared_to(q), maxf(q.distance_squared_to(r), r.distance_squared_to(p))) > 3.4 and _wide(p, q, r):
						out.append(p)
						out.append(q)
						out.append(r)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = out
		var m := ArrayMesh.new()
		if not out.is_empty():
			var st := SurfaceTool.new()
			st.create_from_arrays(arrays)
			st.index()   # corners that meet are worked out once
			st.commit(m)
			m.surface_set_material(0, hot)
		_shadows[id] = m
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := MeshInstance3D.new()
	s.mesh = _shadows[id]
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	n.add_child(s)
	return s


## Changes the paint of an instance made with another one.
static func repaint(n: Node3D, spec: String) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			if _is_paint(mi.mesh.surface_get_material(i)):
				mi.set_surface_override_material(i, paint(spec) if spec != "" else null)


static var _rolling := {}
static var _roll_shader: Shader

## Lets the wheels and tracks of one vehicle turn. Returns the meshes that take the parameter "roll" (metres driven).
## Only for vehicles that move: the engine has room for about 250 objects with a value of their own.
static func rolling(n: Node3D) -> Array:
	var out := []
	if _roll_shader == null:
		_roll_shader = Shader.new()
		_roll_shader.code = body.shader.code.replace("const float roll = 0.0;", "instance uniform float roll = 0.0;")
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as ShaderMaterial
			if m == null or m.shader != body.shader:
				continue
			if not _rolling.has(m):
				var r: ShaderMaterial = m.duplicate()
				r.shader = _roll_shader
				_rolling[m] = r
			mi.set_surface_override_material(i, _rolling[m])
			if not out.has(mi):
				out.append(mi)
	return out


static var _peek := {}


## A building between the camera and the player gets a round hole around the line of sight. Turned off with on = false.
static func peek(n: Node3D, on: bool) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			if not on:
				mi.set_surface_override_material(i, null)
				continue
			var src := mi.mesh.surface_get_material(i) as ShaderMaterial
			if src == null:
				continue
			if not _peek.has(src):
				var m: ShaderMaterial = src.duplicate()
				var sh := Shader.new()
				var code: String = src.shader.code.replace("//LIMBS", "").replace("//CLIPCODE", "")
				var at := code.find("{", code.find("void fragment()")) + 1
				sh.code = code.substr(0, at) + PEEK_CODE + code.substr(at)
				sh.code = sh.code.replace("void fragment()", "uniform vec3 peek_at;\nvoid fragment()")
				m.shader = sh
				_peek[src] = m
			mi.set_surface_override_material(i, _peek[src])


static func peek_at(p: Vector3) -> void:
	for m: ShaderMaterial in _peek.values():
		m.set_shader_parameter("peek_at", p)


const PEEK_CODE := """
	{
		vec3 pw = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 ax = peek_at - CAMERA_POSITION_WORLD;
		float len = length(ax);
		ax /= len;
		float al = dot(pw - CAMERA_POSITION_WORLD, ax);
		float off = length(pw - CAMERA_POSITION_WORLD - ax * al) / 4.6;
		float dots = fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
		if (pw.y > peek_at.y - 0.4 && al < len + 1.5 && off < 0.82 + 0.18 * dots) discard;
	}
"""
static var _worker: ShaderMaterial

## Walking and working people. Custom data per instance: phase, walking 0..1, working 0..1.
static func crowd(xfs: Array, parent: Node) -> MultiMesh:
	setup()
	if _worker == null:
		_worker = body.duplicate()
		var sh := Shader.new()
		sh.code = body.shader.code.replace("//LIMBS", FileAccess.get_file_as_string("res://shaders/limbs.txt"))
		_worker.shader = sh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh("person")
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _worker
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-400, -2, -400), Vector3(800, 14, 800))
	mi.lod_bias = 0.5
	parent.add_child(mi)
	return mm


static func aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static var keep := false     ## tests without a window want to know what stands where, the renderer does not tell them then


static func multi(id: String, xfs: Array, parent: Node, shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(id)
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if keep:
		mi.set_meta("xfs", xfs.duplicate())
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
