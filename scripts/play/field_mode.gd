class_name FieldMode
extends Node3D
## The player on the ground: a soldier or a vehicle crew, seen from a steep camera that slides towards the aim.

signal left

const VEHICLES := ["truck", "truck_k", "apc", "apc_k", "ifv", "ifv_p", "spg", "spg_m", "tank", "tank_b", "tank_p"]
const TARGETS := 12
const DAILY_RESEARCH := 6.0

var world: World
var sim: Sim
var hud: Hud
var arena := Arena.new()
var fx := Effects.new()
var trooper := Trooper.new()
var rovers: Array[Rover] = []
var seat: Rover                    ## the vehicle the player sits in, null on foot
var view := FieldHud.new()
var aim := Vector3.ZERO            ## point in the world under the pointer
var yaw := 0.0
const PITCH := 0.62       ## how steeply the camera looks down, in radians
const PITCH_AIM := 0.53   ## flatter while aiming: more of the ground ahead
const LEAN := 0.4         ## share of the lead by which the camera stays behind and so tilts towards the aim

var zoom := 1.0
var shots := 0
var hits := 0
var best := 0.0                    ## longest hit in metres
var earned := 0.0
var bot := false                   ## a test script plays: no keyboard, no mouse
var pointer := Vector2.ZERO
var _targets := []
var _pos := Vector3.ZERO           ## what the camera looks at, smoothed
var _lead := Vector3.ZERO
var _dist := 23.0
var _pitch := PITCH
var _yaw := 0.0
var _kick := Vector3.ZERO
var _g_lead := Glide.new(Vector3.ZERO)
var _g_kick := Glide.new(Vector3.ZERO)
var _g_dist := Glide.new(23.0)
var _g_pitch := Glide.new(PITCH)
var _behind := Vector3.ZERO         ## how far the camera lags behind the player
var _was := Vector3.INF
var _turning := false
var _active := false
var _grip := MouseGrip.new()
var _aimed := -1000                 ## when the aiming button was last down
var _click := Vector2.ZERO          ## where the middle button went down
var _peeked := {}                  ## buildings with a hole for the line of sight -> seconds left
var _near: Rover                   ## vehicle one could get into


## start: "soldier" or a vehicle. place: "range" or "gate". along: vehicles parked beside the soldier.
func begin(h: Hud, start: String, place: String, along: Array) -> void:
	hud = h
	world = h.world
	sim = h.sim
	name = "FieldMode"
	process_priority = 10
	process_physics_priority = -10
	world.add_child(self)
	world.field = self
	world.camera.enabled = false
	world.camera.set_process(false)
	world.select(0)
	if Game.speed > 1:
		Game.set_speed(1)
	fx.shake = world.camera.shake
	fx.roads = world.roads
	add_child(fx)
	arena.setup(world)
	add_child(arena)
	var spot := _spot(place)
	_pos = spot[0]
	yaw = spot[1]
	_yaw = yaw
	arena.update(_pos, true)
	trooper.position = _pos + Vector3(0, 0.05, 0)
	trooper.accuracy = _stat("rifle", "Accuracy")
	trooper.jam = 0.006 * (1.0 - _stat("rifle", "Reliability"))
	trooper.reload_time = 2.5 - 0.5 * _stat("rifle", "Reliability")
	trooper.shot.connect(_on_shot)
	trooper.shell_out.connect(func(at: Vector3, v: Vector3) -> void: fx.eject(at, v))
	trooper.thrown.connect(func(from: Vector3, v: Vector3) -> void: fx.throw_bomb(from, v, {"who": "player"}))
	trooper.sound.connect(func(id: String, v: float) -> void: fx.sound(id, trooper.global_position, v))
	trooper.stepped.connect(_on_step)
	add_child(trooper)
	trooper._face = yaw
	aim = trooper.position + Vector3(-sin(yaw), 0.1, -cos(yaw)) * 12.0
	trooper.aim_at = aim
	pointer = get_viewport().get_visible_rect().size * Vector2(0.5, 0.35)
	_set_targets()
	var list := along.duplicate()
	if start != "soldier":
		list.erase(start)
		list.push_front(start)
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	for i in list.size():
		var away := 0.0 if i == 0 and start != "soldier" else 6.0 + 6.5 * i
		rovers.append(_park(list[i], _free(_pos + side * away, 4.5)))
	fx.hit.connect(_on_hit)
	view.setup(self)
	hud.get_parent().add_child(view)
	hud.set_field(true)
	if start != "soldier":
		enter(rovers[0])
	_snap()


