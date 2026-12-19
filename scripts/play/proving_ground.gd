class_name ProvingGround
extends Node3D
## A bare grey map to try out the tank: the obstacle course of the factory and a few plain blocks.
## The tank is its open chassis with the body of the T-72 over it, which comes off. The gun rests and there are no effects.
## "full" brings back the gunner and the targets.
## It knows nothing of the factory and has no save.

const START := Vector3(-48, 0.05, 0)
const HEADING := -PI / 2    ## looks along +x
const EDGE := 700.0
const FLOOR := Color("54575b")
const BLOCK := Color("6a6d72")
const COURSE := Color("5f6267")
const CRATE := Color("80735c")
const TARGET := Color("c8663a")
const HELP := "W A S D  drive      Space  brake      Mouse button or Q E  turn view      Wheel  zoom\nR  start again      T  back on its tracks      C  camera follows hull\nH  T-72, see-through or open      V  show collision      Esc  menu"
const GUN_HELP := "Mouse  aim      Left button  fire\n"

static var full := false

var tank: Rover
var inside: Chassis        ## what is under the body, not with "full"
var camera := FollowCamera.new()
var fx: Effects
var aim := Vector3.ZERO
var bot := false           ## a test drives
var shots := 0
var hits := 0
var _targets := []
var _crates: Array[RigidBody3D] = []
var _homes: Array[Transform3D] = []
var _info := UiKit.label("", 16, Color.WHITE, true, 500)
var _wires: Array[MeshInstance3D] = []
static var _mats := {}


func _ready() -> void:
	name = "ProvingGround"
	process_physics_priority = -10
	Models.setup()
	for id: String in ["ambient", "factory"]:
		Sfx.loop_level(id, 0.0)
	_light()
	_ground()
	_course()
	_blocks()
	tank = Rover.create("tank")
	tank.bare = not full
	add_child(tank)
	tank.crewed = true
	if not full:
		inside = tank.model.find_children("*", "Chassis", false, false)[0]
		inside.wear(Chassis.BODY)
	if full:
		_set_targets()
		fx = Effects.new()
		fx.flat = true
		add_child(fx)
		fx.shake = camera.shake
		fx.hit.connect(_on_hit)
		tank.fired.connect(_on_gun)
	tank.bumped.connect(func(hard: float, _at: Vector3) -> void:
		Sfx.play("hit_metal", clampf(hard * 0.3, 0.15, 0.8)))
	tank.landed.connect(func(fall: float) -> void:
		Sfx.play("hit_dirt", clampf(fall * 0.2, 0.2, 0.9)))
	tank.place(START, HEADING)
	camera.dist = 17.0 if full else 13.0
	camera.pitch = 0.36
	camera.left_turns = not full
	add_child(camera)
	camera.follow(tank)
	aim = tank.position + Vector3(60, 1, 0)
	_make_ui()
	_prepare()


# ================================================================== the map ==
static func grey(col: Color, lines := 1.0) -> ShaderMaterial:
	var k := [col, lines]
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/proving.gdshader")
		m.set_shader_parameter("tint", col)
		m.set_shader_parameter("lines", lines)
		_mats[k] = m
	return _mats[k]


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.92, 0.6, 0)
	sun.light_energy = 1.05
	sun.light_color = Color("fff6e8")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70
	add_child(sun)
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("3d4b5b")
	mat.sky_horizon_color = Color("7d858d")
	mat.ground_horizon_color = Color("7d858d")
	mat.ground_bottom_color = Color("54575b")
	mat.sun_angle_max = 0.0
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = mat
	e.sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b9c3cf")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true          # the floor melts into the horizon
	e.fog_light_color = Color("7d858d")
	e.fog_density = 0.0022
	e.fog_sky_affect = 0.0
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)


func _ground() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(EDGE, EDGE) * 4.0
	var m := MeshInstance3D.new()
	m.mesh = p
	m.material_override = grey(FLOOR)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var b := _solid(true)
	var s := BoxShape3D.new()
	s.size = Vector3(EDGE * 2.2, 4, EDGE * 2.2)
	Arena._add(b, s, Transform3D(Basis.IDENTITY, Vector3(0, -2, 0)))
	add_child(b)


func _solid(ground := false) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	if ground:
		b.set_meta("ground", true)
	return b


## The same course as on the test field of the factory, in grey.
func _course() -> void:
	var n := Models.make("obstacle_course")
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.36, 0.45, 0.54, 0.6)
	water.roughness = 0.25
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, water if mi.mesh.surface_get_material(i) == Models.glass else grey(COURSE))
	add_child(n)
	add_child(Arena.building_body("obstacle_course"))


