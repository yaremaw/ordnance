class_name Hud
extends Control
## The whole in-game interface: top bar, orders, tool dock, build shelf, right panel, messages. What it knows about the
## plant beyond plain numbers comes from PlantFacts, what lies over the plant is drawn by ChainView.

const DOCK := [
	["build", "Build", "build"], ["link", "Connect", "link"], ["cable", "Power line", "cable"], ["pipe", "Heating", "pipe", KEY_H], ["road", "Road", "road"], ["rail", "Railway", "rail", KEY_T],
	["zone", "Test range", "range"], ["demolish", "Demolish", "demolish"], [],
	["production", "Production", "production", KEY_P], ["logistics", "Logistics", "forklift", KEY_L], ["contracts", "Contracts", "contract"], ["designs", "Designs", "design"], ["workers", "Workers", "workers"], [],
	["field", "Field test", "soldier"],
]
const ABOUT := {"build": "Build halls, stores and services", "link": "Connect two buildings with vehicles", "cable": "Draw a power line", "pipe": "Lay a heating pipe from a Boiler House",
	"road": "Draw roads", "rail": "Lay tracks for the works railway", "zone": "Proving ground for live tests", "demolish": "Take something down, half the price comes back", "production": "Flow sheet of every product: what is made, what is missing",
	"logistics": "Sections, connections and vehicles", "contracts": "Orders from clients", "designs": "Improve your models", "workers": "Hire, pay and morale", "field": "Try your products yourself"}

var sim: Sim
var world: World
var tools: Tools
var panel: SidePanel
var panel_id := ""
var facts: PlantFacts
var chain: ChainView             ## overlays in the world
var flow: ProductionView         ## the flow sheet, null while it is closed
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
	for u: String in Defs.BUILDINGS:
		if sim.unlock(u):
			_seen[u] = true
	facts = PlantFacts.new(sim)
	chain = ChainView.new()
	world.add_child(chain)
	chain.setup(world, facts)
	add_child(OverlayTags.new(chain))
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
	sim.pipes_changed.connect(func() -> void:
		if panel is Inspector:
			panel.rebuild())
	sim.event_fired.connect(func(_e: Dictionary) -> void: _ask_event())
	sim.grown.connect(func(_i: int) -> void: _ask_growth())
	sim.orders_changed.connect(_refresh_orders)
	sim.test_finished.connect(_on_test)
	sim.test_started.connect(func() -> void: pass)
	_refresh_orders()
	if not sim.event.is_empty():
		_ask_event()
	if sim.news >= 0:
		_ask_growth()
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
	bar.resized.connect(func() -> void: r.add_theme_constant_override("separation", 4 if bar.size.x > 1300.0 else 2))
	r.add_child(UiKit.button("", func() -> void: Dialog.pause(self), "Dark", "menu", "Menu (Esc)"))
	var day := UiKit.label("", 18, UiKit.CREAM, true, 600)
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sun := UiKit.bar(0, 3, UiKit.LAMP_WARN)
	sun.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.12), 0, 0, UiKit.LINE, Vector4.ZERO))
	var when := UiKit.col([day, sun], 2)
	when.custom_minimum_size.x = 78
	when.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.panel(when, "Gauge"))
	r.add_child(UiKit.spacer(4, 1))
	_live.append(func() -> void:
		day.text = "Day %d" % (int(sim.day) + 1)
		sun.value = fposmod(sim.day, 1.0))
	var g := ButtonGroup.new()
	for i in 4:
		var b := UiKit.button("", Game.set_speed.bind(i), "Key", ["pause", "play", "fast", "faster"][i], ["Pause (Space)", "Normal speed", "Double speed  (, slower  . faster)", "Four times faster"][i])
		b.toggle_mode = true
		b.button_group = g
		_speeds.append(b)
		r.add_child(b)
	r.add_child(UiKit.spacer(10, 1))
	for o: Array in [["goods", "goods", "Flow of goods (G)\nWho sends what to whom. Red: the receiver waits for it."], ["power", "power", "Power (O goes on to the next)\nWho has power and how much each building needs."],
			["heat", "heat", "Heating\nWhat a Boiler House keeps warm."], ["wear", "wear", "Wear\nCondition of the machines."], ["sections", "sections", "Sections\nThe parts of the plant."]]:
		var b := UiKit.button("", chain.set_mode.bind(o[0]), "Key", o[1], o[2])
		b.toggle_mode = true
		_lays[o[0]] = b
		r.add_child(b)
	chain.changed.connect(func() -> void:
		for k: String in _lays:
			_lays[k].set_pressed_no_signal(chain.mode == k))
	_roofs = UiKit.button("", _next_roofs, "Key", "roof", "")
	_roofs.toggle_mode = true
	r.add_child(_roofs)
	_show_roofs()
	r.add_child(UiKit.spacer())
	_chip(r, "money", "Cash", "finance", 126, func() -> Array:
		if sim.sandbox:
			return ["Unlimited", false, "Cash"]
		var y := FinancePanel.total(sim.ledger_prev) - float(sim.ledger_prev.get("Construction", 0.0)) - float(sim.ledger_prev.get("Rewards", 0.0))
		return [Defs.money(sim.money), sim.money < 0, ("%s%s a day" % ["+" if y >= 0 else "", Defs.money(y)]) if not sim.ledger_prev.is_empty() else "Cash"],
		"Cash, and yesterday's result from normal business\nClick for Finance")
	_chip(r, "power", "Power", "power", 112, func() -> Array:
		return ["%d / %d" % [roundi(sim.power_demand), roundi(sim.power_supply)] if sim.power_supply < 10000.0 else "%.1f / %.1f" % [sim.power_demand / 1000.0, sim.power_supply / 1000.0], sim.power_demand > sim.power_supply + 0.5, "Power, kW" if sim.power_supply < 10000.0 else "Power, MW"],
		"Power needed and power produced\nClick to show it in the plant")
	_chip(r, "workers", "Workers", "workers", 112, func() -> Array:
		return ["%d / %d" % [sim.workforce, sim.jobs()], sim.workforce < sim.jobs(), "Workers"],
		"People you employ and jobs to fill\nClick to hire")
	_chip(r, "morale", "Morale", "workers", 88, func() -> Array:
		return ["%d%%" % roundi(sim.morale), sim.morale < 35, "Morale"], "Happy workers produce more")
	_chip(r, "trust", "Reputation", "contracts", 92, func() -> Array:
		return [str(roundi(sim.trust)), sim.trust < 10, "Reputation"], "What customers think of you. A better name brings better paid contracts and lets the company grow")
	_chip(r, "research", "Research", "designs", 96, func() -> Array:
		return ["Unlimited" if sim.sandbox else str(int(sim.rp)), false, "Research"], "Points to improve your models")


