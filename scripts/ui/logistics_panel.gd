class_name LogisticsPanel
extends SidePanel
## The sections of the plant with their buildings, all connections between them, and the fleet.

static var tab := 0
var _naming := 0          ## section whose name is being changed


func _init() -> void:
	title = "Logistics"


func _build() -> void:
	hud.world.yard.mark(tab == 0)
	add(UiKit.segmented([["Sections"], ["Connections"], ["Vehicles"]], tab, func(i: int) -> void:
		tab = i
		rebuild()))
	match tab:
		0:
			_sections()
		1:
			_connections()
		2:
			_vehicles()


# ------------------------------------------------------------- sections ------
func _sections() -> void:
	add(UiKit.para("Each facility belongs to a section. New buildings join the nearest one of their kind. Colours on the ground show where they lie.", 14))
	for sec: Dictionary in sim.sections.list.values():
		add(_card(sec))


func _card(sec: Dictionary) -> Control:
	var col := Sections.color_of(sec)
	var strip := ColorRect.new()
	strip.color = col
	strip.custom_minimum_size.x = 5
	var head := UiKit.row([], 6)
	if _naming == sec.id:
		var line := LineEdit.new()
		line.text = sec.name
		line.max_length = 24
		line.select_all_on_focus = true
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var done := func() -> void:
			_naming = 0
			sim.sections.rename(sec.id, line.text)
			rebuild()
		line.text_submitted.connect(func(_t: String) -> void: done.call())
		head.add_child(line)
		head.add_child(UiKit.button("Save", done, "Primary"))
		line.grab_focus.call_deferred()
	else:
		head.add_child(UiKit.label(sec.name, 17, UiKit.INK, true, 600))
		head.add_child(UiKit.spacer())
		head.add_child(UiKit.button("Rename", func() -> void:
			_naming = sec.id
			rebuild(), "Ghost"))
	var c := UiKit.col([head], 2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in sim.sections.members(sec.id):
		var dot := UiKit.image(World.dot_texture(), 8)
		live.append(func() -> void:
			if sim.buildings.has(b.id):
				dot.modulate = Inspector.status_of(sim, b)[2])
		c.add_child(UiKit.card(UiKit.row([UiKit.image(Defs.thumb(b.def_id), 30), UiKit.label(b.def.name, 14), UiKit.spacer(), dot], 8), func() -> void:
			hud.world.camera.focus(b.center(), minf(hud.world.camera.dist, 110))
			hud._on_picked(b), "Ghost", 6))
	return UiKit.panel(UiKit.row([strip, c], 10), "Well")


# ---------------------------------------------------------- connections ------
func _connections() -> void:
	add(UiKit.button("Connect buildings", hud.use_tool.bind("link"), "Primary", "link"))
	var list := sim.transport.routes.values()
	if list.is_empty():
		add(UiKit.para("Nothing is connected yet. Pick Connect, click the building that sends goods and then the one that receives them.", 14))
		return
	var bad := func(r: Dictionary) -> bool: return LinkPanel.state_of(sim, r)[1] in [UiKit.BAD, UiKit.WARN]
	var first := list.filter(bad)
	if not first.is_empty():
		section("Need attention")
		for r: Dictionary in first:
			add(LinkPanel.row_of(hud, live, r))
	for sec: Dictionary in sim.sections.list.values():
		var own := list.filter(func(r: Dictionary) -> bool: return sim.buildings[r.a].section == sec.id and not r in first)
		if own.is_empty():
			continue
		section("From " + sec.name)
		for r: Dictionary in own:
			add(LinkPanel.row_of(hud, live, r))


# ------------------------------------------------------------- vehicles ------
func _vehicles() -> void:
	var count := {}
	var run := 0.0
	for r: Dictionary in sim.transport.routes.values():
		var n := sim.transport.rigs_of(r.id).size()
		count[r.type] = int(count.get(r.type, 0)) + n
		run += n * Fleet.TYPES[r.type].run
	add(UiKit.stat_row("Running costs", "%s a day" % Defs.money(run)))
	add(UiKit.para("Vehicles belong to a connection. Open one to buy more or to change the type.", 14))
	for type: String in Fleet.ORDER:
		var spec: Dictionary = Fleet.TYPES[type]
		var head := UiKit.row([UiKit.label(spec.name, 15, UiKit.INK, false, 600), UiKit.spacer(), UiKit.label("× %d" % count.get(type, 0), 15, UiKit.INK if count.has(type) else UiKit.INK3, true, 600)])
		var facts := UiKit.label("%s, %d km/h, %d %s" % [Defs.money(spec.cost), roundi(spec.speed * 3.6), spec.pallets, "pallet" if spec.pallets == 1 else "pallets"], 13, UiKit.INK2)
		add(UiKit.panel(UiKit.row([LinkPanel.thumb(type, 72), UiKit.expand(UiKit.col([head, facts, UiKit.para(spec.desc, 13)], 0))], 10), "Well"))
