class_name Hud
extends Control
## The whole in-game interface: top bar, orders, tool dock, build shelf, right panel, messages.

const DOCK := [
	["build", "Build", "build"], ["link", "Connect", "link"], ["cable", "Power line", "cable"], ["road", "Road", "road"],
	["zone", "Proving ground", "range"], ["demolish", "Demolish", "demolish"], [],
	["logistics", "Logistics", "forklift", KEY_L], ["contracts", "Contracts", "contract"], ["designs", "Designs", "design"], ["workers", "Workers", "workers"], [],
	["field", "Field test", "soldier"],
]

var sim: Sim
var world: World
var tools: Tools
var panel: SidePanel
var panel_id := ""
var _live: Array[Callable] = []
var _timer := 0.0
var _right: Control
var _top_bar: Control
var _bottom: Control
var _orders: VBoxContainer
var _shelf: PanelContainer
var _shelf_body: VBoxContainer
var _category := 0
var _dock := {}
var _dock_panel: Control
var _help: PanelContainer
var _help_label: Label
var _road_bar: PanelContainer   ## shapes and guides of the road tool
var _cursor: PanelContainer
var _cursor_label: Label
var _toasts: VBoxContainer
var _speeds: Array[Button] = []
var _fps: Label
var _seen := {}
var _queue: Array[Callable] = []   ## dialogs wait for the one on screen
var _back_to := ""                ## what to show again after placing a building


func setup(s: Sim, w: World, t: Tools) -> void:
	sim = s
	world = w
	tools = t
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for u: String in sim.unlocked:
		_seen[u] = true
	_build_top()
	_build_orders()
	_build_dock()
	_right = Control.new()
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	add_child(_right)
	_build_messages()
	tools.tool_changed.connect(_on_tool)
	tools.hint.connect(_on_hint)
	tools.picked.connect(_on_picked)
	tools.zone_picked.connect(open_panel.bind("range"))
	tools.link_picked.connect(show_link)
	sim.transport.route_removed.connect(func(id: int) -> void:
		if panel is LinkPanel and panel.id == id:
			close_panel()
		elif panel is Inspector or panel is LogisticsPanel:
			panel.rebuild())
	for changed_: Signal in [sim.transport.route_added, sim.transport.route_changed]:
		changed_.connect(func(_r: Dictionary) -> void:
			if panel is LinkPanel or panel is Inspector or panel is LogisticsPanel:
				panel.rebuild())
	sim.sections.changed.connect(func() -> void:
		if panel is LogisticsPanel:
			panel.rebuild())
	sim.toast.connect(func(kind: String, text: String) -> void: toast(text, kind))
	sim.building_removed.connect(func(b: Building) -> void:
		if panel is Inspector and panel.b == b:
			close_panel())
	sim.building_changed.connect(func(b: Building) -> void:
		if panel is Inspector and panel.b == b:
			panel.rebuild())
	sim.event_fired.connect(func(_e: Dictionary) -> void: _ask_event())
	sim.directive_done.connect(func(_i: int) -> void: _ask_directive())
	sim.orders_changed.connect(_refresh_orders)
	sim.test_finished.connect(_on_test)
	sim.test_started.connect(func() -> void: pass)
	_refresh_orders()
	if not sim.event.is_empty():
		_ask_event()
	if sim.directive_ready:
		_ask_directive()
	if sim.note != "":   # something changed while loading
		Dialog.message(self, "link", "Saved game", "New transport", sim.note)
		sim.note = ""
	if sim.day < 0.1 and Settings.v.hints:
		Dialog.intro(self, sim)