## Better designs feel better: 0 for the first model, 1 for a fully improved one.
func _stat(base: String, stat: String) -> float:
	return clampf((sim.stat_value(base, stat) - Defs.STAT_BASE) / float(Defs.STAT_STEP * Defs.STAT_MAX), 0.0, 1.0)


## The vehicle of which this is a modification, or itself.
static func base_of(kind: String) -> String:
	return Rover.VARIANTS[kind][0] if Rover.VARIANTS.has(kind) else kind


func _park(kind: String, at: Vector3) -> Rover:
	var r := Rover.create(kind)
	kind = base_of(kind)
	if kind != "truck":
		var s: Array = Defs.PRODUCTS[kind].stats
		r.torque_k = 0.88 + 0.35 * (_stat(kind, "Mobility") if "Mobility" in s else 0.3)
		r.reload_k = 1.1 - 0.35 * (_stat(kind, "Firepower") if "Firepower" in s else 0.3)
	add_child(r)
	r.place(at, yaw)
	r.fired.connect(_on_gun.bind(r))
	r.shifted.connect(func(_g: int) -> void:
		if r == seat:
			fx.sound("bolt", r.global_position, 0.12))
	r.bumped.connect(func(hard: float, at: Vector3) -> void:
		fx.sound("hit_metal", at, clampf(hard * 0.3, 0.15, 0.8))
		if r == seat:
			world.camera.shake(clampf(hard * 0.18, 0.1, 0.6), at))
	r.landed.connect(func(fall: float) -> void:
		fx.sound("hit_dirt", r.global_position, clampf(fall * 0.2, 0.2, 0.9))
		Fx.ground_ring(fx, r.global_position, clampf(fall * 0.5, 0.8, 2.4))
		if r == seat:
			world.camera.shake(clampf(fall * 0.1, 0.1, 0.5), r.global_position))
	return r


# =================================================================== places ==
func _spot(place: String) -> Array:
	var at := Vector2(-165, 5)
	var look := 0.0
	if place == "range" and not sim.zones.is_empty():
		var id: int = sim.zones.keys()[0]
		var poly: PackedVector2Array = sim.zones[id]
		var mid := Vector2.ZERO
		for p in poly:
			mid += p / poly.size()
		var far := mid
		for p in poly:   # look along the longest way through the ground
			if p.distance_to(mid) > far.distance_to(mid):
				far = p
		var stand: Building
		var to := mid
		for s: Building in sim.zone_structs(id):
			if s.role == "firing_line":
				stand = s
			elif s.role == "target_row":
				to = s.pos
		at = stand.pos if stand else mid.lerp(far, 0.55)
		if at.distance_to(to) < 8.0:
			to = mid if at.distance_to(mid) > 8.0 else far
		var d := (to - at).normalized()
		look = atan2(-d.x, -d.y)
		if stand:
			at += d * (stand.half.y + 4.0)
	else:
		var b := sim.first_role("hq")
		if b:
			at = Geo.v2(b.at(0, b.half.y + 14.0))
			look = b.yaw + PI
	return [_free(Geo.v3(at), 1.2), look]


## Nearest open place: no building, no water.
func _free(p: Vector3, room: float) -> Vector3:
	for ring in 30:
		for k in (1 if ring == 0 else 12):
			var q := Geo.v2(p) + Vector2.from_angle(k * TAU / 12.0 + ring * 0.4) * ring * 2.0
			if _open(q, room):
				return Geo.v3(q, maxf(world.roads.lift(q), Geo.surface(q)))
	return Geo.v3(Geo.v2(p), 0.0)


func _open(q: Vector2, room: float) -> bool:
	if Geo.shore(q) < 8.0 or not Geo.inside(q, 4.0):
		return false
	for b: Building in sim.buildings.values():
		if b.distance(q) < room:
			return false
	for r in rovers:
		if Geo.v2(r.position).distance_to(q) < room + 2.5:
			return false
	for t: Dictionary in _targets:
		if Geo.v2(t.body.position).distance_to(q) < room:
			return false
	return true


