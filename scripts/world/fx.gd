class_name Fx
extends RefCounted
## Particle effects built in code. All are cheap CPU particles with a billowing sprite.

static var _mat := {}


static func puff_texture(add: bool) -> Texture2D:
	return load("res://assets/textures/%s.png" % ("flame" if add else "smoke"))


## still: smoke that stands behind things. Only blasts on the ground are drawn a little nearer than they are.
static func _material(add: bool, still := false) -> StandardMaterial3D:
	var key := int(add) + 2 * int(still)
	if not _mat.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = puff_texture(add)
		m.vertex_color_is_srgb = true
		m.disable_fog = true
		if not still:
			m.use_z_clip_scale = true   # so the ground does not cut the sprites
			m.z_clip_scale = 0.992
		_mat[key] = m
	return _mat[key]


static func particles(amount: int, life: float, size: float, colors: Array, add := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _material(add)
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -14.0
	p.angular_velocity_max = 14.0
	var g := Gradient.new()
	g.set_color(0, colors[0])
	g.set_color(1, colors[-1])
	for i in range(1, colors.size() - 1):
		g.add_point(float(i) / (colors.size() - 1), colors[i])
	p.color_ramp = g
	return p


static func chimney(parent: Node3D, at: Vector3, col := Color(0.82, 0.82, 0.84), size := 3.2) -> CPUParticles3D:
	var p := particles(14, 5.5, size, [Color(col, 0.0), Color(col, 0.42), Color(col, 0.18), Color(col, 0.0)])
	p.mesh.material = _material(false, true)
	p.preprocess = 6.0
	p.direction = Vector3(0.35, 1, 0.1)
	p.spread = 7
	p.gravity = Vector3(0.6, 0.25, 0.15)
	p.initial_velocity_min = 2.4
	p.initial_velocity_max = 3.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	p.position = at
	parent.add_child(p)
	return p


static func _once(parent: Node3D, p: CPUParticles3D, at: Vector3) -> void:
	p.one_shot = true
	p.explosiveness = 0.95
	p.position = at
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.5).timeout.connect(p.queue_free)


static func flash(parent: Node3D, at: Vector3, energy: float, reach: float, time := 0.18) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.4)
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_callback(l.queue_free)


static func boom(parent: Node3D, at: Vector3, s := 1.0, dirt := true) -> void:
	blast(parent, at, s, dirt)
	flash(parent, at + Vector3(0, 2 * s, 0), 7.0, 24.0 * s, 0.3)


static func _grow(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(0.25, lerpf(a, b, 0.65)))
	c.add_point(Vector2(1, b))
	return c