# ============================================================== top bar ======
func _build_top() -> void:
	var bar := PanelContainer.new()
	_top_bar = bar
	bar.theme_type_variation = "TopBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(bar)
	var r := UiKit.row([], 4)
	bar.add_child(r)
	r.add_child(UiKit.button("", func() -> void: Dialog.pause(self), "Ghost", "menu", "Menu (Esc)"))
	var day := UiKit.label("", 19, UiKit.INK, true, 600)
	var sun := UiKit.bar(0, 4)
	var when := UiKit.col([day, sun], 2)
	when.custom_minimum_size.x = 84
	when.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.spacer(6, 1))
	r.add_child(when)
	r.add_child(UiKit.spacer(8, 1))
	_live.append(func() -> void:
		day.text = "Day %d" % (int(sim.day) + 1)
		sun.value = fposmod(sim.day, 1.0))
	var g := ButtonGroup.new()
	for i in 4:
		var b := UiKit.button("", Game.set_speed.bind(i), "Seg", ["pause", "play", "fast", "faster"][i], ["Pause (Space)", "Normal speed", "Double speed", "Four times faster"][i])
		b.toggle_mode = true
		b.button_group = g
		_speeds.append(b)
		r.add_child(b)
	r.add_child(UiKit.spacer(6, 1))
	_roofs = UiKit.button("", _next_roofs, "Seg", "roof", "")
	_roofs.toggle_mode = true
	r.add_child(_roofs)
	_show_roofs()
	r.add_child(UiKit.spacer())
	var mods := UiKit.row([], 6)
	r.add_child(mods)
	var shown := {"k": ""}
	_live.append(func() -> void:
		var k := ""
		for m: Dictionary in sim.mods:
			k += "%s%d" % [m.label, ceili(float(m.until) - sim.day)]
		if sim.demo_until > sim.day:
			k += "demo"
		if k == shown.k:
			return
		shown.k = k
		UiKit.clear(mods)
		for m: Dictionary in sim.mods:
			var left := ceili(float(m.until) - sim.day)
			mods.add_child(UiKit.tag("%s, %d %s" % [m.label, left, "day" if left == 1 else "days"], UiKit.WARN))
		if sim.demo_until > sim.day:
			mods.add_child(UiKit.tag("Delegation waits for a test", UiKit.ACCENT)))
	r.add_child(UiKit.spacer(8, 1))
	_chip(r, "money", "Cash", "finance", 124, func() -> Array:
		if sim.sandbox:
			return ["Unlimited", UiKit.INK, "Cash"]
		var y := FinancePanel.total(sim.ledger_prev) - float(sim.ledger_prev.get("Construction", 0.0)) - float(sim.ledger_prev.get("Rewards", 0.0))
		return [Defs.money(sim.money), UiKit.BAD if sim.money < 0 else UiKit.INK, ("%s%s a day" % ["+" if y >= 0 else "", Defs.money(y)]) if not sim.ledger_prev.is_empty() else "Cash"],
		"Cash, and yesterday's result from normal business")
	_chip(r, "power", "Power", "power", 112, func() -> Array:
		return ["%d / %d" % [roundi(sim.power_demand), roundi(sim.power_supply)], UiKit.BAD if sim.power_demand > sim.power_supply + 0.5 else UiKit.INK, "Power, MW"],
		"Power needed and power produced")
	_chip(r, "workers", "Workers", "workers", 112, func() -> Array:
		return ["%d / %d" % [sim.workforce, sim.jobs()], UiKit.BAD if sim.workforce < sim.jobs() else UiKit.INK, "Workers"],
		"People you employ and jobs to fill")
	_chip(r, "morale", "Morale", "workers", 92, func() -> Array:
		return ["%d%%" % roundi(sim.morale), UiKit.BAD if sim.morale < 35 else UiKit.INK, "Morale"], "Happy workers produce more")
	_chip(r, "trust", "Trust", "contracts", 84, func() -> Array:
		return [str(roundi(sim.trust)), UiKit.BAD if sim.trust < 20 else UiKit.INK, "Trust"], "Government trust. Higher trust means better paid contracts")
	_chip(r, "research", "Research", "designs", 96, func() -> Array:
		return ["Unlimited" if sim.sandbox else str(int(sim.rp)), UiKit.INK, "Research"], "Points to improve your models")


func _chip(into: Control, ic: String, name_: String, target: String, width: float, getter: Callable, tip: String) -> void:
	var v := UiKit.label("", 18, UiKit.INK, true, 600)
	var n := UiKit.label(name_, 13, UiKit.INK2)
	var c := UiKit.card(UiKit.row([UiKit.icon(ic, 22, UiKit.INK2), UiKit.col([v, n], -3)], 8), func() -> void:
		if target == "power":
			use_tool("cable")
		else:
			toggle_panel(target), "Ghost", 8, tip)
	c.custom_minimum_size.x = width
	into.add_child(c)
	_live.append(func() -> void:
		var x: Array = getter.call()
		v.text = x[0]
		v.add_theme_color_override("font_color", x[1])
		n.text = x[2])


const ROOFS := ["Roofs open when you come close (V)", "Roofs always open (V)", "Roofs always closed (V)"]
var _roofs: Button