func _set_targets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var tries := 0
	while _targets.size() < TARGETS and tries < 300:
		tries += 1
		var i := _targets.size()
		var d := 16.0 + i * 5.5 + rng.randf_range(-3, 3)
		var q := Geo.v2(trooper.position) + ahead.rotated(rng.randf_range(-0.5, 0.5) * (1.0 - i * 0.04 + tries * 0.015)) * d
		if not _open(q, 3.0) or Geo.road_distance(q) < 7.0:
			continue
		var body := StaticBody3D.new()
		body.collision_layer = 8
		body.collision_mask = 0
		var m := Models.make("target_pop")
		body.add_child(m)
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 1.6, 0.12)
		var c := Arena._add(body, box, Transform3D(Basis.IDENTITY, Vector3(0, 1.05, 0.1)))
		body.position = Geo.v3(q, maxf(world.roads.lift(q), Geo.surface(q)))
		var to := trooper.position - body.position
		body.rotation.y = atan2(-to.x, -to.z)
		add_child(body)
		body.set_meta("target", _targets.size())
		_targets.append({"body": body, "plate": m.find_child("plate", true, false), "shape": c, "down": false})


func _drop_target(i: int) -> void:
	var t: Dictionary = _targets[i]
	t.down = true
	t.shape.set_deferred("disabled", true)
	var plate: Node3D = t.plate
	var tw := create_tween()
	tw.tween_property(plate, "rotation:x", 1.5, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(plate, "rotation:x", 1.38, 0.07)
	tw.tween_property(plate, "rotation:x", 1.5, 0.07)
	tw.tween_interval(4.5)
	tw.tween_property(plate, "rotation:x", 0.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(func() -> void:
		t.down = false
		t.shape.disabled = false)


# =================================================================== events ==
func _on_shot(from: Vector3, dir: Vector3) -> void:
	shots += 1
	fx.shoot(from, dir, "rifle", 420.0, 0.0, [trooper.get_rid()], {"who": "player"})
	_recoil(dir, 0.012)


## Pushes the camera back softly. far: metres at the furthest point, 70 ms after the shot.
func _recoil(dir: Vector3, far: float) -> void:
	_g_kick.speed -= Vector3(dir.x, 0, dir.z) * far * 14.0 * 2.718


func _on_gun(from: Vector3, dir: Vector3, g: Dictionary, r: Rover) -> void:
	var speed: float = g.speed
	if g.kind == "howitzer":   # the charge is chosen so that the shell lands at the aim point
		var to := r.aim_at - from
		var d := Vector2(to.x, to.z).length()
		var flat := Vector2(dir.x, dir.z).length()
		speed = d / flat * sqrt(Rover.G / (2.0 * maxf(1.0, d * dir.y / flat - to.y)))
	var a := randf() * TAU
	var s := sqrt(randf()) * float(g.spread)
	var side := dir.cross(Vector3.UP).normalized()
	dir = (dir + side * cos(a) * s + side.cross(dir) * sin(a) * s).normalized()
	shots += 1
	fx.shoot(from, dir, g.kind, speed, g.power, [r.get_rid(), trooper.get_rid()], {"who": "player"})
	if r == seat:
		_recoil(dir, 0.03 if g.kind == "auto" else 0.35)
	if g.kind == "auto":
		fx.eject(r.turret.global_position + r.global_basis.x * 0.5 + Vector3(0, 0.3, 0), r.global_basis.x * 2.5 + Vector3(0, 1.5, 0), 3.0)


func _on_hit(what: Node, at: Vector3, b: Dictionary) -> void:
	if not is_instance_valid(what) or not what.has_meta("target"):
		return
	var i := int(what.get_meta("target"))
	if _targets[i].down:
		return
	_drop_target(i)
	if b.info.get("who", "") != "player":
		return
	hits += 1
	best = maxf(best, b.get("dist", 0.0))
	view.hit()
	fx.sound("hit_metal", at, 0.8, 120.0)
	if sim.sandbox:
		return
	var g := sim.field_research(0.4, DAILY_RESEARCH)
	earned += g


func _on_step(at: Vector3, hard: bool) -> void:
	fx.sound("step%d" % randi_range(1, 3), at, 0.26 if hard else 0.13, 30.0)
	if hard:
		fx.puff("step", at + Vector3(0, 0.08, 0))


# ============================================================ getting in/out ==
func enter(r: Rover) -> void:
	seat = r
	r.crewed = true
	trooper.visible = false
	trooper.rig.visible = false
	trooper.process_mode = Node.PROCESS_MODE_DISABLED
	trooper._shape.disabled = true
	fx.sound("mag_in", r.global_position, 0.5)
	view.refresh()


func leave_seat() -> void:
	var r := seat
	if r == null or absf(r.speed) > 4.0:
		return
	_silence()
	r.crewed = false
	r.throttle = 0.0
	r.steer = 0.0
	r.brake = 1.0
	seat = null
	var out := _pos
	for s: float in [-1.0, 1.0]:
		var p := r.global_transform * Vector3(s * (float(r.t.hull[0]) + 0.9), 1.0, 0.0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = trooper._capsule
		q.transform.origin = p + Vector3(0, 0.3, 0)
		q.collision_mask = 1 | 2
		out = p
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			break
	trooper.process_mode = Node.PROCESS_MODE_INHERIT
	trooper.global_position = out
	trooper.velocity = Vector3.ZERO
	trooper._v = Vector3.ZERO
	trooper._last = out
	trooper.visible = true
	trooper.rig.visible = true
	trooper._shape.disabled = false
	fx.sound("mag_out", out, 0.5)
	view.refresh()


func quit() -> void:
	if is_queued_for_deletion():
		return
	view.queue_free()
	hud.set_field(false)
	var c := world.camera
	c.target = Vector3(_pos.x, 0, _pos.z)
	c.yaw = yaw
	c.pitch = 0.85
	c.dist = 95.0
	c._t = c.target
	c._yaw = _yaw
	c._pitch = _pitch
	c._dist = _dist
	c._limit()
	c.enabled = true
	c.set_process(true)
	world.field = null
	left.emit()
	queue_free()


func _exit_tree() -> void:
	for id: int in _peeked:
		if world._views.has(id) and is_instance_valid(world._views[id].node):
			Models.peek(world._views[id].node, false)
	_silence()
	_grip.release()
	Input.set_custom_mouse_cursor(null)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _silence() -> void:
	Rover.hush()


# ==================================================================== input ==
## The sight is the system cursor itself, so it moves smoothly however long a picture takes.
func _hold_mouse(ok: bool) -> void:
	var turn := ok and (Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or Input.is_physical_key_pressed(KEY_ALT))
	if turn and not _turning and get_viewport().gui_get_hovered_control() == null:
		_turning = true
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			_click = MouseGrip.pointer(get_viewport())
		pointer = _click
		_grip.take(get_viewport(), _click)
	elif _turning and not turn:
		_turning = false
		_grip.release(Input.MOUSE_MODE_CONFINED)
	if ok != _active:
		_active = ok
		Input.set_custom_mouse_cursor(FieldHud.sight_cursor() if ok else null, Input.CURSOR_ARROW, Vector2(24, 24))
	var mode := Input.MOUSE_MODE_CONFINED if ok else Input.MOUSE_MODE_VISIBLE
	if not _turning and Input.mouse_mode != mode:
		Input.mouse_mode = mode


func _read_mouse() -> void:
	if bot or not _active:
		return
	if _turning:
		yaw -= _grip.poll().x * minf(1.0, 0.07 / maxf(0.001, get_process_delta_time())) * OrbitCamera.TURN * Settings.v.rotate_speed * (-1.0 if Settings.v.invert_rotate else 1.0)
	else:
		pointer = MouseGrip.pointer(get_viewport()).clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed:
		_click = e.position


func _unhandled_input(e: InputEvent) -> void:
	if hud.has_dialog() or bot:
		return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				zoom = clampf(zoom * 0.9, 0.6, 1.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom = clampf(zoom * 1.1, 0.6, 1.9)
	if e is InputEventKey and e.pressed and not e.echo:
		press(e.physical_keycode)
		get_viewport().set_input_as_handled()


func press(k: int) -> void:
	match k:
		KEY_ESCAPE:
			quit()
			return
		KEY_F:
			if seat:
				leave_seat()
			elif _near:
				enter(_near)
		KEY_T:
			if seat:   # back on its wheels
				var r := seat
				r.place(_free(r.global_position, 3.0), atan2(r.global_basis.z.x, r.global_basis.z.z))
	if seat == null:
		match k:
			KEY_R:
				trooper.start_reload()
			KEY_G:
				trooper.throw_grenade()
			KEY_B:
				trooper.automatic = not trooper.automatic
				Sfx.play("dry", 0.4)
			KEY_C:
				trooper.stance = Trooper.STAND if trooper.stance == Trooper.CROUCH else Trooper.CROUCH
			KEY_Z:
				trooper.stance = Trooper.STAND if trooper.stance == Trooper.PRONE else Trooper.PRONE
			KEY_X:
				trooper.stance = Trooper.STAND
	view.refresh()


static func _axis(plus: Array, minus: Array) -> float:
	var v := 0.0
	for k: int in plus:
		if Input.is_physical_key_pressed(k):
			v = 1.0
	for k: int in minus:
		if Input.is_physical_key_pressed(k):
			return v - 1.0
	return v


func _steer_by_hand(dt: float) -> void:
	var ok := not hud.has_dialog() and (Game.testing or get_window().has_focus())
	var k := float(ok)
	var up := _axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN]) * k
	var right := _axis([KEY_D, KEY_RIGHT], [KEY_A, KEY_LEFT]) * k
	yaw += _axis([KEY_Q], [KEY_E]) * dt * 1.9 * Settings.v.rotate_speed * k
	_hold_mouse(ok)
	var fire := ok and not _turning and get_viewport().gui_get_hovered_control() == null and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_aimed = Time.get_ticks_msec()
	view.looking = ok and Time.get_ticks_msec() - _aimed < MouseGrip.SLACK
	if seat:
		seat.throttle = up
		seat.steer = -right
		seat.brake = float(Input.is_physical_key_pressed(KEY_SPACE))
		if fire:
			shoot_gun()
		return
	walk(up, right, Input.is_physical_key_pressed(KEY_SHIFT) and ok)
	trooper.trigger = fire


## Up and right as seen on the screen.
func walk(up: float, right: float, run := false) -> void:
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	trooper.move = (f * up + Vector3(-f.z, 0, f.x) * right).limit_length(1.0)
	trooper.sprint = run
	if run and trooper.stance == Trooper.CROUCH and trooper.move.length() > 0.5:
		trooper.stance = Trooper.STAND
	trooper.aiming = view.looking


func shoot_gun() -> void:
	if seat and seat.can_fire() and seat.aim_error() < 25.0:
		seat.fire()


# ==================================================================== frame ==
func _physics_process(dt: float) -> void:
	if not bot:
		_steer_by_hand(dt)
		_read_mouse()
	var me := seat.global_position if seat else trooper.global_position
	arena.update(me)
	_find_aim(me)
	trooper.aim_at = aim
	if seat:
		var to := aim
		if seat.gun.get("speed", 0.0) > 0.0:
			to.y += 4.9 * pow(me.distance_to(aim) / float(seat.gun.speed), 2.0)
		elif not seat.gun.is_empty():   # a howitzer cannot shoot at its own feet
			var flat := Vector3(aim.x - me.x, 0, aim.z - me.z)
			if flat.length() < 40.0:
				to = Vector3(me.x, aim.y, me.z) + flat.normalized() * 40.0
		seat.aim_at = to
		for at: Vector3 in arena.fell(seat):
			fx.puff("dirt", at, Vector3.UP, 1.6)
			fx.sound("tree_fall", at, 0.8, 80.0)
			world.camera.shake(0.25, at)
	for r in rovers:   # whoever drives over a target flattens it
		if absf(r.speed) < 0.5:
			continue
		var inv := r.global_transform.affine_inverse()
		for i in _targets.size():
			var p: Vector3 = inv * _targets[i].body.position
			if not _targets[i].down and absf(p.x) < float(r.t.hull[0]) and absf(p.z) < float(r.t.hull[3]) + 0.3:
				_drop_target(i)
				fx.sound("hit_metal", _targets[i].body.position, 0.5)
	_near = null
	if seat == null:
		for r in rovers:
			if trooper.global_position.distance_to(r.global_position) < float(r.t.hull[3]) + 1.8:
				_near = r


func _find_aim(me: Vector3) -> void:
	var cam := world.camera
	var o := cam.project_ray_origin(pointer)
	var d := cam.project_ray_normal(pointer)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 500.0, 1 | 2 | 8)
	if seat:
		q.exclude = [seat.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	# shells are aimed at the ground, bullets at the height of a chest above it
	var lift := 0.1 if seat != null and seat.gun.get("kind", "") in ["cannon", "howitzer"] else 1.1
	if not r.is_empty():
		var p: Vector3 = r.position
		if r.collider is RigidBody3D or r.collider.has_meta("target") or (r.normal.y < 0.5 and p.y < me.y + 4.0):
			aim = p
			return
		if r.collider.has_meta("ground") or p.y < me.y + 2.5:
			aim = p + Vector3(0, lift, 0)
			return
	# over a roof or the sea: the level the player stands on
	aim = o + d * clampf((me.y + lift - o.y) / minf(d.y, -0.05), 5.0, 400.0)


func _snap() -> void:
	_pos = _subject()
	_was = _pos
	_behind = Vector3.ZERO
	_lead = Vector3.ZERO
	_g_lead.set_to(_lead)
	_g_kick.set_to(_lead)
	_dist = _wanted_distance()
	_g_dist.set_to(_dist)
	_place_camera(0.0)


func _subject() -> Vector3:
	return (seat.model.global_position if seat else trooper.rig.global_position) + Vector3(0, 1.0, 0)


func _wanted_distance() -> float:
	var far := 1.0
	if view.looking:
		far = 1.3 if seat == null else 1.85
	return (34.0 if seat else 23.0) * zoom * far


func _process(dt: float) -> void:
	_read_mouse()
	var at := _subject()
	if not _was.is_finite():
		_was = at
	_behind = Glide.lag(_behind, at - _was, 16.0 if seat else 13.0, dt)
	_was = at
	_pos = at - _behind
	dt = minf(dt, 0.08)   # after a slow frame the picture glides on instead of jumping
	fx.ears = at
	var reach := 3.0
	if view.looking:
		# as far as the player stays in the picture; only artillery looks beyond that
		reach = 130.0 if seat and seat.gun.get("kind", "") == "howitzer" else _dist * 0.5
	# the picture slides towards the pointer: how far depends on where the pointer is on the screen, so it settles
	var off := (pointer / get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE).limit_length(1.0)
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var want := (Vector3(-f.z, 0, f.x) * off.x * (1.0 if view.looking else 1.5) - f * off.y) * reach
	_lead = _g_lead.to(want, 9.0 if view.looking else 11.0, dt)
	_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-dt * (22.0 if _turning else 11.0)))
	_pitch = _g_pitch.to(PITCH_AIM if view.looking else PITCH, 9.0, dt)
	_dist = _g_dist.to(_wanted_distance(), 10.0, dt)
	_kick = _g_kick.to(Vector3.ZERO, 14.0, dt)
	Pace.calm = not _turning and not view.looking
	world.camera._screen.moving = absf(angle_difference(_yaw, yaw)) > 0.02
	_place_camera(dt)
	_look_through(at)
	_engine_sounds()


