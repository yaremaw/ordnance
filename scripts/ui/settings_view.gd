class_name SettingsView
extends VBoxContainer
## Settings with four short pages. Every change applies at once.

const PAGES := [["Graphics", "display"], ["Sound", "sound"], ["Camera", "camera"], ["Game", "settings"]]

static var page := 0
var _list: VBoxContainer
var _full := false


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	add_child(UiKit.segmented(PAGES, page, func(i: int) -> void:
		page = i
		refresh()))
	_list = UiKit.col([], 14)
	_list.custom_minimum_size.y = 250
	add_child(_list)
	refresh()
	Settings.changed.connect(func() -> void:
		if page == 0 and _full != Settings.v.fullscreen:   # F11
			refresh.call_deferred())


func refresh() -> void:
	UiKit.clear(_list)
	_full = Settings.v.fullscreen
	match page:
		0:
			_toggle("Full screen (F11)", "fullscreen")
			_toggle("Vertical sync", "vsync", "Removes tearing, but can halve the frame rate on some laptops.")
			_choice("Quality", "quality", [["Low"], ["Medium"], ["High"]], [0, 1, 2])
			_choice("3D resolution", "resolution", [["50%"], ["65%"], ["80%"], ["100%"]], [0, 1, 2, 3])
			_choice("Smooth edges", "antialiasing", [["Off"], ["Fast"], ["2x"], ["4x"]], [0, 1, 2, 3])
			_choice("Interface size", "ui_scale", [["90%"], ["100%"], ["115%"], ["130%"]], [0.9, 1.0, 1.15, 1.3])
			_toggle("Show frame rate", "show_fps")
		1:
			_slider("Master volume", "master", 0, 1)
			_slider("Effects", "effects", 0, 1)
			_slider("Ambience", "ambience", 0, 1)
		2:
			_slider("Movement speed", "pan_speed", 0.4, 2)
			_slider("Rotation speed", "rotate_speed", 0.4, 2)
			_slider("Zoom speed", "zoom_speed", 0.4, 2)
			_toggle("Move at the screen edge", "edge_pan")
			_toggle("Invert rotation", "invert_rotate")
		3:
			if Landscape.TIME_PASSES:
				_toggle("Day and night", "day_night", "Turn off to keep permanent daylight.")
			_toggle("Autosave every two minutes", "autosave")
			_toggle("Show hints", "hints", "Short explanations in building panels and tools.")


func _row(text: String, c: Control, tip := "") -> void:
	var l := UiKit.label(text, 16)
	l.custom_minimum_size = Vector2(220, 34)
	var t := UiKit.col([l], 0)
	if tip != "":
		t.add_child(UiKit.para(tip, 14))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(UiKit.row([t, c], 16))


func _toggle(text: String, key: String, tip := "") -> void:
	_row(text, UiKit.toggle("", Settings.v[key], func(on: bool) -> void: Settings.put(key, on)), tip)


func _choice(text: String, key: String, names: Array, values: Array) -> void:
	var at := values.find(Settings.v[key])
	var s := UiKit.segmented(names, at, func(i: int) -> void: Settings.put(key, values[i]))
	s.custom_minimum_size.x = 320
	_row(text, s)


func _slider(text: String, key: String, lo: float, hi: float) -> void:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = Settings.v[key]
	s.custom_minimum_size.x = 260
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var n := UiKit.label("%d%%" % roundi(s.value * 100), 15, UiKit.INK, true, 500)
	n.custom_minimum_size.x = 52
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		n.text = "%d%%" % roundi(v * 100)
		Settings.put(key, v))
	s.drag_ended.connect(func(_c: bool) -> void: Sfx.play("click"))
	_row(text, UiKit.row([s, n]))