func _next_roofs() -> void:
	world.cutaway = (world.cutaway + 1) % 3
	_show_roofs()
	toast(ROOFS[world.cutaway].trim_suffix(" (V)"))


func _show_roofs() -> void:
	_roofs.tooltip_text = ROOFS[world.cutaway]
	_roofs.set_pressed_no_signal(world.cutaway == 1)
	_roofs.modulate.a = 0.45 if world.cutaway == 2 else 1.0


# =============================================================== orders ======
func _build_orders() -> void:
	_orders = UiKit.col([], 10)
	_orders.position = Vector2(14, 76)
	_orders.custom_minimum_size.x = 312
	_orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_orders)


var _orders_dirty := false


func _refresh_orders() -> void:
	if not _orders_dirty:
		_orders_dirty = true
		_do_refresh_orders.call_deferred()


func _do_refresh_orders() -> void:
	_orders_dirty = false
	UiKit.clear(_orders)
	_goal_live.clear()
	if sim.sandbox:
		_orders.add_child(_sandbox_card())
	elif sim.directive < Defs.DIRECTIVES.size():
		_orders.add_child(_directive_card())
	if not sim.orders.is_empty():
		var c := UiKit.col([UiKit.label("Contracts", 14, UiKit.INK2)], 8)
		for o: Dictionary in sim.orders:
			var it: Dictionary = o.items[0]
			var left := UiKit.label("", 13, UiKit.INK2)
			var bar := UiKit.bar(float(it.done) / float(it.need), 5)
			var txt := UiKit.col([UiKit.row([UiKit.label(Defs.item_name(Defs.make_key(it.base, it.spec)), 15, UiKit.INK, false, 600), UiKit.spacer(), UiKit.label("%d / %d" % [it.done, it.need], 14, UiKit.INK, true, 500)]), bar, left], 3)
			txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.add_child(UiKit.row([UiKit.image(Defs.thumb(it.base), 40), txt], 10))
			_goal_live.append(func() -> void:
				var d := float(o.deadline) - sim.day
				left.text = "%.1f days left, %s" % [maxf(0, d), o.client]
				left.add_theme_color_override("font_color", UiKit.BAD if d < 1.5 else UiKit.INK2))
		var p := UiKit.panel(c)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				open_panel("contracts"))
		UiKit.mute(c)
		_orders.add_child(p)
	for x in _goal_live:
		x.call()


var _goal_live: Array[Callable] = []


## Sandbox: the few switches that help to try things out.
func _sandbox_card() -> Control:
	var c := UiKit.col([UiKit.title("Sandbox", 20)], 8)
	var fill := UiKit.button("Fill all stocks", func() -> void:
		sim.fill_stocks()
		toast("Every building has material for a while", "good"), "", "box", "Gives every production building its materials")
	var row := [fill]
	var light := UiKit.button("Next time of day", func() -> void:
		for x: float in [0.3, 0.45, 0.74, 0.97]:
			if x > world.land.clock + 0.02:
				world.land.clock = x
				return
		world.land.clock = 0.3, "", "clock", "Morning, noon, evening, night")
	var ev := UiKit.button("Random event", func() -> void:
		sim.fire_event(Defs.EVENTS.pick_random().id), "", "star")
	if Landscape.TIME_PASSES:
		row.append(light)
	else:
		light.free()
	for b: Button in row + [ev]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		c.add_child(b)
	return UiKit.panel(c)


