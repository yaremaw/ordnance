class_name OrbitCamera
extends Camera3D
## Orbits the point on the ground in the middle of the picture.
## Right drag turns, middle or left drag carries the ground under the pointer along, the wheel zooms into it.

const NEAR := 34.0   ## no closer to the ground: a view from above, as in city builders (user, 2026-12-17)
const FAR := 480.0
const TURN := 0.0026   ## radians per mouse step: the width of the screen is about three quarters of a circle

var target := Vector3.ZERO
var yaw := 0.45
var pitch := 0.82
var dist := 120.0
var enabled := true
var left_pans := true       ## no tool in hand: the left button can pull the map
var auto_orbit := 0.0       ## radians per second, for the home screen
var dragged := 0.0          ## pixels moved since the button went down
var _t := Vector3.ZERO
var _yaw := 0.45
var _pitch := 0.82
var _dist := 120.0
var _shake := 0.0
var _turning := 0           ## the button that turns, 0 = none
var _panning := 0           ## the button that pans, 0 = none
var _anchor := Vector3.ZERO ## ground point that was grabbed
var _at := Vector2.ZERO     ## where on the screen it was grabbed
var _from := Vector2.ZERO   ## from there to the pointer
var _grip := MouseGrip.new()
var _let_go := 0            ## when the turning button came up, 0 = it is down
var _kept := Vector2.ZERO   ## mouse movement since then: it turns the view only if the button comes back
var _owed := Vector2.ZERO   ## kept movement of a slip that the view still has to catch up with
var _settling := false      ## one frame after a turn: old positions are still in the queue
var _shield := Control.new()
var _rate := 12.0           ## how fast the picture follows
var _spin := 0.0
var _screen: Screen3D


func _ready() -> void:
	fov = 36   # narrower and further away: the works look smaller, more like a model
	near = 1.0
	far = 6600.0
	_screen = Screen3D.new(self)
	add_child(_screen)
	var over := CanvasLayer.new()
	over.layer = 60
	add_child(over)
	_shield.visible = false
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing may light up under the hidden cursor
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.add_child(_shield)
	snap_now()


func _exit_tree() -> void:
	_stop_turn(true)


func snap_now() -> void:
	_t = target
	_yaw = yaw
	_pitch = pitch
	_dist = dist
	_apply()


func focus(p: Vector3, d := 0.0) -> void:
	target = Vector3(p.x, 0, p.z)
	_rate = 8.0
	if d > 0.0:
		dist = d


func shake(amount: float, at: Vector3) -> void:
	_shake = maxf(_shake, amount * clampf(90.0 / maxf(1.0, position.distance_to(at)), 0.0, 1.0))


func is_dragging() -> bool:
	return (_turning != 0 or _panning != 0) and dragged > 5.0


# ------------------------------------------------------------------ input ------
func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				_start_turn(MOUSE_BUTTON_RIGHT, e.position)
			MOUSE_BUTTON_LEFT when e.alt_pressed:
				_start_turn(MOUSE_BUTTON_LEFT, e.position)
			MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_LEFT:
				if e.button_index == MOUSE_BUTTON_MIDDLE or left_pans:
					dragged = 0.0
					_at = e.position
					_anchor = _ground(_at)
					if not _anchor.is_finite() or _anchor.distance_to(target) > dist * 1.5:
						_at = get_viewport().get_visible_rect().size * 0.5   # pointing at the sky: carry the middle along
						_anchor = _ground(_at)
					_from = e.position - _at
					_panning = e.button_index
			MOUSE_BUTTON_WHEEL_UP:
				if not e.ctrl_pressed:
					_zoom(-1.0, _wheel_at(e))
			MOUSE_BUTTON_WHEEL_DOWN:
				if not e.ctrl_pressed:
					_zoom(1.0, _wheel_at(e))
	elif e is InputEventPanGesture:
		_zoom(e.delta.y * 0.6, e.position)