var _lays := {}              ## overlay -> its button


## An instrument: a dark window with a number and what it counts.
func _chip(into: Control, ic: String, name_: String, target: String, width: float, getter: Callable, tip: String) -> void:
	var v := UiKit.label("", 17, UiKit.CREAM, true, 600)
	var n := UiKit.label(name_, 13, UiKit.CREAM2)
	var lamp := UiKit.icon(ic, 20, UiKit.CREAM2)
	var c := UiKit.card(UiKit.row([lamp, UiKit.col([v, n], -3)], 8), func() -> void:
		if target == "power":
			chain.set_mode("power")
		else:
			toggle_panel(target), "Dark", 8, tip)
	var back := UiKit.panel(c)
	var sb: StyleBoxFlat = UiKit._window()
	sb.set_content_margin_all(0)
	back.add_theme_stylebox_override("panel", sb)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.custom_minimum_size.x = width
	into.add_child(back)
	_live.append(func() -> void:
		var x: Array = getter.call()
		v.text = x[0]
		v.add_theme_color_override("font_color", UiKit.LAMP_BAD if x[1] else UiKit.CREAM)
		lamp.modulate = UiKit.LAMP_BAD if x[1] else UiKit.CREAM2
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
	_orders.position = Vector2(14, 72)
	_orders.custom_minimum_size.x = 312
	_orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_orders)
	_alarms = UiKit.col([], 10)
	_alarms.mouse_filter = Control.MOUSE_FILTER_IGNORE


var _alarms: VBoxContainer       ## what stands still, and what is in force for some days
var _alarm_key := ""
var _alarm_turn := {}            ## kind of trouble -> the building that was shown last


