class_name RangeShow
extends Node3D
## Plays the running test on the proving ground. Sim.test.t drives everything, so it follows game speed.

var sim: Sim
var world: Node3D
var base := ""
var from := Vector3.ZERO
var to := Vector3.ZERO
var focus := Vector3.ZERO
var reach := 60.0
var actors: Array[Node3D] = []
var _last := 0.0
var _shots := []      ## {t0, t1, a, b, arc, node, power}
var _cues := []       ## [time, Callable]
var _path := PackedVector3Array()
var _drive_end := 0.0
var _fx: Effects
var _rover: Rover
var _route := PackedVector3Array()
var _leg := [0]
var _still := false


func start(s: Sim, w: Node3D) -> void:
	sim = s
	world = w
	base = s.test.base
	var a: Building = s.buildings[s.test.from]
	var b: Building = s.buildings[s.test.to]
	from = a.center()
	to = b.center()
	focus = (from + to) / 2
	reach = maxf(34.0, from.distance_to(to) * 1.25)
	_last = s.test.t
	var dur: float = s.test.dur
	match base:
		"rifle", "ammo":
			_infantry(a, dur)
		"grenade":
			_grenades(dur)
		"shell", "howitzer":
			_gun("howitzer", dur, 4)
		"spg":
			_gun("spg", dur, 5)
		"apc", "tank":
			_vehicle(a, dur)
		_:
			_ship(dur)


func _face(n: Node3D, p: Vector3) -> void:
	var d := p - n.position
	n.rotation.y = atan2(-d.x, -d.z)


func _cue(t: float, c: Callable) -> void:
	if t >= _last:
		_cues.append([t, c])


## Ground to stand and drive on, and bullets that really fly.
func _solid(a: Building = null) -> void:
	if _fx:
		return
	_fx = Effects.new()
	_fx.shake = world.camera.shake
	add_child(_fx)
	var land := StaticBody3D.new()
	land.collision_layer = 1
	land.collision_mask = 0
	land.set_meta("ground", true)
	var box := BoxShape3D.new()
	box.size = Vector3(500, 4, 500)
	Arena._add(land, box, Transform3D(Basis.IDENTITY, Vector3(focus.x, -2.0, focus.z)))
	add_child(land)
	for b: Building in ([a] if a else []) + [sim.buildings[sim.test.to]]:
		var body := Arena.building_body(b.def_id)
		body.transform = Transform3D(Basis(Vector3.UP, b.yaw), b.center())
		add_child(body)


func _soldier(at: Vector3, look: Vector3) -> Trooper:
	var n := Trooper.new()
	n.position = at
	n.aim_at = look
	add_child(n)
	_face_to(n, look)
	n.shot.connect(func(p: Vector3, d: Vector3) -> void: _fx.shoot(p, d, "rifle", 420.0, 0.0, [n.get_rid()]))
	n.shell_out.connect(func(p: Vector3, v: Vector3) -> void: _fx.eject(p, v))
	n.thrown.connect(func(p: Vector3, v: Vector3) -> void: _fx.throw_bomb(p, v))
	n.sound.connect(func(id: String, v: float) -> void: _fx.sound(id, n.global_position, v))
	actors.append(n)
	return n


func _face_to(n: Trooper, p: Vector3) -> void:
	n._face = atan2(n.position.x - p.x, n.position.z - p.z)


func _infantry(a: Building, dur: float) -> void:
	_solid(a)
	var side := Vector3.RIGHT.rotated(Vector3.UP, a.yaw)
	var ahead := (to - from).normalized()
	for i in 3:
		var n := _soldier(from + side * (i - 1) * 3.6 + ahead * (a.half.y + 3.0) + Vector3(0, 0.1, 0), to + side * (i - 1) * 3.6 + Vector3(0, 1.3, 0))
		n.aiming = true
		n.stance = [Trooper.CROUCH, Trooper.STAND, Trooper.PRONE][i]
		var t := 1.2 + i * 0.35
		while t < dur - 1.0:
			_cue(t, func() -> void:
				n.aim_at = to + side * ((i - 1) * 3.6 + randf_range(-1.2, 1.2)) + Vector3(0, randf_range(1.1, 1.6), 0)
				n.trigger = true)
			_cue(t + randf_range(0.2, 0.4), func() -> void: n.trigger = false)
			t += randf_range(1.0, 1.7)


