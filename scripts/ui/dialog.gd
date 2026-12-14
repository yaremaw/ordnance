class_name Dialog
extends Control
## Centred window over a dimmed screen. Stops time while it is open.

signal closed

var closable := true
var _pauses := false


static func open(parent: Node, content: Control, width := 520.0, pauses := true, can_close := true) -> Dialog:
	var d := Dialog.new()
	d.closable = can_close
	d._pauses = pauses
	d.theme = UiKit.theme()
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.09, 0.12, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(mid)
	var p := UiKit.panel(content)
	var sb: StyleBoxFlat = UiKit.theme().get_stylebox("panel", "PanelContainer").duplicate()
	sb.set_content_margin_all(26)
	p.add_theme_stylebox_override("panel", sb)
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
	return UiKit.row([badge, UiKit.col([UiKit.label(kicker, 14, UiKit.INK2), UiKit.title(title, 25)], 0)], 16)


## Random event with a choice. The player must pick one.
static func event(parent: Node, sim: Sim, ev: Dictionary, world: World) -> void:
	var c := UiKit.col([_head(ev.icon, "Day %d" % (int(sim.day) + 1), ev.title), UiKit.para(ev.text, 17, UiKit.INK)], 16)
	var target := int(sim.event.get("target", 0))
	if sim.buildings.has(target):
		var b: Building = sim.buildings[target]
		c.add_child(UiKit.row([UiKit.image(Defs.thumb(b.def_id), 48), UiKit.label(b.def.name, 16, UiKit.INK, false, 600)], 10))
		world.camera.focus(b.center(), 90)
	var d := Dialog.open(parent, c, 560, true, false)
	for i in ev.choices.size():
		var ch: Dictionary = ev.choices[i]
		c.add_child(UiKit.card(UiKit.col([UiKit.label(ch.t, 17, UiKit.INK, false, 600), UiKit.para(ch.d, 15)], 0), func() -> void:
			d.close()
			sim.choose(i), "", 14))


## Opening letter of the campaign.
static func intro(parent: Node, sim: Sim) -> void:
	var first: Dictionary = Defs.DIRECTIVES[0]
	var c := UiKit.col([_head("star", sim.company, "Welcome, director"), UiKit.para(first.brief, 17, UiKit.INK)], 16)
	c.add_child(controls_help())
	c.add_child(UiKit.para("Your orders are on the left. Click one to see where to start.", 15))
	var d := Dialog.open(parent, c, 600)
	c.add_child(UiKit.button("Start work", d.close, "Primary"))


static func controls_help() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 7)
	for x: Array in [["Turn the view", "Right mouse drag, Alt and left drag, Q and E"], ["Move", "W A S D, or middle mouse drag"], ["Zoom", "Mouse wheel"],
			["Tools", "Keys 1 to 0"], ["Logistics", "L"], ["Open the roofs", "V"], ["Rotate a building", "R"], ["Pause", "Space"], ["Slower, faster", "Comma, period"], ["Cancel or menu", "Esc"], ["Hide the interface", "Tab"], ["Field test", "0. Its own keys are shown there"], ["Save", "F5"], ["Full screen or window", "F11"]]:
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
		UiKit.para("1.  A Raw Materials Yard buys steel, chemicals or electronics.", 15),
		UiKit.para("2.  Connect two buildings and a forklift carries goods between them. Heavy goods and long ways need bigger vehicles. A Warehouse collects and hands out everything.", 15),
		UiKit.para("3.  Every building needs power, by power line, and workers, from the Workers screen.", 15),
		UiKit.para("4.  Crates leave by truck. Guns and vehicles leave by train. Ships sail away.", 15),
		UiKit.para("5.  Improve a model under Designs, then test it on your proving ground to earn more for it.", 15)], 6))
	var d := Dialog.open(parent, c, 620)
	c.add_child(UiKit.button("Close", d.close, "Primary"))


## Reward and next orders.
static func directive(parent: Node, sim: Sim) -> void:
	var i := sim.directive
	var dir: Dictionary = Defs.DIRECTIVES[i]
	var c := UiKit.col([_head("check", "Directive %d complete" % (i + 1), dir.title)], 16)
	c.add_child(UiKit.row([UiKit.icon("money", 22, UiKit.GOOD), UiKit.label(Defs.money(dir.reward), 24, UiKit.GOOD, true, 600), UiKit.spacer(20, 1), UiKit.icon("trust", 22, UiKit.ACCENT), UiKit.label("Trust +6", 18, UiKit.ACCENT, true, 600)]))
	if not dir.unlock.is_empty():
		c.add_child(UiKit.label("Now available", 15, UiKit.INK2))
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 8)
		f.add_theme_constant_override("v_separation", 8)
		for u: String in dir.unlock:
			var n := ""
			if Defs.BUILDINGS.has(u):
				n = Defs.BUILDINGS[u].name
			elif Defs.PRODUCTS.has(u):
				n = Defs.PRODUCTS[u].name
			elif u == "zone":
				n = "Proving ground"
			elif u == "specs":
				n = "Arctic and desert finish"
			var tex := Defs.thumb(u)
			var im := UiKit.image(tex if tex else Defs.icon("range" if u == "zone" else "arctic"), 54, Color.WHITE if tex else UiKit.ACCENT)
			im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var l := UiKit.label(n, 13, UiKit.INK, false, 600)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.custom_minimum_size = Vector2(96, 36)
			f.add_child(UiKit.panel(UiKit.col([im, l], 2), "Card"))
		c.add_child(f)
	c.add_child(HSeparator.new())
	var last := i + 1 >= Defs.DIRECTIVES.size()
	if last:
		c.add_child(UiKit.title("The campaign is complete", 19))
		c.add_child(UiKit.para("From rifles in a shed to a warship in the bay, in %d days. Contracts keep coming for as long as you want to run the place." % int(sim.day), 16, UiKit.INK))
	else:
		c.add_child(UiKit.label("Next directive", 15, UiKit.INK2))
		c.add_child(UiKit.title(Defs.DIRECTIVES[i + 1].title, 19))
		c.add_child(UiKit.para(Defs.DIRECTIVES[i + 1].brief, 16, UiKit.INK))
	var d := Dialog.open(parent, c, 600, true, false)
	c.add_child(UiKit.button("Keep building" if last else "Accept", func() -> void:
		d.close()
		sim.claim_directive()
		Sfx.play("cash"), "Primary"))


static func pause(parent: Node) -> void:
	var c := UiKit.col([UiKit.title("Paused", 26), UiKit.spacer(1, 6)], 6)
	var d := Dialog.open(parent, c, 340)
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
