class_name Effects
extends Node3D
## Bullets, shells and everything they leave behind: flashes, tracers, dust, sparks, holes, craters, cartridge cases.
## Emitters are made once and used again, so a long burst does not stutter.

signal hit(target: Node, at: Vector3, bullet: Dictionary)
signal burst(at: Vector3, power: float)

const TRACERS := 40
const CASES := 60
const HOLES := 90
const CRATERS := 24
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0))

var shake := Callable()     ## (amount, where)
var ears := Vector3.ZERO    ## where the player is, for loudness
var roads: RoadView         ## they lie higher than the land
var flat := false           ## a level map at height 0 instead of the land around the factory
var _pools := {}
var _bullets := []
var _bombs := []
var _cases := []
var _case_at := 0
var _hole_at := 0
var _crater_at := 0
var _mm_tracer: MultiMesh
var _mm_case: MultiMesh
var _mm_hole: MultiMesh
var _mm_crater: MultiMesh
var _flashes: Array[MeshInstance3D] = []
var _light: OmniLight3D


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 1.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(1.0, 0.74, 0.36)
	box.material = glow
	_mm_tracer = _many(box, TRACERS)
	var case_ := CylinderMesh.new()
	case_.top_radius = 0.008
	case_.bottom_radius = 0.009
	case_.height = 0.05
	case_.radial_segments = 6
	case_.rings = 0
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("b8944c")
	brass.metallic = 0.6
	brass.roughness = 0.35
	case_.material = brass
	_mm_case = _many(case_, CASES)
	_mm_hole = _many(_decal(Color(0.07, 0.06, 0.05, 0.85)), HOLES)
	_mm_crater = _many(_decal(Color(0.1, 0.085, 0.065, 0.92)), CRATERS)
	for i in 4:
		var s := MeshInstance3D.new()
		s.mesh = _flame_mesh()
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		s.set_meta("t", 0.0)
		add_child(s)
		_flashes.append(s)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.4)
	_light.omni_range = 16
	_light.visible = false
	add_child(_light)
	var earth := [Color(0.4, 0.33, 0.25, 0.9), Color(0.47, 0.4, 0.32, 0.5), Color(0.52, 0.47, 0.4, 0.0)]
	_pool("dirt", 7, 9, 0.75, 0.55, earth, {"v": [1.5, 4.6], "spread": 22, "g": -6.0})
	_pool("stone", 5, 8, 0.9, 0.5, [Color(0.68, 0.66, 0.62, 0.7), Color(0.7, 0.68, 0.65, 0.35), Color(0.75, 0.74, 0.7, 0.0)], {"v": [0.8, 3.0], "spread": 40, "g": -1.5})
	_pool("spark", 6, 12, 0.3, 0.075, [Color(1, 0.95, 0.75, 1), Color(1, 0.6, 0.2, 1), Color(0.8, 0.2, 0.0, 0)], {"v": [3.0, 9.0], "spread": 55, "g": -9.0, "add": true})
	_pool("splash", 4, 12, 0.7, 0.5, [Color(0.85, 0.92, 1, 0.8), Color(0.85, 0.92, 1, 0.4), Color(0.9, 0.95, 1, 0)], {"v": [2.5, 5.5], "spread": 14, "g": -11.0})
	_pool("puff", 5, 5, 0.5, 0.45, [Color(0.75, 0.74, 0.72, 0.4), Color(0.8, 0.8, 0.8, 0.0)], {"v": [1.0, 4.0], "spread": 10, "g": 0.4, "damp": 6.0})
	_pool("step", 5, 4, 0.6, 0.4, [Color(0.55, 0.49, 0.4, 0.32), Color(0.6, 0.55, 0.47, 0.0)], {"v": [0.3, 0.9], "spread": 60, "g": 0.2})


func _floor(x: float, z: float) -> float:
	if flat:
		return 0.0
	return maxf(Geo.surface(Vector2(x, z)), roads.lift(Vector2(x, z)) if roads else 0.0)


func _decal(col: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Fx.puff_texture(false)
	m.albedo_color = col
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.render_priority = 1
	q.material = m
	return q


func _many(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, HIDDEN)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 200, 1000))
	add_child(mi)
	return mm