func _directive_card() -> Control:
	var d: Dictionary = Defs.DIRECTIVES[sim.directive]
	var kicker := UiKit.label("Directive %d of %d" % [sim.directive + 1, Defs.DIRECTIVES.size()], 14, UiKit.INK2)
	var name_ := UiKit.title(d.title, 20)
	var top := UiKit.col([kicker, name_], 0)
	top.tooltip_text = d.brief
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	var c := UiKit.col([top], 8)
	var hint := UiKit.para("", 14, UiKit.INK)
	var box := UiKit.panel(hint, "Accent")
	var list := UiKit.col([], 2)
	c.add_child(list)
	var rows := []
	for i in d.goals.size():
		var g: Dictionary = d.goals[i]
		var ic := UiKit.icon("check", 16, UiKit.GOOD)
		var t := UiKit.label(g.t, 15)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := UiKit.label("", 14, UiKit.INK2, true, 500)
		list.add_child(UiKit.card(UiKit.row([ic, t, n], 8), _go_to_goal.bind(g), "Ghost", 6, g.h))
		rows.append([ic, t, n, g])
	if Settings.v.hints:
		c.add_child(box)
	c.add_child(UiKit.stat_row("Reward", Defs.money(d.reward), UiKit.GOOD))
	_goal_live.append(func() -> void:
		if sim.directive >= Defs.DIRECTIVES.size() or Defs.DIRECTIVES[sim.directive] != d:
			return
		var current := -1
		for i in rows.size():
			var have := sim.goal_progress(i)
			var need := int(rows[i][3].n)
			var ok := have >= need
			if not ok and current < 0:
				current = i
			rows[i][0].texture = Defs.icon("check") if ok else World.dot_texture()
			rows[i][0].modulate = UiKit.GOOD if ok else (UiKit.ACCENT if i == current else Color("c5ccca"))
			rows[i][1].add_theme_color_override("font_color", UiKit.INK3 if ok else UiKit.INK)
			rows[i][2].text = "" if ok or need == 1 else "%d / %d" % [have, need]
		hint.text = rows[current][3].h if current >= 0 else "All done. Well played."
		box.visible = current >= 0)
	return UiKit.panel(c)


## Clicking a goal opens the tool or screen that completes it.
func _go_to_goal(g: Dictionary) -> void:
	match g.k:
		"build":
			if sim.count_def(g.a) == 0:
				for i in Defs.CATEGORIES.size():
					if g.a in Defs.BUILD_ORDER[Defs.CATEGORIES[i][0]]:
						_category = i
				_open_shelf()
				_back_to = "shelf"
				tools.set_mode("build", g.a)
			else:
				_show_building(g.a)
		"powered":
			use_tool("cable")
		"route":
			use_tool("link")
		"road":
			use_tool("road")
		"zone":
			use_tool("zone")
		"test":
			open_panel("range")
		"certify":
			open_panel("designs")
		"make", "deliver":
			for id: String in Defs.BUILDINGS:
				if g.a in Defs.BUILDINGS[id].get("recipes", []):
					_show_building(id)


func _show_building(def_id: String) -> void:
	var b := sim.first_of(def_id)
	if b:
		world.camera.focus(b.center(), minf(world.camera.dist, 110))
		world.select(b.id)
		_on_picked(b)


# ================================================================= dock ======
func _build_dock() -> void:
	var wrap := UiKit.col([], 10)
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_bottom = -14
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wrap)
	_bottom = wrap
	_help_label = UiKit.label("", 15)
	_help = UiKit.panel(UiKit.row([UiKit.icon("info", 18, UiKit.ACCENT), _help_label, UiKit.label("Esc to stop", 14, UiKit.INK2)], 10))
	_help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_help.visible = false
	UiKit.mute(_help)   # one can click through it
	wrap.add_child(_help)
	_road_bar = UiKit.panel(null)
	_road_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_road_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_road_bar.visible = false
	wrap.add_child(_road_bar)
	_build_road_bar()
	_shelf_body = UiKit.col([], 10)
	_shelf = UiKit.panel(_shelf_body)
	_shelf.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shelf.mouse_filter = Control.MOUSE_FILTER_STOP
	_shelf.visible = false
	wrap.add_child(_shelf)
	var r := UiKit.row([], 2)
	var dock := UiKit.panel(r)
	var sb: StyleBoxFlat = UiKit.theme().get_stylebox("panel", "PanelContainer").duplicate()
	sb.set_content_margin_all(6)
	dock.add_theme_stylebox_override("panel", sb)
	dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dock.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.add_child(dock)
	_dock_panel = dock
	var n := 0
	for d: Array in DOCK:
		if d.is_empty():
			r.add_child(VSeparator.new())
			continue
		if d.size() < 4:
			n += 1
		var b := UiKit.button(d[1], _dock_pressed.bind(d[0]), "Tool", d[2], "Key %d" % (n % 10) if d.size() < 4 else "Key " + OS.get_keycode_string(d[3]))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_font_size_override("font_size", 14)
		b.custom_minimum_size = Vector2(80, 62)
		b.toggle_mode = true
		_dock[d[0]] = b
		r.add_child(b)
	_live.append(func() -> void:
		var z: Button = _dock.zone
		z.disabled = not sim.unlock("zone")
		z.tooltip_text = "Available after directive 3" if z.disabled else "Key 5"
		var c: Button = _dock.contracts
		c.text = "Contracts" if sim.offers.is_empty() else "Contracts (%d)" % sim.offers.size())


