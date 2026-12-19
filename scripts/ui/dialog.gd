class_name Dialog
extends Control
## Centred window over a dimmed screen. Stops time while it is open.

signal closed

var closable := true
var _pauses := false


static func open(parent: Node, content: Control, width := 520.0, pauses := true, can_close := true, look := "Sheet") -> Dialog:
	var d := Dialog.new()
	d.closable = can_close
	d._pauses = pauses
	d.theme = UiKit.theme()
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.05, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(mid)
	var inner := UiKit.panel(content, look)
	if look == "Sheet":
		var sb: StyleBox = UiKit.theme().get_stylebox("panel", "Sheet").duplicate()
		sb.set_content_margin_all(24)
		inner.add_theme_stylebox_override("panel", sb)
	var p := UiKit.panel(inner, "Frame")
	p.add_theme_stylebox_override("panel", UiKit.surface("frame", 36, 14, Vector4(8, 8, 8, 8)))
	p.custom_minimum_size.x = width
	mid.add_child(p)
	parent.add_child(d)
	UiKit.pop_in(d)
	return d


func _enter_tree() -> void:
	if _pauses:
		Game.paused_by_ui += 1


func _exit_tree() -> void:
	if _pauses:
		Game.paused_by_ui = maxi(0, Game.paused_by_ui - 1)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_ESCAPE and closable:
		close()
	get_viewport().set_input_as_handled()


# --------------------------------------------------------------- content ------
static func _head(ic: String, kicker: String, title: String) -> Control:
	var badge := UiKit.panel(UiKit.icon(ic, 28, UiKit.ACCENT), "Accent")
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return UiKit.row([badge, UiKit.col([UiKit.caps(kicker, 13), UiKit.title(title, 25)], 0)], 16)


## Random event with a choice. The player must pick one.
static func event(parent: Node, sim: Sim, ev: Dictionary, world: World) -> void:
	var c := UiKit.col([_head(ev.icon, "Day %d" % (int(sim.day) + 1), ev.title), UiKit.para(ev.text, 17, UiKit.INK)], 16)
	var target := int(sim.event.get("target", 0))
	if sim.buildings.has(target):
		var b: Building = sim.buildings[target]
		c.add_child(UiKit.row([UiKit.pic(b.def_id, 48), UiKit.label(b.def.name, 16, UiKit.INK, false, 600)], 10))
		world.camera.focus(b.center(), 90)
	var d := Dialog.open(parent, c, 560, true, false)
	for i in ev.choices.size():
		var ch: Dictionary = ev.choices[i]
		c.add_child(UiKit.card(UiKit.col([UiKit.label(ch.t, 17, UiKit.INK, false, 600), UiKit.para(ch.d, 15)], 0), func() -> void:
			d.close()
			sim.choose(i), "", 14))


## Opening letter of the campaign.
static func intro(parent: Node, sim: Sim) -> void:
	var first: Dictionary = Company.STAGES[0]
	var c := UiKit.col([_head("star", sim.company, "Spring 1992"), UiKit.para(first.text, 17, UiKit.INK)], 16)
	c.add_child(controls_help())
	c.add_child(UiKit.para("Start with a diesel generator and a garage for the lorries. Place buildings along the road, goods then find their way by themselves. The line at the bottom always tells the next useful step.", 15))
	var d := Dialog.open(parent, c, 600)
	c.add_child(UiKit.button("Start work", d.close, "Primary"))


static func controls_help() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 7)
	for x: Array in [["Turn the view", "Right mouse drag, Alt and left drag, Q and E"], ["Move", "W A S D, or middle mouse drag"], ["Zoom", "Mouse wheel"],
			["Tools", "Keys 1 to 0, H heating pipe"], ["Production sheet", "P"], ["Logistics", "L"], ["Flow of goods, other overlays", "G, O"], ["Open the roofs", "V"], ["Rotate a building", "R"], ["Pause", "Space"], ["Slower, faster", "Comma, period"], ["Cancel or menu", "Esc"], ["Hide the interface", "Tab"], ["Field test", "0. Its own keys are shown there"], ["Save", "F5"], ["Full screen or window", "F11"]]:
		g.add_child(UiKit.label(x[0], 15, UiKit.INK2))
		g.add_child(UiKit.label(x[1], 15, UiKit.INK, false, 600))
	return UiKit.panel(g, "Well")