func _pool(id: String, count: int, amount: int, life: float, size: float, cols: Array, o: Dictionary) -> void:
	_pools[id] = {"i": 0, "n": []}
	for i in count:
		var p := Fx.particles(amount, life, size, cols, o.get("add", false))
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.92
		p.local_coords = false
		p.spread = o.spread
		p.gravity = Vector3(0.3, o.g, 0.0)
		p.initial_velocity_min = o.v[0]
		p.initial_velocity_max = o.v[1]
		p.damping_min = o.get("damp", 0.0)
		p.damping_max = o.get("damp", 0.0) * 1.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.3
		add_child(p)
		_pools[id].n.append(p)


func puff(id: String, at: Vector3, dir := Vector3.UP, size := 1.0) -> void:
	var q: Dictionary = _pools[id]
	var p: CPUParticles3D = q.n[q.i]
	q.i = (q.i + 1) % q.n.size()
	p.position = at
	p.direction = dir
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 1.3 * size
	p.restart()
	p.emitting = true


func sound(id: String, at: Vector3, volume := 1.0, reach := 60.0) -> void:
	var d := at.distance_to(ears)
	var v := volume / (1.0 + d / reach * 2.5 + pow(d / reach, 2.0))
	if v > 0.02:
		Sfx.play(id, v, 0.06)


# ==================================================================== fire ==
## A round leaves a barrel. kind: rifle, auto, cannon, howitzer.
func shoot(from: Vector3, dir: Vector3, kind: String, speed: float, power: float, by: Array, info := {}) -> void:
	_bullets.append({"p": from, "v": dir * speed, "kind": kind, "power": power, "by": by, "t": 0.0, "from": from, "info": info, "tracer": kind != "howitzer"})
	var big := kind in ["cannon", "howitzer"]
	var size := {"rifle": 0.55, "auto": 1.3, "cannon": 4.2, "howitzer": 5.0}[kind] as float
	_flash(from, dir, size)
	if not big:   # a short glow on the ground around the shooter
		_light.position = from + Vector3(0, 0.6, 0)
		_light.omni_range = 7.0
		_light.light_energy = 1.6
		_light.visible = true
	if big:
		_light.position = from + dir * 1.5 + Vector3(0, 1, 0)
		_light.omni_range = 24.0
		_light.light_energy = 7.0
		_light.visible = true
		Fx.gun_smoke(self, from, dir, 1.0 if kind == "cannon" else 1.25)
		var ground := _floor(from.x, from.z)
		Fx.ground_ring(self, Vector3(from.x, ground + 0.15, from.z) + Vector3(dir.x, 0, dir.z) * 1.0, 3.4)
		sound("tank_gun" if kind == "cannon" else "howitzer_gun", from, 1.0, 160.0)
		shake.call(0.75 if kind == "cannon" else 0.9, from)
	else:
		puff("puff", from, dir, 0.7 if kind == "rifle" else 1.6)
		sound("rifle" if kind == "rifle" else "autocannon", from, 0.5 if kind == "rifle" else 0.75, 70.0)
		shake.call(0.1 if kind == "rifle" else 0.2, from)


## Three crossed sheets with a flame, one metre long, pointing to -z.
static func _flame_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var side := Vector3.RIGHT.rotated(Vector3.BACK, k * PI / 3.0) * 0.26
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c)
			st.add_vertex(Vector3(0, 0, -c.x) + side * (c.y * 2.0 - 1.0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load("res://assets/textures/flash.png")
	m.albedo_color = Color(1.0, 0.86, 0.7)
	m.disable_fog = true
	st.set_material(m)
	return st.commit()


func _flash(at: Vector3, dir: Vector3, size: float) -> void:
	var s: MeshInstance3D = _flashes.pop_front()
	_flashes.append(s)
	var l := size * randf_range(0.85, 1.2)
	s.transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.BACK, randf() * TAU) * Basis.from_scale(Vector3(l, l, l)), at)
	s.visible = true
	s.set_meta("t", 0.05 if size < 2.0 else 0.09)