func _blocks() -> void:
	# steps to climb
	for i in 3:
		var h: float = [0.4, 0.6, 0.8][i]
		_block(Vector3(7, h, 8), Vector3(-20 + i * 22, h * 0.5, -22))
		_write("%.1f m" % h, Vector3(-25.2 + i * 22, 0.02, -22))
	# a hill: 30 degrees up, 20 down
	var pts := PackedVector3Array()
	for z: float in [-4.5, 4.5]:
		for q: Vector2 in [Vector2(0, 0), Vector2(6.93, 4), Vector2(15, 4), Vector2(26, 0)]:
			pts.append(Vector3(q.x, q.y, z))
	_prism(pts, Vector3(16, 0, 24))
	_write("30°", Vector3(14.2, 0.02, 24))
	_write("20°", Vector3(43.8, 0.02, 24))
	# a slope to drive along
	pts = PackedVector3Array()
	for x: float in [-13.0, 13.0]:
		for q: Vector2 in [Vector2(0, 0), Vector2(9, 0), Vector2(9, 3.28)]:
			pts.append(Vector3(x, q.y, q.x))
	_prism(pts, Vector3(0, 0, 38))
	# a wall, and crates that can be pushed
	_block(Vector3(1, 2.6, 12), Vector3(-12, 1.3, 24))
	for row in 3:
		for i in 3 - row:
			_crate(Vector3(2, 0.61 + row * 1.21, 24 + (i - (2 - row) * 0.5) * 1.3))


func _block(size: Vector3, at: Vector3) -> void:
	var b := _solid()
	var s := BoxShape3D.new()
	s.size = size
	Arena._add(b, s, Transform3D.IDENTITY)
	b.add_child(_box(size, BLOCK))
	b.position = at
	add_child(b)


