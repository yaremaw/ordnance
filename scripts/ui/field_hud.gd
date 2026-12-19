class_name FieldHud
extends Control
## What the player sees on the ground: sight, weapon card, a few lines of controls.

var field: FieldMode
var looking := false
var _hit_t := 0.0
var _sight: Control
static var _cursor: Texture2D
var _name: Label
var _big: Label
var _small: Label
var _bar: ProgressBar
var _extra: Label
var _keys: Label
var _score: Label
var _enter: Label
var _enter_box: Control


func setup(f: FieldMode) -> void:
	field = f
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = UiKit.label("", 15, UiKit.CREAM2)
	_big = UiKit.label("", 30, UiKit.CREAM, true, 600)
	_small = UiKit.label("", 15, UiKit.CREAM2)
	_bar = UiKit.bar(1.0, 6, UiKit.LAMP_WARN)
	_bar.add_theme_stylebox_override("background", UiKit.box(UiKit.DEEP, 1, 0, UiKit.LINE, Vector4.ZERO))
	_extra = UiKit.label("", 15, UiKit.CREAM, false, 600)
	for l: Label in [_small, _extra]:
		l.size_flags_vertical = Control.SIZE_SHRINK_END
	var card := UiKit.panel(UiKit.col([_name, UiKit.row([_big, _small, UiKit.spacer(), _extra], 8), _bar], 4), "Plate")
	card.add_theme_stylebox_override("panel", UiKit.surface("plate", 36, 14, Vector4(26, 12, 26, 14)))
	card.custom_minimum_size.x = 340
	_corner(card, Control.PRESET_BOTTOM_RIGHT)
	_score = UiKit.label("", 15, UiKit.CREAM, false, 600)
	var out := UiKit.button("Leave field", field.quit, "Key", "exit", "Back to the factory (Esc)")
	out.focus_mode = Control.FOCUS_NONE
	var top := UiKit.panel(UiKit.row([UiKit.icon("range", 20, UiKit.CREAM2), _score, UiKit.spacer(8, 1), out], 10), "Plate")
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(top)
	top.position = Vector2(16, 16)
	top.reset_size.call_deferred()
	_keys = UiKit.label("", 14, UiKit.CREAM)
	var keys := UiKit.panel(_keys, "Toast")
	keys.modulate.a = 0.85
	keys.visible = Settings.v.hints
	_corner(keys, Control.PRESET_BOTTOM_LEFT)
	_enter = UiKit.label("", 15, UiKit.CREAM, false, 600)
	_enter_box = UiKit.panel(_enter, "Toast")
	UiKit.mute(_enter_box)
	_enter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_enter_box)
	# the sight is drawn over the cards
	_sight = Control.new()
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight.draw.connect(_draw_sight)
	add_child(_sight)
	out.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	refresh()


## The middle of the sight as a system cursor.
static func sight_cursor() -> Texture2D:
	if _cursor == null:
		var img := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := Vector2(absf(x - 24.0), absf(y - 24.0))
				var off := minf(d.length() - 1.5, maxf(minf(d.x, d.y) - 0.5, maxf(7.0 - maxf(d.x, d.y), maxf(d.x, d.y) - 15.0)))
				if off <= 0.0:
					img.set_pixel(x, y, Color.WHITE)
				elif off <= 1.5:
					img.set_pixel(x, y, Color(0, 0, 0, 0.6))
		_cursor = ImageTexture.create_from_image(img)
	return _cursor