func eject(at: Vector3, v: Vector3, size := 1.0) -> void:
	_cases.append({"i": _case_at, "p": at, "v": v, "r": Vector3(randf(), randf(), randf()) * TAU, "w": Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), "s": size, "n": 0, "t": 0.0})
	_case_at = (_case_at + 1) % CASES


func throw_bomb(from: Vector3, v: Vector3, info := {}) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.115
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3a4228")
	sm.material = mat
	m.mesh = sm
	add_child(m)
	m.position = from
	_bombs.append({"n": m, "p": from, "v": v, "t": 2.6, "info": info, "w": Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))})


# =================================================================== flight ==
func _physics_process(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	for i in range(_bullets.size() - 1, -1, -1):
		var b: Dictionary = _bullets[i]
		b.t += dt
		b.v += Vector3(0, -9.8 * dt, 0)
		var to: Vector3 = b.p + b.v * dt
		var q := PhysicsRayQueryParameters3D.create(b.p, to, 1 | 2 | 8)
		q.exclude = b.by
		var r := space.intersect_ray(q)
		if not r.is_empty():
			_land(b, r.position, r.normal, r.collider)
			_bullets.remove_at(i)
			continue
		var h := _floor(to.x, to.z)
		if to.y < Geo.WATER and h < Geo.WATER:
			var k: float = (b.p.y - Geo.WATER) / maxf(0.01, b.p.y - to.y)
			_splash(b, b.p.lerp(to, clampf(k, 0, 1)))
			_bullets.remove_at(i)
			continue
		if to.y < h:
			_land(b, Vector3(to.x, h, to.z), Vector3.UP, null)
			_bullets.remove_at(i)
			continue
		b.p = to
		if b.t > (2.0 if b.kind != "howitzer" else 20.0):
			_bullets.remove_at(i)
	for i in range(_bombs.size() - 1, -1, -1):
		_roll(_bombs[i], dt, space)
		if _bombs[i].t <= 0.0:
			var b: Dictionary = _bombs[i]
			b.n.queue_free()
			_bombs.remove_at(i)
			explode(b.p, 0.75, null, {"kind": "grenade", "info": b.info, "from": b.p})


func _roll(b: Dictionary, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	b.t -= dt
	b.v += Vector3(0, -9.8 * dt, 0)
	var to: Vector3 = b.p + b.v * dt
	var q := PhysicsRayQueryParameters3D.create(b.p, to, 1 | 2 | 8)
	var r := space.intersect_ray(q)
	var n := Vector3.ZERO
	if not r.is_empty():
		n = r.normal
		to = r.position + n * 0.05
	elif to.y < _floor(to.x, to.z) + 0.05:
		n = Vector3.UP
		to.y = _floor(to.x, to.z) + 0.05
	if n != Vector3.ZERO:
		var out: float = b.v.dot(n)
		if absf(out) > 1.2:
			sound("hit_dirt", to, 0.3)
		b.v = (b.v - n * out) * 0.45 - n * out * 0.24
		b.w *= 0.6
	b.p = to
	b.n.position = to
	b.n.rotation += b.w * dt


func _splash(b: Dictionary, at: Vector3) -> void:
	if b.kind in ["cannon", "howitzer"]:
		Fx.splash(self, at, 1.6)
		sound("blast_small", at, 0.7, 100.0)
	else:
		puff("splash", at)


func _land(b: Dictionary, at: Vector3, n: Vector3, what: Node) -> void:
	b.dist = b.from.distance_to(at)
	var metal := what != null and (what is RigidBody3D or what.has_meta("target") or what.has_meta("steel"))
	var soft := what == null or what.has_meta("ground")
	if b.kind in ["cannon", "howitzer"]:
		if what:
			hit.emit(what, at, b)
		explode(at + n * 0.2, b.power, what, b)
		return
	if b.kind == "auto":
		puff("spark", at, n, 1.5)
		puff("dirt" if soft else "stone", at, n, 1.7)
		sound("blast_small", at, 0.28, 60.0)
	elif metal:
		puff("spark", at, n)
		sound("hit_metal", at, 0.4)
	elif what and what.has_meta("wood"):
		puff("stone", at, n, 0.6)
		sound("hit_dirt", at, 0.35)
	else:
		puff("dirt" if soft else "stone", at, n)
		sound("hit_dirt", at, 0.35)
	if what == null or what is StaticBody3D and not what.has_meta("target"):
		var y := n.normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.FORWARD).normalized()
		var s := (0.14 if soft else 0.1) * (2.4 if b.kind == "auto" else 1.0)
		_mm_hole.set_instance_transform(_hole_at, Transform3D(Basis(x * s, y, x.cross(y) * s), at + n * 0.02))
		_hole_at = (_hole_at + 1) % HOLES
	if what:
		hit.emit(what, at, b)


func explode(at: Vector3, power: float, _what: Node, b: Dictionary) -> void:
	var ground := _floor(at.x, at.z)
	var low := at.y - ground < 1.2
	Fx.blast(self, at, power, low)
	_light.position = at + Vector3(0, 1.5 + power, 0)
	_light.omni_range = 18.0 + 10.0 * power
	_light.light_energy = 8.0
	_light.visible = true
	sound("explosion" if power > 0.5 else "blast_small", at, minf(1.0, 0.55 + power * 0.4), 130.0)
	shake.call(0.45 + 0.35 * power, at)
	if low:
		var s := 2.4 + 2.2 * power
		_mm_crater.set_instance_transform(_crater_at, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, 1, s)), Vector3(at.x, ground + 0.06 + 0.002 * _crater_at, at.z)))
		_crater_at = (_crater_at + 1) % CRATERS
	b.dist = b.from.distance_to(at)
	burst.emit(at, power)
	# push everything loose nearby
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 3.0 + 3.0 * power
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = 2 | 8
	for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var o: Node = r.collider
		if o is RigidBody3D:
			var d: Vector3 = o.global_position + Vector3(0, 1, 0) - at
			var push := minf(power * 16000.0 / maxf(1.5, d.length()), o.mass * 7.0)   # light things do not fly away
			o.apply_impulse(d.normalized() * push, Vector3(0, 0.1, 0) if o.mass < 2000.0 else Vector3(0, 0.5, 0))
		elif o.has_meta("target"):
			hit.emit(o, o.global_position, b)