## Trouble, one line for each kind. A click goes from one building to the next.
func _refresh_alarms() -> void:
	var list := facts.alerts()
	var key := ""
	for a: Dictionary in list:
		key += "%s%d " % [a.id, a.list.size()]
	for m: Dictionary in sim.mods:
		key += "%s%d " % [m.label, ceili(float(m.until) - sim.day)]
	if sim.demo_until > sim.day:
		key += "demo"
	if key == _alarm_key:
		return
	_alarm_key = key
	UiKit.clear(_alarms)
	if not list.is_empty():
		var c := UiKit.col([], 0)
		for a: Dictionary in list.slice(0, 5):
			var col := UiKit.BAD if a.bad else UiKit.WARN
			var names := {}
			for b: Building in a.list:
				names[b.def.name] = int(names.get(b.def.name, 0)) + 1
			var tip := ""
			for n: String in names:
				tip += "%s%s\n" % [n, " × %d" % names[n] if names[n] > 1 else ""]
			c.add_child(UiKit.card(UiKit.row([UiKit.icon(a.icon, 18, col), UiKit.label(a.name, 15, UiKit.INK), UiKit.spacer(), UiKit.label(str(a.list.size()), 16, col, true, 600)], 10), _next_alarm.bind(a.id), "Ghost", 6, tip + "Click to go there"))
		_alarms.add_child(UiKit.sheet("Needs attention", c))
	for m: Dictionary in sim.mods:
		var left := ceili(float(m.until) - sim.day)
		_alarms.add_child(_strip("clock", "%s, %d %s" % [m.label, left, "day" if left == 1 else "days"]))
	if sim.demo_until > sim.day:
		_alarms.add_child(_strip("range", "Delegation waits for a test"))


func _strip(ic: String, text: String) -> Control:
	var p := UiKit.panel(UiKit.row([UiKit.icon(ic, 16, UiKit.LAMP_WARN), UiKit.label(text, 14, UiKit.CREAM)], 8), "Toast")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _next_alarm(id: String) -> void:
	for a: Dictionary in facts.alerts():
		if a.id == id:
			_alarm_turn[id] = int(_alarm_turn.get(id, -1)) + 1
			go_to(a.list[_alarm_turn[id] % a.list.size()])


var _orders_dirty := false


func _refresh_orders() -> void:
	if not _orders_dirty:
		_orders_dirty = true
		_do_refresh_orders.call_deferred()


func _do_refresh_orders() -> void:
	_orders_dirty = false
	if _alarms.get_parent():
		_orders.remove_child(_alarms)
	UiKit.clear(_orders)
	_goal_live.clear()
	if sim.sandbox:
		_orders.add_child(_sandbox_card())
	else:
		_orders.add_child(_company_card())
	if not sim.orders.is_empty():
		var c := UiKit.col([], 8)
		for o: Dictionary in sim.orders:
			var it: Dictionary = o.items[0]
			var left := UiKit.label("", 13, UiKit.INK2)
			var bar := UiKit.bar(float(it.done) / float(it.need), 5)
			var txt := UiKit.col([UiKit.row([UiKit.label(Defs.item_name(Defs.make_key(it.base, it.spec)), 15, UiKit.INK, false, 600), UiKit.spacer(), UiKit.label("%d / %d" % [it.done, it.need], 14, UiKit.INK, true, 500)]), bar, left], 3)
			txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.add_child(UiKit.row([UiKit.pic(it.base, 40), txt], 10))
			_goal_live.append(func() -> void:
				var d := float(o.deadline) - sim.day
				left.text = "%.1f days left, %s" % [maxf(0, d), o.client]
				left.add_theme_color_override("font_color", UiKit.BAD if d < 1.5 else UiKit.INK2))
		var p := UiKit.sheet("Contracts", c)
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				open_panel("contracts"))
		UiKit.mute(p)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		_orders.add_child(p)
	_orders.add_child(_alarms)
	for x in _goal_live:
		x.call()


var _goal_live: Array[Callable] = []


## Sandbox: the few switches that help to try things out.
func _sandbox_card() -> Control:
	var c := UiKit.col([], 8)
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
	return UiKit.sheet("Sandbox", c)