func _corner(c: Control, where: Control.LayoutPreset) -> void:
	UiKit.mute(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if where == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	c.set_anchors_preset(where)

	c.offset_right = -16 if where == Control.PRESET_BOTTOM_RIGHT else 16
	c.offset_left = -16 if where == Control.PRESET_BOTTOM_RIGHT else 16
	c.offset_top = -16
	c.offset_bottom = -16


func refresh() -> void:
	if field.seat == null:
		_keys.text = "WASD move   Shift run   C crouch   Z lie down\nLeft mouse fire   Hold right mouse to aim\nR reload   B fire mode   G grenade   F get in\nTurn the view: hold middle mouse or Alt, or Q / E\nWheel zoom   Esc leave"
		return
	_keys.text = "W / S drive   A / D steer   Space brake\n%sHold right mouse to aim\nF get out   T set upright\nTurn the view: hold middle mouse or Alt, or Q / E\nWheel zoom   Esc leave" % ("" if field.seat.gun.is_empty() else "Left mouse fire   ")


func hit() -> void:
	_hit_t = 0.22


func _process(dt: float) -> void:
	_hit_t = maxf(0.0, _hit_t - dt)
	var score := "%d hits, %d shots" % [field.hits, field.shots]
	if field.best > 0.0:
		score += ", longest %d m" % roundi(field.best)
	if field.earned > 0.0:
		score += ", +%.1f research" % field.earned
	_score.text = score
	var r := field.seat
	var alarm := false
	if r:
		_name.text = r.t.name
		_big.text = "%d" % roundi(absf(r.speed) * 3.6)
		_small.text = "km/h   gear %s" % ("R" if r.gear < 0 else str(r.gear))
		if r.gun.is_empty():
			_bar.value = r.rpm / float(r.t.red)
			_extra.text = "%d rpm" % (roundi(r.rpm / 50.0) * 50)
		else:
			_bar.value = 1.0 - clampf(r.reload / _full(r), 0.0, 1.0)
			_extra.text = "Loading" if r.reload > 0.3 else ("%d rounds" % r.rounds if r.gun.has("belt") else "Ready")
	else:
		var s := field.trooper
		_name.text = "Service rifle, %s" % ("automatic" if s.automatic else "single shots")
		_big.text = str(s.ammo)
		_small.text = "/ %d   %s" % [Trooper.MAG, ["standing", "crouching", "lying down"][s.stance]]
		_bar.value = 1.0 - s.reload / s.reload_time if s.reload > 0.0 else float(s.ammo) / Trooper.MAG
		alarm = s.reload <= 0.0 and s.jammed
		_extra.text = "Reloading" if s.reload > 0.0 else ("Jammed, press R" if s.jammed else "Grenades %d" % s.grenades)
	_extra.add_theme_color_override("font_color", UiKit.LAMP_BAD if alarm else UiKit.CREAM)
	var near := field._near
	_enter_box.visible = near != null and r == null
	if _enter_box.visible:
		_enter.text = "F  %s" % near.t.name
		_enter_box.reset_size()
		_enter_box.position = field.world.camera.unproject_position(near.global_position + Vector3(0, 3.4, 0)) - _enter_box.size * 0.5
	_sight.queue_redraw()


static func _full(r: Rover) -> float:
	return float(r.gun.belt_time) * r.reload_k if r.gun.has("belt") else float(r.gun.reload) * r.reload_k


func _ring(p: Vector2, k: float, col: Color) -> void:
	_sight.draw_arc(p, 19.0, -PI / 2, -PI / 2 + TAU * k, 40, Color(0, 0, 0, 0.5), 6.0, true)
	_sight.draw_arc(p, 19.0, -PI / 2, -PI / 2 + TAU * k, 40, col, 3.0, true)


## The sight opens with movement and fire; a vehicle also shows where its gun really points.
func _draw_sight() -> void:
	var cam := field.world.camera
	var p := field.pointer
	var col := Color(1, 1, 1, 0.92)
	var dark := Color(0, 0, 0, 0.5)
	var r := 9.0
	if field.seat == null:
		var s := field.trooper
		if s.reload > 0.0:
			_ring(p, 1.0 - s.reload / s.reload_time, col)
			return
		var px := size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5) / maxf(1.0, cam.position.distance_to(field.aim))
		r = clampf(s.spread * s.eye().distance_to(field.aim) * px, 5.0, 120.0)
	elif not field.seat.gun.is_empty():
		var v := field.seat
		r = 14.0
		var m := v.muzzle()
		var d := Vector2(v.aim_at.x - m.origin.x, v.aim_at.z - m.origin.z).length()
		var flat := Vector3(-m.basis.z.x, 0, -m.basis.z.z).normalized()
		var gun_at := Vector3(m.origin.x, field.aim.y, m.origin.z) + flat * d
		if not cam.is_position_behind(gun_at):
			var g := cam.unproject_position(gun_at)
			if g.distance_to(p) > 26.0:
				_sight.draw_line(p.move_toward(g, 18.0), g.move_toward(p, 7.0), Color(1, 1, 1, 0.3), 1.5, true)
			_sight.draw_circle(g, 5.5, dark)
			_sight.draw_circle(g, 4.0, col if v.reload <= 0.0 else Color("ffc46b"))
		if v.reload > 0.25:
			_ring(p, 1.0 - clampf(v.reload / _full(v), 0.0, 1.0), Color("ffc46b"))
	# how far shots may stray
	_sight.draw_arc(p, r + 12.0, 0.0, TAU, 48, Color(0, 0, 0, 0.3), 3.0, true)
	_sight.draw_arc(p, r + 12.0, 0.0, TAU, 48, Color(1, 1, 1, 0.65), 1.2, true)
	if field._turning or field.bot:   # the system cursor is hidden then
		_sight.draw_texture(sight_cursor(), p - Vector2(24, 24))
	if _hit_t > 0.0:
		var h := Color(1.0, 0.85, 0.5, minf(1.0, _hit_t * 8.0))
		for i in 4:
			var d := Vector2.from_angle(i * PI / 2 + PI / 4)
			_sight.draw_line(p + d * 9.0, p + d * 19.0, h, 3.0, true)