func _grenades(dur: float) -> void:
	_solid()
	var p := from + Vector3(0, 0, 15)
	if sim.zone_at(Geo.v2(p)) == 0:
		p = from + Vector3(0, 0, -15)
	var n := _soldier(p, from)
	n.grenades = 20
	reach = 42.0
	var t := 1.2
	while t < dur - 3.2:
		_cue(t, func() -> void:
			n.aim_at = from + Vector3(randf_range(-1.2, 1.2), 0.2, randf_range(-1.2, 1.2))
			n.throw_grenade())
		t += 1.9


func _gun(id: String, dur: float, rounds: int) -> void:
	_solid()
	var n := Models.make(id)
	n.position = from + Vector3(0, 0.22, 0)
	add_child(n)
	_face(n, to)
	actors.append(n)
	var barrel: Node3D = n.find_child("barrel")
	barrel.rotation.x = Rover.lob(from.distance_to(to)).x
	for i in rounds:
		_cue(1.5 + i * (dur - 5.0) / rounds, _heavy_shot.bind(barrel))


func _heavy_shot(barrel: Node3D) -> void:
	var dir := -barrel.global_basis.z.normalized()
	var tip := barrel.global_position + dir * 5.0
	var goal := to + Vector3(randf_range(-2.0, 2.0), 1.0, randf_range(-2.0, 2.0))
	var d := Vector2(goal.x - tip.x, goal.z - tip.z).length()
	var flat := Vector2(dir.x, dir.z).length()
	var v := d / flat * sqrt(Rover.G / (2.0 * maxf(1.0, d * dir.y / flat - goal.y + tip.y)))
	_fx.shoot(tip, dir, "howitzer", v, 1.6, [])
	var tw := create_tween()
	var rest := barrel.position
	tw.tween_property(barrel, "position", rest + barrel.basis.z * 0.75, 0.06)
	tw.tween_property(barrel, "position", rest, 0.9)


func _fire_gun(barrel: Node3D, flight: float, power: float, arc: float) -> void:
	var dir := -barrel.global_basis.z.normalized()
	var tip := barrel.global_position + dir * 5.0
	Fx.muzzle(self, tip, dir, power)
	Sfx.play("cannon", 0.8)
	world.camera.shake(0.35 * power, tip)
	_shoot(tip, to + Vector3(randf_range(-1.5, 1.5), 1.0, randf_range(-1.5, 1.5)), flight, arc, power, Vector3(0.22, 0.22, 1.0), Color("2b2b26"))
	var tw := create_tween()
	var rest := barrel.position
	tw.tween_property(barrel, "position", rest + barrel.basis.z * 0.55, 0.06)
	tw.tween_property(barrel, "position", rest, 0.7)


## The vehicle drives itself over the course, then turns its gun on the target.
func _vehicle(a: Building, dur: float) -> void:
	_solid(a)
	var along := Vector3.RIGHT.rotated(Vector3.UP, a.yaw)
	var half := maxf(a.half.x, a.half.y)
	if (to - from).dot(along) < 0:
		along = -along
	_route = PackedVector3Array([from - along * half * 0.6, from, from + along * half, from + along * (half + 7.0) + (to - from).normalized() * 2.0])
	_drive_end = dur * 0.76
	_rover = Rover.create(base)
	_rover.crewed = true
	if "Mobility" in Defs.PRODUCTS[base].stats:
		_rover.torque_k = 0.9 + 0.06 * int(sim.models[base].draft.Mobility)
	add_child(_rover)
	_rover.place(from - along * (half + 5.0), atan2(-along.x, -along.z))
	_rover.fired.connect(func(p: Vector3, d: Vector3, g: Dictionary) -> void: _fx.shoot(p, (d + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * float(g.spread)).normalized(), g.kind, g.speed, g.power, [_rover.get_rid()]))
	actors.append(_rover)


func _physics_process(_dt: float) -> void:
	if _rover == null or sim == null or sim.test.get("base", "") != base:
		return
	_fx.ears = world.camera.target
	_rover.aim_at = to + Vector3(0, 1.4, 0)
	var there := _rover.follow(_route, _leg, 8.5)
	if (there or sim.test.t > _drive_end) and _rover.aim_error() < 1.5:
		if absf(_rover.speed) < 1.0 or base == "apc":
			_rover.fire()