## How far the company has come, and what it needs to grow.
func _company_card() -> Control:
	var c := UiKit.col([], 8)
	var g := sim.growth()
	if g.is_empty():
		c.add_child(UiKit.para("Nobody in the world builds more than you do.", 15, UiKit.INK))
		return UiKit.sheet(Company.STAGES[sim.stage].name, c)
	var top := UiKit.label("Next: %s" % Company.STAGES[sim.stage + 1].name, 16, UiKit.INK, false, 600)
	c.add_child(top)
	for x: Dictionary in g:
		var n := UiKit.label("", 14, UiKit.INK2, true, 500)
		var bar := UiKit.bar(0.0, 5)
		c.add_child(UiKit.card(UiKit.col([UiKit.row([UiKit.label(x.name, 15), UiKit.spacer(), n]), bar], 3), act.bind(x.do), "Ghost", 6, x.text))
		_goal_live.append(func() -> void:
			for y: Dictionary in sim.growth():
				if y.id == x.id:
					bar.value = minf(1.0, y.have / y.need)
					UiKit.bar_color(bar, UiKit.GOOD if y.have >= y.need else UiKit.ACCENT)
					n.text = "%s / %s" % ([Defs.money(y.have), Defs.money(y.need)] if y.id == "turnover" else [str(int(y.have)), str(int(y.need))]))
	return UiKit.sheet(Company.STAGES[sim.stage].name, c)


func _show_building(def_id: String) -> void:
	var b := sim.first_of(def_id)
	if b:
		go_to(b)


## The camera flies to a building and its panel opens.
func go_to(b: Building) -> void:
	close_flow()
	if tools.mode != "":
		_back_to = ""
		tools.set_mode("")
	world.camera.focus(b.center(), minf(world.camera.dist, 110))
	world.select(b.id)
	_on_picked(b)


## Carries out what a finding of PlantFacts proposes.
func act(what: Array) -> void:
	if what.is_empty():
		return
	if not what[0] in ["vehicle", "upgrade", "resume"]:
		close_flow()
	match what[0]:
		"build":
			place(what[1])
		"tool":
			use_tool(what[1])
		"panel":
			open_panel(what[1])
		"show":
			if sim.buildings.has(what[1]):
				go_to(sim.buildings[what[1]])
		"link":
			if sim.buildings.has(what[1]):
				var a: Building = sim.buildings[what[1]]
				if sim.buildings.has(what[2]):
					_look_between(a, sim.buildings[what[2]])
				else:
					world.camera.focus(a.center(), maxf(world.camera.dist, 160.0))
				use_link(a)
		"route":
			show_link(what[1])
			if sim.transport.routes.has(what[1]):
				var r: Dictionary = sim.transport.routes[what[1]]
				_look_between(sim.buildings[r.a], sim.buildings[r.b])
		"vehicle":
			var why := sim.transport.check_buy(what[1]) if sim.transport.routes.has(what[1]) else ""
			_done(why == "" and sim.transport.buy(what[1]), "One more vehicle is on its way")
			if why != "":
				toast(why, "bad")
		"upgrade":
			var b: Building = sim.buildings.get(what[1])
			_done(b != null and sim.upgrade(b), "%s is level %d now" % [b.def.name, b.level] if b else "")
		"resume":
			if sim.buildings.has(what[1]):
				sim.buildings[what[1]].active = true
	_advice_rest = 0.0


func _look_between(a: Building, b: Building) -> void:
	world.camera.focus(a.center().lerp(b.center(), 0.5), clampf(a.pos.distance_to(b.pos) * 1.3, 110.0, 320.0))


func _done(ok: Variant, text: String) -> void:
	if ok:
		Sfx.play("connect")
		toast(text, "good")
	else:
		Sfx.play("error", 0.6)


