extends Node
## Player preferences, stored in user://settings.cfg and applied at once.

signal changed

const PATH := "user://settings.cfg"
## Share of the window size at which the 3D world is drawn.
const RESOLUTIONS: Array[float] = [0.5, 0.65, 0.8, 1.0]
const DEFAULTS := {
	"fullscreen": true, "vsync": false, "quality": 1, "antialiasing": 1, "resolution": 3, "ui_scale": 1.0, "show_fps": false,
	"master": 0.8, "effects": 0.8, "ambience": 0.6,
	"pan_speed": 1.0, "rotate_speed": 1.0, "zoom_speed": 1.0, "edge_pan": false, "invert_rotate": false,
	"day_night": true, "autosave": true, "hints": true,
}
var v := {}
var _window := Rect2i()   ## where the window was before full screen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	v = suggested()
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in DEFAULTS:
			var x: Variant = c.get_value("settings", k, DEFAULTS[k])
			if typeof(x) == typeof(DEFAULTS[k]):
				v[k] = x
	if DisplayServer.get_name() != "headless":
		apply_window()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11:
		put("fullscreen", not v.fullscreen)
		get_viewport().set_input_as_handled()


## The defaults, adjusted to the graphics card of this computer.
func suggested() -> Dictionary:
	var d := DEFAULTS.duplicate()
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		d.antialiasing = 2
		return d
	# a little under a million 3D pixels is what integrated graphics can fill at a good frame rate
	var px := DisplayServer.screen_get_size()
	for i in RESOLUTIONS.size():
		if i == 0 or px.x * px.y * RESOLUTIONS[i] * RESOLUTIONS[i] < 0.95e6:
			d.resolution = i
	return d


func put(key: String, value: Variant) -> void:
	if v[key] == value:
		return
	v[key] = value
	var c := ConfigFile.new()
	for k: String in v:
		c.set_value("settings", k, v[k])
	c.save(PATH)
	if key in ["fullscreen", "vsync", "ui_scale"]:
		apply_window()
	changed.emit()


func reset() -> void:
	var d := suggested()
	for k: String in d:
		put(k, d[k])


func apply_window() -> void:
	# Vertical sync waits more than one refresh per frame on some Intel drivers (24 fps instead of 60),
	# so it is off by default and the frame rate is capped at the monitor's refresh rate instead.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if v.vsync else maxi(60, roundi(DisplayServer.screen_get_refresh_rate()))
	if "--windowed-test" in OS.get_cmdline_user_args():
		return
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if full != v.fullscreen and not get_window().is_embedded():
		if v.fullscreen:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
				_window = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_place_window()
	get_window().content_scale_factor = v.ui_scale


## Back to where it was; the first time to the middle of the screen, with the title bar in reach.
func _place_window() -> void:
	if _window.size == Vector2i.ZERO:
		var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var frame := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
		var edge := DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations()
		_window = fit(Vector2i(1600, 900), room, frame, edge)
	DisplayServer.window_set_size(_window.size)
	DisplayServer.window_set_position(_window.position)


## The largest window of this shape that fits with its frame, in the middle of the room.
static func fit(want: Vector2i, room: Rect2i, frame: Vector2i, edge: Vector2i) -> Rect2i:
	var free := Vector2(room.size - frame)
	var size := Vector2i(Vector2(want) * minf(1.0, minf(free.x / want.x, free.y / want.y)))
	return Rect2i(room.position + (room.size - size - frame) / 2 + edge, size)