func _ship(dur: float) -> void:
	var n := Models.make(base, "#8f9ca3")
	add_child(n)
	actors.append(n)
	_path = PackedVector3Array()
	for i in 14:
		var z := to.z + 120.0 - i * 18.0
		_path.append(Vector3(maxf(Geo.coast_x(z) + 45.0, to.x + 28.0), -1, z))
	_drive_end = dur + 2.0
	n.position = _path[0]
	from = _path[7]
	focus = (from + to) / 2
	reach = 95.0
	for i in 5:
		_cue(dur * 0.3 + i * dur * 0.13, _fire_gun.bind(n.find_child("barrel"), 0.9, 0.7, 5.0))


func _shoot(a: Vector3, b: Vector3, time: float, arc: float, power: float, size: Vector3, col := Color(1.0, 0.8, 0.35)) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if size.z > 1.5:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = a
	var now := float(sim.test.get("t", 0.0)) + sim.frac
	_shots.append({"t0": now, "t1": now + time, "a": a, "b": b, "arc": arc, "node": mi, "power": power})


## [position, direction] at fraction k of a polyline.
static func along_path(pts: PackedVector3Array, k: float) -> Array:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var d := clampf(k, 0, 1) * total
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if d <= l or i == pts.size() - 2:
			return [pts[i].lerp(pts[i + 1], clampf(d / maxf(l, 0.01), 0, 1)), (pts[i + 1] - pts[i]).normalized()]
		d -= l
	return [pts[0], Vector3.FORWARD]


func _process(dt: float) -> void:
	if sim == null or sim.test.get("base", "") != base:
		return
	var t: float = sim.test.t + sim.frac
	if _fx:
		_fx.ears = world.camera.target
		var still := Game.time_scale() == 0.0
		if still != _still:
			_still = still
			for c in get_children():
				c.process_mode = Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT
	for i in range(_cues.size() - 1, -1, -1):
		if t >= _cues[i][0]:
			var c: Callable = _cues[i][1]
			_cues.remove_at(i)
			c.call()
	for i in range(_shots.size() - 1, -1, -1):
		_update_shot(i, t)
	if not _path.is_empty():
		_update_drive(t, dt)


func _update_shot(i: int, t: float) -> void:
	var s: Dictionary = _shots[i]
	var k: float = (t - s.t0) / maxf(0.01, s.t1 - s.t0)
	if k < 1.0:
		var p: Vector3 = s.a.lerp(s.b, k) + Vector3(0, sin(k * PI) * s.arc, 0)
		var d: Vector3 = p - s.node.position
		if d.length() > 0.02:
			s.node.look_at_from_position(p, p + d, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
		return
	s.node.queue_free()
	_shots.remove_at(i)
	if s.power <= 0.0:
		return
	if Geo.is_water(Geo.v2(s.b)) and s.b.distance_to(to) > 1.6:
		Fx.splash(self, Vector3(s.b.x, -1, s.b.z))
	else:
		Fx.boom(self, s.b, s.power, s.b.y < 2.0)
	if s.power > 0.5:
		Sfx.play("boom", 0.9 * s.power)
		world.camera.shake(0.6 * s.power, s.b)


func _update_drive(t: float, dt: float) -> void:
	var n := actors[0]
	var r := along_path(_path, clampf((t - 0.5) / _drive_end, 0, 1))
	var p: Vector3 = r[0]
	p.y = -1.0 + sin(t * 1.3) * 0.12
	n.position = n.position.lerp(p, minf(1.0, dt * 14))
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-r[1].x, -r[1].z), minf(1, dt * 3))
	var tur: Node3D = n.find_child("turret")
	var br: Node3D = n.find_child("barrel")
	if tur == null or br == null:
		return
	var aim := to - n.position
	tur.rotation.y = lerp_angle(tur.rotation.y, atan2(-aim.x, -aim.z) - n.rotation.y, minf(1, dt * 2.5))
	# turret and barrel are exported side by side, so swing the barrel around the turret pivot
	if not br.has_meta("off"):
		br.set_meta("off", br.position - tur.position)
	br.position = tur.position + Basis(Vector3.UP, tur.rotation.y) * (br.get_meta("off") as Vector3)
	br.rotation.y = tur.rotation.y


## Called when the test is over: lets the smoke clear, then goes away.
func finish() -> void:
	set_process(false)
	for a in actors:   # bodies cannot shrink, they just leave
		if a is PhysicsBody3D:
			if a is Trooper:
				a.trigger = false
			continue
		a.create_tween().tween_property(a, "scale", Vector3.ONE * 0.01, 0.4).set_delay(1.4)
	get_tree().create_timer(2.5).timeout.connect(queue_free)