## Opens the shelf at the right page and takes a building in hand.
func place(def_id: String) -> void:
	for i in Defs.CATEGORIES.size():
		if def_id in Defs.BUILD_ORDER[Defs.CATEGORIES[i][0]]:
			_category = i
	_open_shelf()
	_back_to = "shelf"
	tools.set_mode("build", def_id)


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
	_build_advice(wrap)
	_help_label = UiKit.label("", 15, UiKit.CREAM)
	_help = UiKit.panel(UiKit.row([UiKit.icon("info", 18, UiKit.LAMP_WARN), _help_label, UiKit.label("Esc to stop", 14, UiKit.CREAM2)], 10), "Plate")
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
	_shelf = UiKit.panel(_shelf_body, "Frame")
	_shelf.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shelf.mouse_filter = Control.MOUSE_FILTER_STOP
	_shelf.visible = false
	wrap.add_child(_shelf)
	var r := UiKit.row([], 2)
	var dock := UiKit.panel(r, "Plate")
	dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dock.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.add_child(dock)
	_dock_panel = dock
	var n := 0
	for d: Array in DOCK:
		if d.is_empty():
			var bar := VSeparator.new()
			var line := StyleBoxLine.new()
			line.color = Color(UiKit.CREAM, 0.2)
			line.vertical = true
			line.grow_begin = -8
			line.grow_end = -8
			bar.add_theme_stylebox_override("separator", line)
			r.add_child(bar)
			continue
		if d.size() < 4:
			n += 1
		var keys := str(n % 10) if d.size() < 4 else OS.get_keycode_string(d[3])
		var b := UiKit.button(d[1], _dock_pressed.bind(d[0]), "Tool", d[2], "%s (%s)" % [ABOUT[d[0]], keys])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 25)
		b.add_theme_font_size_override("font_size", 13)
		b.custom_minimum_size = Vector2(74, 58)
		b.toggle_mode = true
		_dock[d[0]] = b
		r.add_child(b)
	_live.append(func() -> void:
		var z: Button = _dock.zone
		z.disabled = not sim.unlock("zone")
		z.tooltip_text = "Proving ground. For a local company" if z.disabled else ABOUT.zone + " (5)"
		var c: Button = _dock.contracts
		c.text = "Contracts" if sim.offers.is_empty() else "Contracts (%d)" % sim.offers.size()
		var p: Button = _dock.pipe
		p.disabled = not sim.unlock("boiler_hut")
		p.tooltip_text = "Comes with the Boiler Hut" if p.disabled else ABOUT.pipe + " (H)")


# --------------------------------------------------------------- adviser ------
var _advice: PanelContainer
var _advice_now := {}
var _advice_rest := 0.0


## One line over the dock: the step that helps most now, with a button that takes it.
func _build_advice(wrap: Control) -> void:
	var lamp := UiKit.icon("lamp", 20, UiKit.LAMP_WARN)
	var text := UiKit.label("", 15, UiKit.CREAM)
	var look := UiKit.button("Show", func() -> void:
		if sim.buildings.has(_advice_now.get("at", 0)):
			go_to(sim.buildings[_advice_now.at]), "Key", "show", "Fly there")
	var go := UiKit.button("", func() -> void: act(_advice_now.get("do", [])), "Key")
	for b: Button in [look, go]:
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_advice = UiKit.panel(UiKit.row([lamp, text, UiKit.spacer(4, 1), look, go], 10), "Plate")
	_advice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_advice.mouse_filter = Control.MOUSE_FILTER_STOP
	_advice.visible = false
	wrap.add_child(_advice)
	_live.append(func() -> void:
		_advice_rest -= 0.2
		if _advice_rest <= 0.0:
			_advice_rest = 1.2
			_advice_now = facts.advice() if Settings.v.hints else {}
			_refresh_alarms()
		var a := _advice_now
		_advice.visible = not a.is_empty() and tools.mode == "" and not _shelf.visible and flow == null
		if panel and _advice.get_global_rect().end.x > panel.global_position.x:
			_advice.modulate.a = 0.0   # no room beside the panel, which has its own advice
			_advice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			_advice.modulate.a = 1.0
			_advice.mouse_filter = Control.MOUSE_FILTER_STOP
		for x: Button in [look, go]:
			x.mouse_filter = _advice.mouse_filter
		if not _advice.visible or text.text == a.text and go.text == a.act:
			return
		var long: bool = str(a.text).length() > 92
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
		text.custom_minimum_size.x = 600 if long else 0
		text.text = a.text
		lamp.modulate = [UiKit.LAMP_GOOD, UiKit.LAMP_WARN, UiKit.LAMP_BAD][a.bad]
		look.visible = a.at != 0 and a.do != ["show", a.at]
		go.text = a.act
		go.icon = Defs.icon("show") if a.act == "Show" else null
		go.visible = a.act != ""
		_advice.reset_size())