## Explosion: a short fireball, dark smoke that rises and drifts off, earth thrown up in a cone, sparks and a ring of dust.
static func blast(parent: Node3D, at: Vector3, s := 1.0, dirt := true) -> void:
	s = 0.3 + 0.78 * s   # even a small charge throws up a fair amount of dust
	# fire is drawn over the dust, or the first instant would be a dark blob
	var core := particles(5, 0.14, 2.6 * s, [Color(1, 0.97, 0.85, 1), Color(1, 0.8, 0.45, 0.9), Color(1, 0.5, 0.15, 0)], true)
	core.spread = 180
	core.gravity = Vector3.ZERO
	core.initial_velocity_max = 2.0 * s
	core.scale_amount_curve = _grow(0.6, 1.5)
	core.sorting_offset = 40.0
	_once(parent, core, at + Vector3(0, 0.7 * s, 0))
	var ball := particles(16, 0.5, 1.7 * s, [Color(1, 0.75, 0.38, 0.95), Color(0.85, 0.36, 0.1, 0.75), Color(0.22, 0.13, 0.09, 0.4), Color(0.2, 0.18, 0.17, 0)])
	ball.spread = 180
	ball.gravity = Vector3(0, 3, 0)
	ball.initial_velocity_min = 2.0 * s
	ball.initial_velocity_max = 9.0 * s
	ball.damping_min = 12.0
	ball.damping_max = 18.0
	ball.scale_amount_curve = _grow(0.5, 1.3)
	ball.sorting_offset = 20.0
	_once(parent, ball, at + Vector3(0, 0.6 * s, 0))
	var fire := particles(14, 0.38, 2.1 * s, [Color(1, 0.9, 0.65, 0.9), Color(1, 0.55, 0.18, 0.7), Color(0.5, 0.14, 0.02, 0)], true)
	fire.sorting_offset = 30.0
	fire.spread = 180
	fire.gravity = Vector3(0, 2, 0)
	fire.initial_velocity_min = 2.0 * s
	fire.initial_velocity_max = 8.0 * s
	fire.damping_min = 8.0
	fire.damping_max = 14.0
	fire.scale_amount_curve = _grow(0.5, 1.2)
	_once(parent, fire, at + Vector3(0, 0.5 * s, 0))
	var smoke := particles(18, 3.6, 3.4 * s, [Color(0.2, 0.18, 0.16, 0.0), Color(0.24, 0.22, 0.2, 0.62), Color(0.36, 0.34, 0.31, 0.42), Color(0.46, 0.45, 0.44, 0.16), Color(0.5, 0.5, 0.5, 0)])
	smoke.direction = Vector3.UP
	smoke.spread = 42
	smoke.gravity = Vector3(0.8, 0.9, 0.3)
	smoke.initial_velocity_min = 1.2 * s
	smoke.initial_velocity_max = 7.0 * s
	smoke.damping_min = 2.5
	smoke.damping_max = 4.5
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.3
	smoke.scale_amount_curve = _grow(0.35, 1.5)
	_once(parent, smoke, at + Vector3(0, 0.6 * s, 0))
	var hot_ := particles(16, 0.7, 0.13 * s + 0.04, [Color(1, 0.95, 0.75, 1), Color(1, 0.55, 0.15, 1), Color(0.7, 0.15, 0.0, 0)], true)
	hot_.direction = Vector3.UP
	hot_.spread = 80
	hot_.gravity = Vector3(0, -12, 0)
	hot_.initial_velocity_min = 7.0 * s
	hot_.initial_velocity_max = 17.0 * s
	_once(parent, hot_, at)
	if dirt:
		var d := particles(26, 1.5, 1.1 * s, [Color(0.36, 0.29, 0.21, 0.0), Color(0.38, 0.31, 0.23, 0.85), Color(0.42, 0.35, 0.27, 0.6), Color(0.4, 0.34, 0.27, 0)])
		d.direction = Vector3.UP
		d.spread = 24
		d.gravity = Vector3(0, -13, 0)
		d.initial_velocity_min = 4.0 * s
		d.initial_velocity_max = 14.0 * s
		d.scale_amount_min = 0.35
		d.scale_amount_max = 1.2
		d.scale_amount_curve = _grow(0.5, 1.3)
		_once(parent, d, at)
		var clods := particles(14, 1.6, 0.2 * s, [Color(0.2, 0.16, 0.11, 0), Color(0.2, 0.16, 0.11, 1), Color(0.2, 0.16, 0.11, 0)])
		clods.direction = Vector3.UP
		clods.spread = 48
		clods.gravity = Vector3(0, -15, 0)
		clods.initial_velocity_min = 7.0 * s
		clods.initial_velocity_max = 16.0 * s
		_once(parent, clods, at)
		ground_ring(parent, at, 3.2 * s)


## Dust that runs outward over the ground.
static func ground_ring(parent: Node3D, at: Vector3, r: float) -> void:
	var p := particles(26, 1.6, r * 0.8, [Color(0.56, 0.5, 0.41, 0.0), Color(0.58, 0.52, 0.43, 0.62), Color(0.62, 0.57, 0.49, 0.26), Color(0.65, 0.6, 0.53, 0)])
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r * 0.4
	p.emission_ring_inner_radius = r * 0.2
	p.emission_ring_height = 0.1
	p.direction = Vector3.RIGHT
	p.spread = 180
	p.flatness = 1.0
	p.gravity = Vector3(0.2, 0.3, 0)
	p.initial_velocity_min = r * 1.0
	p.initial_velocity_max = r * 2.4
	p.damping_min = r * 1.2
	p.damping_max = r * 2.4
	p.scale_amount_curve = _grow(0.4, 1.4)
	_once(parent, p, at + Vector3(0, 0.25, 0))