## Free space a right panel must leave at the bottom: none when it fits beside the dock.
func panel_floor(left: float) -> float:
	return 14.0 if _dock_panel.get_global_rect().end.x < left - 2.0 else 116.0


func _dock_pressed(id: String) -> void:
	match id:
		"build":
			var was := _shelf.visible or tools.mode == "build"
			_back_to = ""
			tools.set_mode("")
			if was:
				_close_shelf()
			else:
				_open_shelf()
		"zone":
			if sim.zones.is_empty():
				use_tool("zone")
			else:
				toggle_panel("range")
		"contracts", "designs", "workers", "field", "logistics":
			toggle_panel(id)
		_:
			if tools.mode == id:
				tools.set_mode("")
			else:
				use_tool(id)
	_sync_dock()


func _sync_dock() -> void:
	for id: String in _dock:
		var on := tools.mode == id or panel_id == id or (id == "logistics" and panel_id == "link")
		if id == "build":
			on = _shelf.visible or tools.mode == "build"
		elif id == "zone":
			on = on or panel_id == "range"
		_dock[id].set_pressed_no_signal(on)


func use_tool(id: String) -> void:
	if id == "zone" and not sim.unlock("zone"):
		return
	_back_to = ""
	_close_shelf()
	tools.set_mode(id)


## The Connect tool, with the first building already chosen.
func use_link(from: Building) -> void:
	use_tool("link")
	tools.start_link(from)


func _build_road_bar() -> void:
	var shapes := UiKit.segmented(RoadTool.SHAPES, RoadTool.shape, func(i: int) -> void: tools.road.set_shape(i), false)
	var guides := UiKit.button("Guides", func() -> void: tools.road.set_guides(not RoadTool.guides), "Seg", "magnet", "Snap to round angles, to other roads and to lines that go on from them")
	guides.toggle_mode = true
	var back := UiKit.button("Undo", func() -> void: tools.road.undo(), "Seg", "undo", "Take back the last piece, Ctrl+Z")
	_road_bar.add_child(UiKit.row([shapes, VSeparator.new(), guides, back], 8))
	var sync := func() -> void:
		for i in shapes.get_child_count():
			shapes.get_child(i).set_pressed_no_signal(i == RoadTool.shape)
		guides.set_pressed_no_signal(RoadTool.guides)
		back.disabled = not tools.road.can_undo()
		if tools.mode == "road":
			_help_label.text = RoadTool.HELP[RoadTool.shape] + RoadTool.KEYS
	tools.road.changed.connect(sync)
	tools.tool_changed.connect(func(_m: String) -> void: sync.call())
	sync.call()


func _open_shelf() -> void:
	if panel:
		close_panel()
	_shelf.visible = true
	_fill_shelf()
	_sync_dock()


func _close_shelf() -> void:
	_shelf.visible = false
	_sync_dock()


func _fill_shelf() -> void:
	UiKit.clear(_shelf_body)
	var tabs := []
	for c: Array in Defs.CATEGORIES:
		tabs.append([c[1]])
	var seg := UiKit.segmented(tabs, _category, func(i: int) -> void:
		_category = i
		_fill_shelf.call_deferred(), false)
	_shelf_body.add_child(seg)
	var r := UiKit.row([], 8)
	for id: String in Defs.BUILD_ORDER[Defs.CATEGORIES[_category][0]]:
		r.add_child(build_card(id, 84))
	_shelf_body.add_child(r)
	for id: String in Defs.BUILD_ORDER[Defs.CATEGORIES[_category][0]]:
		if sim.unlock(id):
			_seen[id] = true