# ------------------------------------------------------------ flow sheet ------
func open_flow(product := "") -> void:
	if flow:
		return
	close_panel()
	_close_shelf()
	if tools.mode != "":
		_back_to = ""
		tools.set_mode("")
	flow = ProductionView.new()
	add_child(flow)
	flow.setup(self, product)
	_sync_dock()


func close_flow() -> void:
	if flow:
		flow.queue_free()
		flow = null
		_sync_dock()


## Free space a right panel must leave at the bottom: none when it fits beside the dock.
func panel_floor(left: float) -> float:
	return 14.0 if _dock_panel.get_global_rect().end.x < left - 2.0 else 116.0


func _dock_pressed(id: String) -> void:
	if id != "production":
		close_flow()
	match id:
		"production":
			if flow:
				close_flow()
			else:
				open_flow()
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
		elif id == "production":
			on = flow != null
		_dock[id].set_pressed_no_signal(on)


func use_tool(id: String) -> void:
	if id == "zone" and not sim.unlock("zone"):
		return
	_back_to = ""
	close_flow()
	_close_shelf()
	tools.set_mode(id)


## The heating pipe tool, with the Boiler House already chosen.
func use_pipe(from: Building) -> void:
	use_tool("pipe")
	tools.start_pipe(from)


## The Connect tool, with the first building already chosen.
func use_link(from: Building) -> void:
	use_tool("link")
	tools.start_link(from)


func _build_road_bar() -> void:
	var kinds := UiKit.segmented(Defs.ROAD_ORDER.map(func(k: String) -> Array:
		return ["%s  $%d/m" % [Defs.ROADS[k].name, Defs.ROADS[k].cost], Defs.ROADS[k].icon, Defs.ROADS[k].desc]),
		Defs.ROAD_ORDER.find(RoadTool.kind), func(i: int) -> void: tools.road.set_kind(Defs.ROAD_ORDER[i]), false)
	var shapes := UiKit.segmented(RoadTool.SHAPES, RoadTool.shape, func(i: int) -> void: tools.road.set_shape(i), false)
	var guides := UiKit.button("Guides", func() -> void: tools.road.set_guides(not RoadTool.guides), "Seg", "magnet", "Snap to round angles, to other roads and to lines that go on from them")
	guides.toggle_mode = true
	var back := UiKit.button("Undo", func() -> void: tools.road.undo(), "Seg", "undo", "Take back the last piece, Ctrl+Z")
	_road_bar.add_child(UiKit.row([kinds, VSeparator.new(), shapes, VSeparator.new(), guides, back], 8))
	var sync := func() -> void:
		if not sim.road_open(RoadTool.kind):   # from another game
			RoadTool.kind = "gravel"
		for i in kinds.get_child_count():
			var k: String = Defs.ROAD_ORDER[i]
			var b: Button = kinds.get_child(i)
			b.set_pressed_no_signal(k == RoadTool.kind)
			b.disabled = not sim.road_open(k)
			b.tooltip_text = Defs.ROADS[k].desc + ("\nComes with the %s." % Defs.BUILDINGS[Defs.ROADS[k].needs].name if b.disabled else "")
		for i in shapes.get_child_count():
			shapes.get_child(i).set_pressed_no_signal(i == RoadTool.shape)
		guides.set_pressed_no_signal(RoadTool.guides)
		back.disabled = not tools.road.can_undo()
		if tools.mode == "road":
			_help_label.text = RoadTool.help()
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
	_hide_info()
	_sync_dock()


func _fill_shelf() -> void:
	UiKit.clear(_shelf_body)
	var tabs := []
	for c: Array in Defs.CATEGORIES:
		tabs.append([c[1]])
	_hide_info()
	var seg := UiKit.segmented(tabs, _category, func(i: int) -> void:
		_category = i
		_fill_shelf.call_deferred(), false, "Key")
	_shelf_body.add_theme_constant_override("separation", 4)
	_shelf_body.add_child(UiKit.row([seg, UiKit.spacer(), UiKit.label("Rest on a building to see what it needs  ", 14, UiKit.CREAM2)]))
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 8)
	r.add_theme_constant_override("v_separation", 4)
	var ids: Array = Defs.BUILD_ORDER[Defs.CATEGORIES[_category][0]].filter(func(id: String) -> bool: return sim.unlock(id))
	for id: String in ids:
		r.add_child(build_card(id, 84 if ids.size() < 11 else 62))
	r.custom_minimum_size.x = minf(ids.size() * (112.0 if ids.size() < 11 else 90.0), size.x - 90.0)
	if ids.is_empty():
		r.add_child(UiKit.para("Nothing here for a company of this size yet.", 15, UiKit.INK2, 420))
		r.custom_minimum_size.x = 440.0
	_shelf_body.add_child(UiKit.panel(r, "Sheet"))
	for id: String in Defs.BUILD_ORDER[Defs.CATEGORIES[_category][0]]:
		if sim.unlock(id):
			_seen[id] = true


