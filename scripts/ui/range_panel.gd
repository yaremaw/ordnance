class_name RangePanel
extends SidePanel
## The proving ground: its size, its structures, and the tests it can run.


func _init() -> void:
	title = "Proving ground"


func _build() -> void:
	if not sim.zone_changed.is_connected(_on_zone):
		sim.zone_changed.connect(_on_zone)
		sim.building_added.connect(_on_building)
		sim.building_removed.connect(_on_building)
	if sim.zones.is_empty():
		add(UiKit.para("Mark out free land for live tests. Long ranges give better data, so give your guns some room."))
		add(UiKit.button("Draw the area", hud.use_tool.bind("zone"), "Primary", "range"))
		return
	var id: int = sim.zones.keys()[0]
	var area := Geo.area(sim.zones[id])
	var p := sim.permit_info()
	var used := sim.zone_structs(id).size()
	section("Land", "Permit %d" % (sim.permit + 1))
	add(UiKit.stat_row("Area", "%s of %s m²" % [Defs.commas(area), Defs.commas(p.area)]))
	add(UiKit.bar(area / float(p.area), 8))
	add(UiKit.stat_row("Structures", "%d of %d" % [used, p.slots]))
	add(UiKit.bar(float(used) / float(p.slots), 8))
	var redraw := UiKit.button("Reshape", hud.use_tool.bind("zone"), "", "range", "Draw a new outline over the current one")
	var close := UiKit.button("Close ground", func() -> void: sim.remove_zone(id), "Danger", "demolish", "Removes the ground and everything in it")
	add(UiKit.row([UiKit.expand(redraw), UiKit.expand(close)]))
	if sim.permit < Defs.PERMITS.size() - 1:
		var n: Dictionary = Defs.PERMITS[sim.permit + 1]
		add(action("Bigger permit, %s" % Defs.money(n.cost), func() -> void:
			if sim.upgrade_permit():
				Sfx.play("success", 0.6)
				rebuild(), sim.check_permit, "", "up"))
		add(UiKit.para("%s m² and %d structures" % [Defs.commas(n.area), n.slots], 14))
	section("Structures", "Click to place")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for s: String in Defs.BUILD_ORDER.range:
		if sim.unlock(s):
			grid.add_child(UiKit.expand(hud.build_card(s, 62)))
	add(grid)
	section("Tests")
	for t: String in Defs.PRODUCT_ORDER:
		if sim.unlock(t):
			var runs := int(sim.tests_done.get(t, 0))
			var head := UiKit.row([UiKit.image(Defs.thumb(t), 40), UiKit.label(Defs.PRODUCTS[t].name, 15, UiKit.INK, false, 600), UiKit.spacer()])
			if sim.models[t].draft != sim.models[t].cert:
				head.add_child(UiKit.tag("Improved", UiKit.WARN))
			elif runs > 0:
				head.add_child(UiKit.label("%d passed" % runs, 13, UiKit.INK2))
			add(UiKit.panel(UiKit.col([head, DesignsPanel.test_controls(self, t, true)], 4), "Card"))


func _on_zone(_id: int) -> void:
	rebuild()


func _on_building(_b: Building) -> void:
	rebuild()