## Movement and release come here first, so no panel under the pointer can swallow them and leave the view stuck to the mouse.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed:
		if e.button_index == _turning:
			if _grip.held:
				_turn(_grip.poll())
				_kept = Vector2.ZERO
				_let_go = Time.get_ticks_msec()   # it ends in _process, unless the button comes back at once
			else:
				_stop_turn()
		elif e.button_index == _panning:
			_panning = 0
	elif e is InputEventMouseButton and _let_go and e.button_index == _turning:
		_let_go = 0   # a slip: the view stood still meanwhile and now glides through what it missed
		MouseGrip.worn = true
		_owed += _kept + _grip.poll()
		_kept = Vector2.ZERO
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and _turning and enabled and not e.ctrl_pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0, _wheel_at(e))
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and enabled and _turning:
		if not _grip.held:   # no system cursor to follow: a test plays
			_turn(e.screen_relative)
	elif e is InputEventMouseMotion and enabled and _panning:
		dragged += e.relative.length()
		if dragged >= 5.0:
			_rate = 34.0
			_at = e.position - _from
			_hold()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_panning = 0
		_stop_turn()


func _wheel_at(e: InputEventMouseButton) -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5 if _turning else e.position


func _start_turn(button: int, at: Vector2) -> void:
	if _turning:
		return
	dragged = 0.0
	_turning = button
	if get_window().has_focus():
		_grip.take(get_viewport(), at)
		_shield.visible = true


func _stop_turn(leaving := false) -> void:
	_turning = 0
	_shield.visible = false
	if not _grip.held:
		return
	if _let_go:   # let go for real: the view stays as it was then, the hand has moved the cursor since
		_grip.shift(_kept + _grip.poll())
	else:
		_turn(_grip.poll() + _owed)
	_let_go = 0
	_kept = Vector2.ZERO
	_owed = Vector2.ZERO
	_grip.release()
	if leaving or not is_inside_tree():
		return
	_settling = true
	await get_tree().process_frame
	if is_inside_tree():   # the scene may change meanwhile
		await get_tree().process_frame
	_settling = false


## True while the position that the system reports for the pointer means nothing.
func has_pointer() -> bool:
	return _grip.held or _settling


## Turns around the middle of the picture. The first few pixels are ignored, they belong to a plain click.
func _turn(d: Vector2) -> void:
	var before := dragged
	dragged += d.length()
	if dragged < 4.0:
		return
	if before < 4.0:
		d = d.normalized() * (dragged - 4.0)
	var s: float = TURN * Settings.v.rotate_speed * (-1.0 if Settings.v.invert_rotate else 1.0)
	yaw -= d.x * s
	pitch = clampf(pitch + d.y * s * 0.75, 0.5, 1.5)
	_rate = 22.0


## Moves the target so that the grabbed ground point lies under the pointer again.
func _hold() -> void:
	var g := _ground(_at)
	if g.is_finite() and g.distance_to(target) < dist * 3.0:
		target += _anchor - g
	_limit()


func _zoom(dir: float, at: Vector2) -> void:
	var keep := _ground(at)
	dist = clampf(dist * pow(1.16, dir * Settings.v.zoom_speed), NEAR, FAR)
	_rate = 14.0
	if keep.is_finite() and keep.distance_to(target) < dist * 2.0:
		target += keep - _ground(at)
	_limit()


func _limit() -> void:
	target.x = clampf(target.x, Geo.LAND.position.x - 10.0, Geo.LAND.end.x + 10.0)
	target.z = clampf(target.z, Geo.LAND.position.y - 10.0, Geo.LAND.end.y + 10.0)
	target.y = 0.0


## Ground point under a screen position for the pose the camera is moving to.
func _ground(at: Vector2) -> Vector3:
	var s := get_viewport().get_visible_rect().size
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var o := target + dir * dist + Vector3(0, 1.5, 0)
	var b := Basis.looking_at(-dir, Vector3.UP)
	var k := tan(deg_to_rad(fov) * 0.5)
	var d := b * Vector3((at.x / s.x * 2.0 - 1.0) * k * s.x / s.y, (1.0 - at.y / s.y * 2.0) * k, -1.0)
	return o - d * (o.y / d.y) if d.y < -0.03 else Vector3.INF