func _roofless(id: int) -> bool:
	var v: Dictionary = world._views.get(id, {})
	return v.is_empty() or (v.plant != null and v.plant.open > 0.5)


## Buildings between the camera and the player open up around the line of sight.
func _look_through(at: Vector3) -> void:
	var now := []
	var from := world.camera.position
	var skip: Array[RID] = []
	for side: Vector3 in [Vector3.ZERO, world.camera.basis.x * 1.8, -world.camera.basis.x * 1.8]:
		var q := PhysicsRayQueryParameters3D.create(from + side, at + side + Vector3(0, 0.3, 0), 1, skip)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() and r.collider.has_meta("building") and not _roofless(r.collider.get_meta("building")):
			now.append(int(r.collider.get_meta("building")))
			skip.append(r.rid)
	for id: int in _peeked.keys():
		if id in now:
			_peeked[id] = 0.8
			continue
		_peeked[id] -= get_process_delta_time()
		if _peeked[id] <= 0.0:
			_peeked.erase(id)
			if world._views.has(id):
				Models.peek(world._views[id].node, false)
	for id: int in now:
		if not _peeked.has(id) and world._views.has(id):
			_peeked[id] = 0.8
			Models.peek(world._views[id].node, true)
	if not _peeked.is_empty():
		Models.peek_at(at)


func _place_camera(dt: float) -> void:
	var c := world.camera
	var look := _pos + _lead + _kick
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	c._shake = maxf(0.0, c._shake - dt * 2.4)
	var off := Glide.tremble(Time.get_ticks_msec() * 0.001) * c._shake * c._shake * 0.22
	# ahead and to the sides the camera holds back, so it leans over to where the player aims
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var ahead := f * _lead.dot(f)
	var back := (_lead - ahead) + (ahead if _lead.dot(f) > 0.0 else Vector3.ZERO)
	c.position = look - back.limit_length(22.0) * LEAN + dir * _dist + off
	c.look_at(look + off * 0.4)
	c.target = Vector3(look.x, 0, look.z)
	c.dist = _dist
	c._screen.follow()


func _engine_sounds() -> void:
	if seat:
		seat.sing()
