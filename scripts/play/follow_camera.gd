class_name FollowCamera
extends OrbitCamera
## Goes along with a vehicle and turns with it. The right or middle button turns the view, the wheel zooms.

var subject: Rover
var chase := true      ## swings round with the vehicle, so "ahead" stays "up"
var left_turns := false ## the left button turns the view as well
var _heading := 0.0


func _ready() -> void:
	super()
	enabled = false    # no moving over the map with the keys
	process_priority = 10
	near = 0.3
	far = 5000.0


func follow(r: Rover) -> void:
	subject = r
	_heading = r.global_rotation.y
	yaw = _heading
	_look_at_subject()
	snap_now()


func _look_at_subject() -> void:
	target = subject.model.global_position


func _process(dt: float) -> void:
	if subject:
		_look_at_subject()
		_t = Vector3(target.x, _t.y, target.z)   # the model already moves smoothly; only bumps are softened
		var h := subject.model.global_rotation.y
		if chase:
			yaw += angle_difference(_heading, h)
		_heading = h
		var q := float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))
		yaw += q * dt * 1.9 * Settings.v.rotate_speed
		_rate = 9.0 if _turning == 0 and q == 0.0 else 22.0
	super(dt)


func _input(e: InputEvent) -> void:
	if _turning and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_unhandled_input(e)
		get_viewport().set_input_as_handled()
		return
	super(e)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_start_turn(e.button_index, e.position)
			MOUSE_BUTTON_LEFT when left_turns:
				_start_turn(e.button_index, e.position)
			MOUSE_BUTTON_WHEEL_UP:
				dist = clampf(dist / 1.14, 5.0, 90.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				dist = clampf(dist * 1.14, 5.0, 90.0)