static func message(parent: Node, ic: String, kicker: String, title: String, text: String) -> void:
	var c := UiKit.col([_head(ic, kicker, title), UiKit.para(text, 15)], 16)
	var d := Dialog.open(parent, c, 560)
	c.add_child(UiKit.button("Continue", d.close, "Primary"))


static func help(parent: Node) -> void:
	var c := UiKit.col([_head("help", "Help", "Controls"), controls_help()], 16)
	c.add_child(UiKit.col([
		UiKit.label("How a factory works", 17, UiKit.INK, true, 600),
		UiKit.para("1.  Buildings may stand anywhere, but they work only when a road passes them.", 15),
		UiKit.para("2.  Goods move by themselves between buildings on the same roads: material to the workshops, finished goods to the dispatch. With Connect you add vehicles or choose the way yourself.", 15),
		UiKit.para("3.  A generator feeds everything around it. Workers need beds, and a canteen keeps them happy.", 15),
		UiKit.para("4.  Crates leave by lorry, guns and vehicles by train. Contracts bring money and reputation, and the company grows with them.", 15),
		UiKit.para("5.  Improve a model under Designs, then test it on your proving ground to earn more for it.", 15)], 6))
	var d := Dialog.open(parent, c, 620)
	c.add_child(UiKit.button("Close", d.close, "Primary"))


## The company has reached its next size.
static func grown(parent: Node, sim: Sim, i: int) -> void:
	var st: Dictionary = Company.STAGES[i]
	var c := UiKit.col([_head("star", sim.company, "%s now" % st.name), UiKit.para(st.text, 17, UiKit.INK)], 16)
	c.add_child(UiKit.label("New for you", 15, UiKit.INK2))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for u: String in Company.opens(i):
		var n: String = Defs.BUILDINGS[u].name if Defs.BUILDINGS.has(u) else (Defs.PRODUCTS[u].name if Defs.PRODUCTS.has(u) else {"zone": "Proving ground", "specs": "Arctic and desert finish"}[u])
		var tex := Defs.thumb(u)
		var im := UiKit.image(tex if tex else Defs.icon("range" if u == "zone" else "arctic"), 46, Color.WHITE if tex else UiKit.ACCENT)
		im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var l := UiKit.label(n, 12, UiKit.INK, false, 600)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(88, 32)
		f.add_child(UiKit.panel(UiKit.col([im, l], 2), "Card"))
	c.add_child(f)
	var d := Dialog.open(parent, c, 760, true, false)
	c.add_child(UiKit.button("Back to work", func() -> void:
		d.close()
		sim.news = -1
		Sfx.play("cash"), "Primary"))


static func pause(parent: Node) -> void:
	var c := UiKit.col([UiKit.row([UiKit.spacer(14, 1), UiKit.caps("Paused", 24, UiKit.CREAM)]), UiKit.spacer(1, 4)], 4)
	var d := Dialog.open(parent, c, 320, true, true, "Plain")
	var add := func(t: String, ic: String, cb: Callable) -> Button:
		var b := UiKit.button(t, cb, "Menu", ic)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		c.add_child(b)
		return b
	add.call("Resume", "play", d.close)
	var save: Button = add.call("Save game", "save", func() -> void: pass)
	save.pressed.connect(func() -> void:
		save.text = "Saved" if Game.save_game() else "Could not save"
		Sfx.play("success", 0.5))
	add.call("Settings", "settings", func() -> void: settings(parent))
	add.call("Controls", "help", func() -> void: help(parent))
	add.call("Home screen", "home", func() -> void: Game.to_menu())


static func settings(parent: Node) -> void:
	var v := SettingsView.new()
	var c := UiKit.col([_head("settings", "Ordnance", "Settings"), v], 18)
	var d := Dialog.open(parent, c, 640)
	c.add_child(UiKit.row([UiKit.button("Restore defaults", func() -> void:
		Settings.reset()
		v.refresh()), UiKit.spacer(), UiKit.button("Done", d.close, "Primary")]))