## Card that starts placing a building.
func build_card(id: String, size_: int) -> Control:
	var d: Dictionary = Defs.BUILDINGS[id]
	var open := sim.unlock(id)
	var im := UiKit.image(Defs.thumb(id), size_, Color.WHITE if open else Color(0.2, 0.25, 0.3, 0.35))
	im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var n := UiKit.label(d.name, 14 if size_ > 70 else 13, UiKit.INK if open else UiKit.INK3, false, 600)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size = Vector2(size_ + 16, 38)
	var p := UiKit.label(Defs.money(d.cost), 14, UiKit.INK2, true, 500)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c := UiKit.col([im, n, p], 2)
	var tip := "%s\n%s" % [d.desc, d.mech] if d.mech != "" else str(d.desc)
	if d.workers > 0 or d.power > 0:
		tip += "\n%d workers, %d MW" % [d.workers, d.power]
	if not open:
		p.text = "Directive %d" % _unlock_step(id)
		tip = "%s\nUnlocks after directive %d" % [d.desc, _unlock_step(id)]
	elif not _seen.has(id):
		p.text = "New, " + p.text
		p.add_theme_color_override("font_color", UiKit.ACCENT)
	var card := UiKit.card(c, func() -> void:
		_back_to = "range" if d.cat == "range" else "shelf"
		tools.set_mode("build", id), "", 6, tip)
	card.get_meta("btn").disabled = not open
	return card


func _unlock_step(id: String) -> int:
	for i in Defs.DIRECTIVES.size():
		if id in Defs.DIRECTIVES[i].unlock:
			return i + 1
	return 0


# ========================================================== right panel ======
func _show(p: SidePanel, id: String) -> void:
	close_panel()
	if _shelf.visible:
		_close_shelf()
	panel = p
	panel_id = id
	_right.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -SidePanel.WIDTH - 14
	p.offset_right = -14
	p.offset_top = 76
	p.offset_bottom = -116
	_sync_dock()


func open_panel(id: String) -> void:
	if panel_id == id:
		return
	_back_to = ""
	if tools.mode != "":
		tools.set_mode("")
	world.select(0)
	var p: SidePanel
	match id:
		"contracts":
			p = ContractsPanel.new()
		"designs":
			p = DesignsPanel.new()
		"workers":
			p = PeoplePanel.new()
		"range":
			p = RangePanel.new()
		"field":
			p = FieldPanel.new()
		"logistics":
			p = LogisticsPanel.new()
		_:
			p = FinancePanel.new()
	_show(p, id)
	p.setup(self)


func toggle_panel(id: String) -> void:
	if panel_id == id:
		close_panel()
	else:
		open_panel(id)


func close_panel() -> void:
	if panel == null:
		return
	if panel is Inspector:
		world.select(0)
	world.yard.mark(false)
	panel.queue_free()
	panel = null
	panel_id = ""
	_sync_dock()


func _on_picked(b: Building) -> void:
	if b == null:
		if panel is Inspector or panel is LinkPanel:
			close_panel()
		return
	var p := Inspector.new()
	_show(p, "inspector")
	p.show_building(b, self)
	world.select(b.id)


## The panel of one connection.
func show_link(id: int) -> void:
	if not sim.transport.routes.has(id):
		return
	if tools.mode != "":
		tools.set_mode("")
	world.select(0)
	var p := LinkPanel.new()
	_show(p, "link")
	p.show_route(id, self)


## On the ground only the messages stay on the screen.
func start_field(who: String, place: String, along: Array) -> void:
	if world.field:
		return
	if tools.mode != "":
		tools.set_mode("")
	close_panel()
	_close_shelf()
	FieldMode.new().begin(self, who, place, along)


func set_field(on: bool) -> void:
	for c: Control in [_top_bar, _bottom, _orders, _right]:
		c.visible = not on
	_toasts.offset_top = 16 if on else 76


func watch_test() -> void:
	world.watch_test()


# ============================================================= messages ======
func _build_messages() -> void:
	_toasts = UiKit.col([], 8)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = 76
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_cursor_label = UiKit.label("", 15, Color("f1f3f0"), false, 600)
	_cursor = UiKit.panel(_cursor_label, "Toast")
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.visible = false
	add_child(_cursor)
	_fps = UiKit.label("", 14, UiKit.INK2, true)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_fps.position += Vector2(14, -14)
	add_child(_fps)


func toast(text: String, kind := "info") -> void:
	for t in _toasts.get_children():
		if t.get_meta("text", "") == text:
			return
	while _toasts.get_child_count() >= 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var col: Color = {"good": Color("7fd6a0"), "bad": Color("ff9d8f")}.get(kind, Color("a9c3ff"))
	var l := UiKit.label(text, 15, Color("f1f3f0"), false, 600)
	var p := UiKit.panel(UiKit.row([UiKit.icon({"good": "check", "bad": "warn"}.get(kind, "info"), 18, col), l], 10), "Toast")
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.set_meta("text", text)
	UiKit.mute(p)
	_toasts.add_child(p)
	UiKit.pop_in(p)
	Sfx.play("alert" if kind == "bad" else "success", 0.4)
	var tw := p.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func _on_hint(text: String, ok: bool) -> void:
	_cursor.visible = text != ""
	_cursor_label.text = text
	_cursor_label.add_theme_color_override("font_color", Color("f1f3f0") if ok else Color("ffb3a7"))
	_cursor.reset_size()