## Cloud that a heavy gun blows out ahead.
static func gun_smoke(parent: Node3D, at: Vector3, dir: Vector3, s := 1.0) -> void:
	var f := particles(9, 0.12, 0.9 * s, [Color(1, 0.9, 0.7, 0.8), Color(1, 0.55, 0.2, 0.6), Color(0.6, 0.2, 0.05, 0)], true)
	f.direction = dir
	f.spread = 13
	f.gravity = Vector3.ZERO
	f.initial_velocity_min = 8 * s
	f.initial_velocity_max = 30 * s
	_once(parent, f, at)
	var p := particles(26, 2.6, 2.3 * s, [Color(0.5, 0.48, 0.45, 0.0), Color(0.6, 0.58, 0.55, 0.75), Color(0.7, 0.69, 0.67, 0.34), Color(0.78, 0.78, 0.77, 0)])
	p.direction = dir
	p.spread = 16
	p.gravity = Vector3(0.6, 0.5, 0.2)
	p.initial_velocity_min = 3 * s
	p.initial_velocity_max = 20 * s
	p.damping_min = 12
	p.damping_max = 20
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _grow(0.4, 1.5)
	_once(parent, p, at)


static func muzzle(parent: Node3D, at: Vector3, dir: Vector3, s := 1.0) -> void:
	var f := particles(8, 0.14, 1.5 * s, [Color(1, 0.95, 0.75, 1), Color(1, 0.6, 0.2, 0)], true)
	f.direction = dir
	f.spread = 12
	f.gravity = Vector3.ZERO
	f.initial_velocity_min = 6 * s
	f.initial_velocity_max = 16 * s
	_once(parent, f, at)
	if s > 0.6:
		var sm := particles(10, 1.4, 1.8 * s, [Color(0.8, 0.78, 0.74, 0.5), Color(0.8, 0.8, 0.8, 0)])
		sm.direction = dir
		sm.spread = 22
		sm.gravity = Vector3(0.4, 0.5, 0)
		sm.initial_velocity_min = 3 * s
		sm.initial_velocity_max = 9 * s
		sm.damping_min = 5
		sm.damping_max = 8
		_once(parent, sm, at)
		flash(parent, at, 4.0, 14.0 * s, 0.12)


static func dust(parent: Node3D, at: Vector3, radius: float) -> void:
	var p := particles(22, 1.1, 3.0, [Color(0.75, 0.7, 0.6, 0.55), Color(0.75, 0.7, 0.6, 0)])
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.7
	p.emission_ring_height = 0.2
	p.direction = Vector3.UP
	p.spread = 80
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.4
	_once(parent, p, at + Vector3(0, 0.5, 0))


static func splash(parent: Node3D, at: Vector3, s := 1.0) -> void:
	var p := particles(26, 1.2, 1.6 * s, [Color(0.9, 0.95, 1, 0.9), Color(0.9, 0.95, 1, 0.5), Color(0.9, 0.95, 1, 0)])
	p.direction = Vector3.UP
	p.spread = 16
	p.gravity = Vector3(0, -14, 0)
	p.initial_velocity_min = 7 * s
	p.initial_velocity_max = 13 * s
	_once(parent, p, at)


## Welding sparks and chips. Switch it with emitting.
static func sparks(parent: Node3D) -> CPUParticles3D:
	var p := particles(22, 0.55, 0.11, [Color(1, 0.95, 0.75, 1), Color(1, 0.6, 0.2, 1), Color(0.8, 0.2, 0.02, 0)], true)
	p.direction = Vector3.UP
	p.spread = 70
	p.gravity = Vector3(0, -9, 0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.8
	p.randomness = 0.6
	p.emitting = false
	parent.add_child(p)
	return p


static func glow(parent: Node3D) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = puff_texture(true)
	s.pixel_size = 2.2 / s.texture.get_width()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.transparent = true
	s.visible = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(s)
	return s