## Card that starts placing a building.
func build_card(id: String, size_: int) -> Control:
	var d: Dictionary = Defs.BUILDINGS[id]
	var open := sim.unlock(id)
	var im := UiKit.pic(id, size_, Color.WHITE if open else Color(0.2, 0.22, 0.16, 0.35))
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
		tip += "\n%d workers, %s" % [d.workers, Defs.watts(d.power)]
	if not open:
		p.text = Company.STAGES[Company.stage_of(id)].name
		tip = d.desc
	elif not _seen.has(id):
		p.text = "New, " + p.text
		p.add_theme_color_override("font_color", UiKit.ACCENT)
	var card := UiKit.card(c, func() -> void:
		_back_to = "range" if d.cat == "range" else "shelf"
		tools.set_mode("build", id), "", 6, tip)
	var btn: Button = card.get_meta("btn")
	btn.disabled = not open
	if d.cat != "range":
		btn.tooltip_text = ""
		btn.mouse_entered.connect(_show_info.bind(id, card))
		btn.mouse_exited.connect(_hide_info)
	return card


var _info: Control           ## about the building under the mouse, over the shelf


func _hide_info() -> void:
	if _info:
		_info.queue_free()
		_info = null


## What a building needs, where that comes from, what it makes and who uses it.
func _show_info(id: String, card: Control) -> void:
	_hide_info()
	var d: Dictionary = Defs.BUILDINGS[id]
	var open := sim.unlock(id)
	var c := UiKit.col([UiKit.para(d.desc, 14, UiKit.INK, 340)], 8)
	if d.mech != "":
		c.add_child(UiKit.para(d.mech, 14, UiKit.INK2, 340))
	var ins := []
	var outs: Array = Defs.RAW if Company.role_of(id) == "raw_yard" else d.get("recipes", [])
	for k: String in outs:
		if Defs.RECIPES.has(k) and sim.unlock(k if Defs.PRODUCTS.has(k) else id):
			for i: String in Defs.recipe(d, k).in:
				if not i in ins:
					ins.append(i)
	if not ins.is_empty():
		_info_goods(c, "Needs", ins, func(k: String) -> String: return "from " + Defs.BUILDINGS[PlantFacts.maker_of(k)].name)
	if not outs.is_empty():
		_info_goods(c, "Brings" if Company.role_of(id) == "raw_yard" else "Makes", outs.filter(func(k: String) -> bool: return not Defs.PRODUCTS.has(k) or sim.unlock(k) or not open), _who_uses)
	var plain := ["%d × %d m" % [d.size.x, d.size.y]]
	if d.has("supply"):
		plain.append("makes %s" % Defs.watts(d.supply))
	if d.workers > 0:
		plain.append("%d workers" % d.workers)
	if d.power > 0:
		plain.append(Defs.watts(d.power))
	if sim.count_def(id) > 0:
		plain.append("%d in the plant" % sim.count_def(id))
	if not open:
		plain.append("for a %s" % Company.STAGES[Company.stage_of(id)].name.to_lower())
	c.add_child(HSeparator.new())
	c.add_child(UiKit.label(",  ".join(plain) if not plain.is_empty() else "Needs neither workers nor power", 13, UiKit.INK2))
	var p := UiKit.sheet(d.name, c, [UiKit.label(Defs.money(d.cost) + " ", 15, UiKit.CREAM, true, 600)])
	p.custom_minimum_size.x = 380
	UiKit.mute(p)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info = p
	add_child(p)
	p.reset_size()
	var at := card.get_global_rect()
	var put := func() -> void:
		if is_instance_valid(p):
			p.position = Vector2(clampf(at.get_center().x - p.size.x * 0.5, 14.0, size.x - p.size.x - 14.0), _shelf.get_global_rect().position.y - p.size.y - 10.0)
			p.reset_size()
	put.call_deferred()   # its height is known when the lines are broken
	get_tree().process_frame.connect(put, CONNECT_ONE_SHOT)
	UiKit.pop_in(p)


