extends Node
## Home screen: a working factory in the background, a short menu on the left.

const DEMO := "res://assets/demo_factory.dat"

var _demo: Sim
var _world: World
var _ui: Control
var _menu: VBoxContainer
var _page: VBoxContainer


func _ready() -> void:
	_demo = Sim.new()
	var f := FileAccess.open(DEMO, FileAccess.READ)
	var d: Variant = f.get_var() if f else null
	if d is Dictionary:
		_demo.from_dict(d)
	else:
		_demo.new_game()
	_world = World.new()
	_world.quiet = true
	_world.show_status = false
	add_child(_world)
	_world.camera.enabled = false
	_world.camera.auto_orbit = 0.018
	_world.camera.target = Vector3(-52, 0, -30)
	_world.camera.dist = 150
	_world.camera.pitch = 0.5
	_world.camera.yaw = 0.55
	_world.camera.h_offset = -26
	_world.camera.snap_now()
	_world.attach(_demo)
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.theme = UiKit.theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	var side := UiKit.panel(null, "Plate")   # hangs on the picture like the sign at a gate
	side.add_theme_stylebox_override("panel", UiKit.surface("plate", 36, 14, Vector4(40, 44, 40, 30)))
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	side.offset_left = 32
	side.offset_top = 32
	side.offset_bottom = -32
	side.custom_minimum_size.x = 436
	_ui.add_child(side)
	_page = UiKit.col([], 10)
	side.add_child(_page)
	_show_home()


func _process(dt: float) -> void:
	_demo.money = maxf(_demo.money, 1000000.0)
	_demo.event = {}
	_demo.advance(minf(dt, 0.1))


func _brand() -> void:
	UiKit.clear(_page)
	_page.add_child(UiKit.image(UiKit.texture("name"), 1, UiKit.CREAM))
	_page.get_child(0).custom_minimum_size = Vector2(350, 62)
	var line := ColorRect.new()
	line.color = UiKit.BAD
	line.custom_minimum_size = Vector2(0, 3)
	_page.add_child(line)
	_page.add_child(UiKit.para("1992. A few run-down sheds in the woods, and the plan to become the first arms maker of the world.", 17, UiKit.CREAM2))
	_page.add_child(UiKit.spacer(1, 10))


func _item(text: String, ic: String, cb: Callable, note := "", red := true) -> void:
	if note == "":
		var b := UiKit.button(text, cb, "Menu", ic)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", 24)
		b.add_theme_constant_override("h_separation", 14)
		_page.add_child(b)
		return
	var l := UiKit.label(text, 22, UiKit.CREAM, true, 600)
	var n := UiKit.label(note, 14, Color(UiKit.CREAM, 0.88))
	_page.add_child(UiKit.card(UiKit.row([UiKit.icon(ic, 28, UiKit.CREAM), UiKit.col([l, n], 0)], 16), cb, "Signal" if red else "Key", 16))


func _show_home() -> void:
	_brand()
	var info := Game.save_info()
	if info.is_empty():
		_item("New game", "plus", _show_new, "A hangar, an office and a cracked road")
	else:
		_item("Continue", "play", func() -> void: Game.load_game(), "Sandbox, day %d" % info.day if info.sandbox else "%s, day %d, %s" % [info.company, info.day, Defs.money(info.money)])
		_item("New game", "plus", _show_new)
	_item("Sandbox", "sandbox", _show_sandbox)
	_item("Proving ground", "range", Game.start_proving)
	_item("Settings", "settings", func() -> void: Dialog.settings(_ui))
	_item("How to play", "help", func() -> void: Dialog.help(_ui))
	_item("Quit", "exit", func() -> void: get_tree().quit())
	_page.add_child(UiKit.spacer())
	_page.add_child(UiKit.label("Prototype 0.3", 14, UiKit.CREAM2))


func _show_sandbox() -> void:
	_brand()
	_page.add_child(UiKit.caps("Sandbox", 20, UiKit.CREAM))
	_page.add_child(UiKit.para("Everything is unlocked and free. No goals and no surprises.", 16, UiKit.CREAM2))
	_page.add_child(UiKit.spacer(1, 4))
	_item("Empty field", "plus", func() -> void: Game.start_new("standard", "Sandbox", true), "Build your own plant from scratch", false)
	_item("Ready factory", "sandbox", func() -> void: Game.start_demo(DEMO), "A running plant of workshops and halls")
	_page.add_child(UiKit.button("Back", _show_home, "Dark"))
	_page.add_child(UiKit.para("The sandbox has its own save. Your company is not touched.", 14, UiKit.CREAM2))


func _show_new() -> void:
	_brand()
	_page.add_child(UiKit.caps("New game", 20, UiKit.CREAM))
	_page.add_child(UiKit.label("Company name", 15, UiKit.CREAM2))
	var name_ := LineEdit.new()
	name_.text = "Ordnance Works"
	name_.max_length = 24
	name_.select_all_on_focus = true
	_page.add_child(name_)
	_page.add_child(UiKit.label("Difficulty", 15, UiKit.CREAM2))
	var keys := Defs.DIFFICULTY.keys()
	var names := []
	for k: String in keys:
		names.append([Defs.DIFFICULTY[k].name])
	var note := UiKit.para("", 15, UiKit.CREAM)
	var pick := {"i": 1}
	var show_note := func(i: int) -> void:
		pick.i = i
		note.text = "%s You start with %s." % [Defs.DIFFICULTY[keys[i]].desc, Defs.money(Defs.DIFFICULTY[keys[i]].money)]
	_page.add_child(UiKit.segmented(names, 1, show_note, true, "Key"))
	_page.add_child(note)
	show_note.call(1)
	_page.add_child(UiKit.spacer(1, 8))
	var go := UiKit.button("Start", func() -> void:
		var n := name_.text.strip_edges()
		Game.start_new(keys[pick.i], n if n != "" else "Ordnance Works"), "Signal", "play")
	go.add_theme_font_size_override("font_size", 19)
	go.custom_minimum_size.y = 50
	_page.add_child(go)
	_page.add_child(UiKit.button("Back", _show_home, "Dark"))
	if not Game.save_info().is_empty():
		_page.add_child(UiKit.para("Your saved game stays until this one is saved over it.", 14, UiKit.CREAM2))


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e.keycode == KEY_ESCAPE:
		_show_home()