# ==================================================================== frame ==
func _process(dt: float) -> void:
	var n := 0
	for b: Dictionary in _bullets:
		if n >= TRACERS or not b.tracer or b.t < 0.012:
			continue
		var l := 2.6 if b.kind == "rifle" else 4.5
		var w := 0.7 if b.kind == "rifle" else 2.2
		var z: Vector3 = -b.v.normalized()
		var x := z.cross(Vector3.UP).normalized()
		_mm_tracer.set_instance_transform(n, Transform3D(Basis(x * w, x.cross(-z) * w, z * l), b.p + z * l * 0.5))
		n += 1
	for i in range(n, TRACERS):
		if _mm_tracer.get_instance_transform(i).origin.y < -40.0:
			break
		_mm_tracer.set_instance_transform(i, HIDDEN)
	for i in range(_cases.size() - 1, -1, -1):
		var c: Dictionary = _cases[i]
		c.t += dt
		c.v.y -= 9.8 * dt
		c.p += c.v * dt
		c.r += c.w * dt
		var g := _floor(c.p.x, c.p.z) + 0.015
		if c.p.y < g and c.v.y < 0.0:
			c.p.y = g
			c.v = Vector3(c.v.x * 0.5, -c.v.y * 0.35, c.v.z * 0.5)
			c.w *= 0.5
			c.n += 1
			if c.n == 1:
				sound("casing", c.p, 0.16, 20.0)
		var done: bool = c.n >= 4 or c.t > 3.0
		if done:
			c.r = Vector3(PI * 0.5, c.r.y, 0)
		_mm_case.set_instance_transform(c.i, Transform3D(Basis.from_euler(c.r).scaled(Vector3.ONE * 1.5 * c.s), c.p))
		if done:
			_cases.remove_at(i)
	for s: MeshInstance3D in _flashes:
		if s.visible:
			var left: float = s.get_meta("t") - dt
			s.set_meta("t", left)
			s.visible = left > 0.0
	if _light.visible:
		_light.light_energy -= dt * 38.0
		_light.visible = _light.light_energy > 0.0