func _box(size: Vector3, col: Color, lines := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.material_override = grey(col, lines)
	return m


## Solid between two equal ends: the first half of the points and the second half.
func _prism(pts: PackedVector3Array, at: Vector3) -> void:
	var b := _solid()
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	Arena._add(b, s, Transform3D.IDENTITY)
	var n := pts.size() / 2
	var mid := Vector3.ZERO
	for p in pts:
		mid += p / pts.size()
	var faces := []
	for i in n:
		faces.append([pts[i], pts[(i + 1) % n], pts[(i + 1) % n + n], pts[i + n]])
	faces.append(Array(pts.slice(0, n)))
	faces.append(Array(pts.slice(n)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in faces:
		var normal: Vector3 = (f[2] - f[0]).cross(f[1] - f[0]).normalized()
		if normal.dot(f[0] - mid) < 0.0:
			f.reverse()
			normal = -normal
		st.set_normal(normal)
		for i in range(1, f.size() - 1):
			for p: Vector3 in [f[0], f[i], f[i + 1]]:
				st.add_vertex(p)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = grey(BLOCK)
	b.add_child(m)
	b.position = at
	add_child(b)


func _crate(at: Vector3) -> void:
	var c := RigidBody3D.new()
	c.mass = 300.0
	c.physics_material_override = PhysicsMaterial.new()
	c.physics_material_override.friction = 0.55
	c.collision_layer = 1 | 2
	c.collision_mask = 1 | 2
	var s := BoxShape3D.new()
	s.size = Vector3.ONE * 1.2
	Arena._add(c, s, Transform3D.IDENTITY)
	c.add_child(_box(s.size, CRATE, 0.0))
	c.position = at
	add_child(c)
	_crates.append(c)
	_homes.append(c.transform)


## Letters that lie on the floor and are read while driving along +x.
func _write(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.font(true, 600)
	l.font_size = 96
	l.pixel_size = 0.013
	l.modulate = Color(0.16, 0.17, 0.19)
	l.outline_size = 0
	l.position = at
	l.rotation = Vector3(-PI / 2, -PI / 2, 0)
	add_child(l)


func _set_targets() -> void:
	for q: Array in [[75, -16], [85, 12], [105, -4], [125, 22], [145, -22], [170, 4]]:
		var b := StaticBody3D.new()
		b.collision_layer = 8
		b.collision_mask = 0
		b.set_meta("target", _targets.size())
		b.position = Vector3(q[0], 0, q[1])
		var plate := Node3D.new()
		var m := _box(Vector3(0.1, 2.3, 2.3), TARGET, 0.0)
		m.position.y = 1.25
		plate.add_child(m)
		b.add_child(plate)
		var s := BoxShape3D.new()
		s.size = Vector3(0.15, 2.3, 2.3)
		var c := Arena._add(b, s, Transform3D(Basis.IDENTITY, Vector3(0, 1.25, 0)))
		add_child(b)
		_targets.append({"body": b, "plate": plate, "shape": c, "down": false})


func _drop(i: int) -> void:
	var t: Dictionary = _targets[i]
	t.down = true
	t.shape.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(t.plate, "rotation:z", -1.52, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(4.0)
	tw.tween_property(t.plate, "rotation:z", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		t.down = false
		t.shape.disabled = false)


# ================================================================== the gun ==
func _on_gun(from: Vector3, dir: Vector3, g: Dictionary) -> void:
	var a := randf() * TAU
	var s := sqrt(randf()) * float(g.spread)
	var side := dir.cross(Vector3.UP).normalized()
	dir = (dir + side * cos(a) * s + side.cross(dir) * sin(a) * s).normalized()
	shots += 1
	fx.shoot(from, dir, g.kind, g.speed, g.power, [tank.get_rid()])


func _on_hit(what: Node, _at: Vector3, _b: Dictionary) -> void:
	if not what.has_meta("target") or _targets[what.get_meta("target")].down:
		return
	_drop(what.get_meta("target"))
	hits += 1


func shoot() -> void:
	if tank.can_fire() and tank.aim_error() < 25.0:
		tank.fire()


func _find_aim() -> void:
	var at := MouseGrip.pointer(get_viewport())
	var o := camera.project_ray_origin(at)
	var d := camera.project_ray_normal(at)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 600.0, 1 | 2 | 8, [tank.get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	aim = r.position if not r.is_empty() else o + d * 400.0


# ==================================================================== input ==
func _physics_process(_dt: float) -> void:
	if not bot:
		var k := float(Game.testing or get_window().has_focus())
		tank.throttle = FieldMode._axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN]) * k
		tank.steer = -FieldMode._axis([KEY_D, KEY_RIGHT], [KEY_A, KEY_LEFT]) * k
		tank.brake = float(Input.is_physical_key_pressed(KEY_SPACE)) * k
		if full and not camera.has_pointer():   # while the view turns the gun stays on its point
			_find_aim()
			if k > 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
				shoot()
	if full:
		tank.aim_at = aim + Vector3(0, 4.9 * pow(tank.global_position.distance_to(aim) / float(tank.gun.speed), 2.0), 0)
	else:
		tank.rest_gun()
	var p := tank.global_position
	if p.y < -5.0 or maxf(absf(p.x), absf(p.z)) > EDGE:
		restart()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		press(e.physical_keycode)


func press(k: int) -> void:
	match k:
		KEY_ESCAPE:
			Game.to_menu()
		KEY_R:
			restart()
		KEY_T:
			tank.place(Vector3(tank.global_position.x, tank.global_position.y + 0.6, tank.global_position.z), atan2(tank.global_basis.z.x, tank.global_basis.z.z))
		KEY_C:
			camera.chase = not camera.chase
		KEY_H:
			if inside:
				inside.wear((inside.look + 1) % 3)
				if not _wires.is_empty():
					_show_shapes(false)
					_show_shapes(true)
		KEY_V:
			_show_shapes(_wires.is_empty())


func restart() -> void:
	tank.place(START, HEADING)
	for i in _crates.size():
		var c := _crates[i]
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.global_transform = _homes[i]
	camera.follow(tank)


## Draws what the physics engine really sees of the tank.
func _show_shapes(on: bool) -> void:
	for w in _wires:
		w.queue_free()
	_wires.clear()
	if not on:
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("7dff6a")
	m.no_depth_test = true
	for c: Node in tank.get_children():
		if c is CollisionShape3D and (not c.disabled or c == tank._gun_shape and tank.shell.visible):
			var w := MeshInstance3D.new()
			w.mesh = c.shape.get_debug_mesh()
			w.material_override = m
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.add_child(w)
			_wires.append(w)


# ================================================================ interface ==
func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = UiKit.theme()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var help := UiKit.label((GUN_HELP if full else "") + HELP, 14, Color(1, 1, 1, 0.9))
	for x: Array in [[_info, Control.PRESET_TOP_LEFT], [help, Control.PRESET_BOTTOM_LEFT]]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiKit.box(Color(0.13, 0.14, 0.16, 0.72), 4, 0, Color.BLACK, Vector4(12, 8, 12, 8)))
		p.add_child(x[0])
		ui.add_child(p)
		UiKit.mute(p)
		p.set_anchors_and_offsets_preset(x[1], Control.PRESET_MODE_MINSIZE, 14)
		if x[1] == Control.PRESET_BOTTOM_LEFT:
			p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if full:
		Input.set_custom_mouse_cursor(FieldHud.sight_cursor(), Input.CURSOR_ARROW, Vector2(24, 24))


func _process(_dt: float) -> void:
	if full:
		fx.ears = tank.global_position
	tank.sing()
	var g := "R" if tank.gear < 0 else "N" if tank.gear == 0 else str(tank.gear)
	_info.text = "%d km/h\nGear %s   %d rpm" % [roundi(absf(tank.speed) * 3.6), g, roundi(tank.rpm)]
	if full:
		_info.text += "\nGun %s\nHits %d of %d" % ["ready" if tank.can_fire() else "%.1f s" % tank.reload, hits, shots]
	if Settings.v.show_fps:
		_info.text += "\n%d fps" % Engine.get_frames_per_second()


## Shows everything once behind a cover, so the first turn does not stall.
func _prepare() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 90
	add_child(cover)
	var back := ColorRect.new()
	back.color = FLOOR
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	if inside:
		inside.wear(Chassis.OPEN)
		inside.show_all()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await camera.warm_up()
	if not is_inside_tree():
		return
	if inside:
		inside.wear(Chassis.BODY)
	var tw := create_tween()
	tw.tween_property(back, "modulate:a", 0.0, 0.2)
	tw.tween_callback(cover.queue_free)


func _exit_tree() -> void:
	Rover.hush()
	Input.set_custom_mouse_cursor(null)
