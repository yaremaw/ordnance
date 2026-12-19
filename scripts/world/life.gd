class_name Life
extends Node3D
## Small things that move in the woods: birds over the trees, leaves and seeds in the air near the camera, and mist on
## the lake. Nothing of it matters for the game, and on Low all of it is off.

const FLOCKS := 3
const BIRDS := 11

var land: Landscape
var _flocks: Array[Dictionary] = []
var _air: CPUParticles3D
var _r := RandomNumberGenerator.new()


func _init(l: Landscape) -> void:
	land = l
	name = "Life"


func _ready() -> void:
	_r.seed = 5
	if DisplayServer.get_name() == "headless":
		return
	_make_birds()
	_make_air()


func follow(eye: Vector3) -> void:
	if _air == null:
		return
	var on: bool = Settings.v.quality > 0
	_air.visible = on and eye.y < 130.0
	_air.emitting = _air.visible
	if _air.visible:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var ahead := -cam.global_basis.z
			_air.global_position = eye + ahead * 40.0
	for f: Dictionary in _flocks:
		f.node.visible = on


func _process(dt: float) -> void:
	for f: Dictionary in _flocks:
		f.yaw += f.turn * dt
		var n: MultiMeshInstance3D = f.node
		n.rotation = Vector3(0, f.yaw, 0)
		n.position += -n.basis.z * dt * f.speed
		n.position.y = f.high + 6.0 * sin(f.yaw * 3.0)
		if Geo.outside(Geo.v2(n.position)) > 260.0:
			_send(f)


# =================================================================== birds ==
## A flock comes in from one side and leaves on the other, in a wide bend.
func _send(f: Dictionary) -> void:
	var a := _r.randf() * TAU
	var all := Geo.LAND.grow(220.0)
	var from := all.get_center() + Vector2.from_angle(a) * 2000.0
	from = from.clamp(all.position, all.end)
	var to := Geo.LAND.position + Geo.LAND.size * Vector2(_r.randf_range(0.2, 0.8), _r.randf_range(0.2, 0.8))
	var d := (to - from).normalized()
	f.high = _r.randf_range(42.0, 78.0)
	f.speed = _r.randf_range(11.0, 15.0)
	f.turn = _r.randf_range(-0.012, 0.012)
	f.yaw = atan2(-d.x, -d.y)
	f.node.position = Geo.v3(from, f.high)


func _make_birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:   # two wings bent in the middle, and half a body each
		for t: Array in [[Vector3(0, 0, -0.16), Vector3(0.42 * s, 0.0, -0.2), Vector3(0, 0, 0.14)], [Vector3(0.42 * s, 0.0, -0.2), Vector3(0.36 * s, 0.0, 0.1), Vector3(0, 0, 0.14)],
				[Vector3(0.42 * s, 0.0, -0.2), Vector3(1.0 * s, 0.0, 0.06), Vector3(0.36 * s, 0.0, 0.1)], [Vector3(0, 0, -0.5), Vector3(0.09 * s, 0, 0), Vector3(0, 0, 0.45)]]:
			for v: Vector3 in t:
				st.add_vertex(v)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
void vertex() {
	float own = COLOR.r * 6.28;
	float beat = sin(TIME * (7.0 + COLOR.g * 2.0) + own) * smoothstep(-0.5, 0.3, sin(TIME * 0.6 + own));   // now and then they glide
	float x = abs(VERTEX.x);
	VERTEX.y += x * (0.12 + beat * 0.5) + max(0.0, x - 0.4) * beat * 0.3;
	VERTEX.x *= 1.0 - 0.12 * abs(beat);
}
void fragment() {
	ALBEDO = vec3(0.028, 0.03, 0.034);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	st.set_material(mat)
	var mesh := st.commit()
	for i in FLOCKS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = BIRDS
		for k in BIRDS:   # a loose wedge
			var row := ceilf(k * 0.5)
			var side := 1.0 if k % 2 else -1.0
			mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 1.25), Vector3(side * row * 2.3 + _r.randfn(0, 0.5), _r.randfn(0, 0.5), row * 2.1 + _r.randfn(0, 0.6))))
			mm.set_instance_color(k, Color(_r.randf(), _r.randf(), 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-20, -5, -5), Vector3(40, 10, 30))
		add_child(mi)
		var f := {"node": mi, "yaw": 0.0, "turn": 0.0, "speed": 12.0, "high": 60.0}
		_send(f)
		mi.position += -Basis(Vector3.UP, f.yaw).z * _r.randf_range(100.0, 900.0)
		_flocks.append(f)


# ===================================================================== air ==
## Leaves, needles and seeds that the wind carries past.
func _make_air() -> void:
	var p := CPUParticles3D.new()
	var st := SurfaceTool.new()   # a leaf with a fold in the middle
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(-0.055, 0, 0), Vector3(-0.01, 0.012, 0.028), Vector3(0.06, 0, 0), Vector3(-0.055, 0, 0), Vector3(0.06, 0, 0), Vector3(-0.01, 0.012, -0.028)]:
		st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	st.set_material(m)
	p.mesh = st.commit()
	p.amount = 60
	p.lifetime = 9.0
	p.preprocess = 8.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(26, 12, 26)
	p.direction = Vector3(1, -0.1, 0.4)
	p.spread = 40
	p.gravity = Vector3(0.05, -0.12, 0.02)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.7
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color("c9a03e"))
	g.set_color(1, Color("ddd8c4"))
	g.add_point(0.35, Color("a9702c"))
	g.add_point(0.6, Color("8f9550"))
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_air = p