func _process(dt: float) -> void:
	if _turning and _grip.held:
		if not _let_go:
			var d := _grip.poll() * minf(1.0, 0.07 / dt)   # what was pushed during a stall would throw the view around
			var g := _owed if _owed.length() < 2.0 else _owed * minf(1.0, dt * 14.0)
			_owed -= g
			_turn(d + g)
		elif Time.get_ticks_msec() - _let_go > MouseGrip.SLACK:
			_stop_turn()
		else:   # the view waits: a worn button comes back within SLACK, a released one must not turn it any more
			_kept += _grip.poll()
	_screen.moving = is_dragging() or absf(_spin) > 0.1
	Pace.calm = _turning == 0 and _panning == 0 and _spin == 0.0
	dt = minf(dt, 0.05)   # after a slow frame the picture glides on instead of jumping
	if enabled and get_viewport().gui_get_focus_owner() == null:
		var v := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if Settings.v.edge_pan and get_window().has_focus() and not _turning:
			var m := MouseGrip.pointer(get_viewport())
			var s := get_viewport().get_visible_rect().size
			v.x += float(m.x > s.x - 4) - float(m.x < 4)
			v.y += float(m.y > s.y - 4) - float(m.y < 4)
		if v != Vector2.ZERO and not _panning:
			v = v.limit_length(1.0) * dt * (18.0 + dist * 0.75) * Settings.v.pan_speed
			target += Vector3(cos(yaw), 0, -sin(yaw)) * v.x + Vector3(sin(yaw), 0, cos(yaw)) * v.y
			_rate = 12.0
			_limit()
		var q := float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))
		_spin = move_toward(_spin, q, dt * 7.0)
		if _spin != 0.0:
			yaw += _spin * dt * 1.7 * Settings.v.rotate_speed
	yaw += auto_orbit * dt
	var k := 1.0 - exp(-dt * _rate)
	_t = _t.lerp(target, k)
	_yaw = lerpf(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	_dist = lerpf(_dist, dist, k)
	_shake = maxf(0.0, _shake - dt * 1.6)
	_apply()


## Draws every object in the world once, also those out of sight: the graphics driver prepares a material
## when it meets it first, which takes up to 0.2 s, and that must not happen during a turn.
func warm_up() -> void:
	var all := {}
	for g: GeometryInstance3D in get_parent().find_children("*", "GeometryInstance3D", true, false):
		all[g] = [g.extra_cull_margin, g.visibility_range_end]
		g.extra_cull_margin = 16000.0
		g.visibility_range_end = 0.0
	var hidden := []   # such as the warnings over buildings
	for n: Node3D in get_parent().find_children("*", "Node3D", true, false):
		if not n.visible and not n.get_parent() is GrassField and not n.get_parent() is FloraField and not n.get_parent() is ClutterField:   # those take their nodes when they need them
			hidden.append(n)
			n.visible = true
	_screen.set_process(false)
	for i in 4:
		_screen.use_fast(i >= 2)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	for n: Variant in hidden:
		if is_instance_valid(n):
			n.visible = false
	for g: Variant in all:
		if is_instance_valid(g):
			g.extra_cull_margin = all[g][0]
			g.visibility_range_end = all[g][1]
	_screen.use_fast(false)
	_screen.set_process(true)


var _high := 0.0   ## of the ground it looks at

func _apply() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var off := Vector3.ZERO
	if _shake > 0.0:
		off = Glide.tremble(Time.get_ticks_msec() * 0.001) * _shake * _shake * _dist * 0.02
	# over a hill it goes up with the ground, and never into it
	var eye := _t + dir * _dist
	_high = lerpf(_high, maxf(maxf(Geo.surface(Geo.v2(_t)), Geo.surface(Geo.v2(eye)) + 2.0 - eye.y), 0.0), 1.0 - exp(-get_process_delta_time() * 6.0))
	var up := Vector3(0, 1.5 + _high, 0)
	position = eye + up + off
	look_at(_t + up + off * 0.5)
	_screen.follow()


## Where a screen point meets the ground.
func ground_at(screen: Vector2) -> Vector3:
	var o := project_ray_origin(screen)
	var d := project_ray_normal(screen)
	if d.y > -0.02:
		return o + d * 2000.0
	return o - d * (o.y / d.y)