func _on_tool(mode: String) -> void:
	_help.visible = mode != "" and Settings.v.hints
	_road_bar.visible = mode == "road"
	if mode != "":   # a connection joins two sections
		world.yard.mark(mode == "link")
	elif panel == null:
		world.yard.mark(false)
	_help_label.text = RoadTool.HELP[RoadTool.shape] + RoadTool.KEYS if mode == "road" else Tools.HELP.get(mode, "")
	if mode != "":
		close_panel()
		_shelf.visible = false
		if mode == "build":
			_help_label.text = "%s.  %s" % [Defs.BUILDINGS[tools.def_id].name, Tools.HELP.build]
	elif _back_to != "":
		var to := _back_to
		_back_to = ""
		if to == "range":
			open_panel("range")
		else:
			_open_shelf()
	_sync_dock()


func _on_test(r: Dictionary) -> void:
	if r.is_empty():
		return
	var n: String = Defs.PRODUCTS[r.base].name
	if r.ok:
		toast("%s passed. +%d research%s" % [n, roundi(r.rp), ", improvements certified" if r.certified else ""], "good")
	else:
		toast("%s test failed. +%d research. Fix reliability or try again" % [n, roundi(r.rp)], "bad")
	if r.demo:
		toast("The delegation loved it. +$90,000", "good")


# -------------------------------------------------------------- dialogs ------
func _enqueue(c: Callable) -> void:
	_queue.append(c)


func _ask_event() -> void:
	_enqueue(func() -> void:
		if not sim.event.is_empty():
			Sfx.play("alert", 0.7)
			Dialog.event(self, sim, sim.event_def(), world))


func _ask_directive() -> void:
	_enqueue(func() -> void:
		if sim.directive_ready:
			Sfx.play("success")
			Dialog.directive(self, sim))


func has_dialog() -> bool:
	for c in get_children():
		if c is Dialog and not c.is_queued_for_deletion():
			return true
	return false


# ================================================================ frame ======
func _process(dt: float) -> void:
	if _cursor.visible:
		var m := tools.mouse
		var s := get_viewport_rect().size
		_cursor.position = Vector2(minf(m.x + 20, s.x - _cursor.size.x - 8), minf(m.y + 18, s.y - _cursor.size.y - 8))
		if get_viewport().gui_get_hovered_control() != null:
			_cursor.modulate.a = 0.0
		else:
			_cursor.modulate.a = 1.0
	if not _queue.is_empty() and not has_dialog() and world.field == null:
		_queue.pop_front().call()
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 0.2
	for c in _live:
		c.call()
	for c in _goal_live:
		c.call()
	if panel:
		panel.tick()
	for i in 4:
		_speeds[i].set_pressed_no_signal(i == Game.speed)
	_fps.visible = Settings.v.show_fps
	_fps.text = "%d fps" % Engine.get_frames_per_second()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or world.field:
		return
	var k: int = e.keycode
	if k >= KEY_0 and k <= KEY_9:
		var ids := DOCK.filter(func(d: Array) -> bool: return d.size() == 3)
		var id: String = ids[(k - KEY_1 + 10) % 10][0]
		if not _dock[id].disabled:
			_dock_pressed(id)
			Sfx.play("click", 0.6)
		return
	match k:
		KEY_ESCAPE:
			if tools.mode != "":
				_back_to = ""
				tools.set_mode("")
			elif _shelf.visible:
				_close_shelf()
			elif panel:
				close_panel()
			else:
				Dialog.pause(self)
		KEY_SPACE:
			Game.toggle_pause()
		KEY_COMMA:
			Game.set_speed(maxi(0, Game.speed - 1))
		KEY_PERIOD:
			Game.set_speed(mini(3, Game.speed + 1))
		KEY_TAB:
			visible = not visible
		KEY_V:
			_next_roofs()
		KEY_L:
			_dock_pressed("logistics")
		KEY_F1:
			Dialog.help(self)
		KEY_F5:
			toast("Game saved" if Game.save_game() else "Could not save", "good")
		_:
			return
	get_viewport().set_input_as_handled()