func _info_goods(c: Control, head: String, goods: Array, far: Callable) -> void:
	c.add_child(UiKit.caps(head, 13))
	for k: String in goods:
		c.add_child(UiKit.row([UiKit.pic(k, 26), UiKit.label(Defs.item_name(k), 14, UiKit.INK, false, 600), UiKit.spacer(), UiKit.label(far.call(k), 13, UiKit.INK2)], 8))


static func _who_uses(k: String) -> String:
	if Defs.PRODUCTS.has(k):
		return "leaves by train" if Defs.PRODUCTS[k].ship != "light" else "leaves by lorry or train"
	var to := []
	for p: String in Defs.RECIPES:
		var m: String = Defs.BUILDINGS[PlantFacts.maker_of(p)].name
		if Defs.RECIPES[p].in.has(k) and not m in to:
			to.append(m)
	return "for " + (", ".join(to) if to.size() < 3 else "%d kinds of halls" % to.size())


# ========================================================== right panel ======
func _show(p: SidePanel, id: String) -> void:
	close_panel()
	close_flow()
	if _shelf.visible:
		_close_shelf()
	panel = p
	panel_id = id
	_right.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -SidePanel.WIDTH - 14
	p.offset_right = -14
	p.offset_top = 72
	p.offset_bottom = -116
	_sync_dock()


func open_panel(id: String) -> void:
	if id == "production":
		open_flow()
		return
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
	world.yard.mark(chain.mode == "sections")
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
	close_flow()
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
	_cursor_label = UiKit.label("", 15, UiKit.CREAM, false, 600)
	_cursor = UiKit.panel(_cursor_label, "Toast")
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.visible = false
	add_child(_cursor)
	_fps = UiKit.label("", 14, UiKit.CREAM2, true)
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
	var col: Color = {"good": UiKit.LAMP_GOOD, "bad": UiKit.LAMP_BAD}.get(kind, UiKit.LAMP_WARN)
	var l := UiKit.label(text, 15, UiKit.CREAM, false, 500)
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
	_cursor_label.add_theme_color_override("font_color", UiKit.CREAM if ok else UiKit.LAMP_BAD)
	_cursor.reset_size()


func _on_tool(mode: String) -> void:
	_help.visible = mode != "" and Settings.v.hints
	_road_bar.visible = mode == "road"
	if mode != "":   # a connection joins two sections
		world.yard.mark(mode == "link")
	elif panel == null:
		world.yard.mark(chain.mode == "sections")
	_help_label.text = RoadTool.help() if mode == "road" else Tools.HELP.get(mode, "")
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


func _ask_growth() -> void:
	_enqueue(func() -> void:
		if sim.news >= 0:
			Sfx.play("success")
			_refresh_orders()
			Dialog.grown(self, sim, sim.news))


func has_dialog() -> bool:
	for c in get_children():
		if c is Dialog and not c.is_queued_for_deletion():
			return true
	return false


# ================================================================ frame ======
var _seen_sel := 0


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
	facts.tick()
	if chain.mode == "" and world.selected != _seen_sel:
		_seen_sel = world.selected
		chain.refresh(true)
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
			elif flow:
				close_flow()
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
		KEY_L, KEY_P, KEY_H, KEY_T:
			var id: String = {KEY_L: "logistics", KEY_P: "production", KEY_H: "pipe", KEY_T: "rail"}[k]
			if not _dock[id].disabled:
				_dock_pressed(id)
				Sfx.play("click", 0.6)
		KEY_G:
			chain.set_mode("goods")
			Sfx.play("click", 0.6)
		KEY_O:
			chain.next_mode()
			Sfx.play("click", 0.6)
		KEY_F1:
			Dialog.help(self)
		KEY_F5:
			toast("Game saved" if Game.save_game() else "Could not save", "good")
		_:
			return
	get_viewport().set_input_as_handled()
