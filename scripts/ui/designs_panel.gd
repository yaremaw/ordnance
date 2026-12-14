class_name DesignsPanel
extends SidePanel
## Improve models: buy an upgrade, then prove it on the range so it counts.

static var current := "rifle"


func _init() -> void:
	title = "Designs"


func _build() -> void:
	if not sim.models_changed.is_connected(rebuild):
		sim.models_changed.connect(rebuild)
		sim.test_started.connect(rebuild)
	if not sim.unlock(current):
		current = "rifle"
	stat("Research points", func() -> String: return str(int(sim.rp)), "research")
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for p: String in Defs.PRODUCT_ORDER:
		var open := sim.unlock(p)
		var im := UiKit.image(Defs.thumb(p), 50)
		var c := UiKit.card(im, func() -> void:
			current = p
			rebuild(), "", 6, Defs.PRODUCTS[p].name if open else "Unlocks later in the campaign")
		var btn: Button = c.get_meta("btn")
		btn.disabled = not open
		if not open:
			im.modulate = Color(0.2, 0.25, 0.3, 0.35)
		if p == current:
			var sb := UiKit.box(UiKit.ACCENT_SOFT, 6, 2, UiKit.ACCENT)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)
		grid.add_child(UiKit.expand(c))
	add(grid)
	_model()


func _model() -> void:
	var pr: Dictionary = Defs.PRODUCTS[current]
	var m: Dictionary = sim.models[current]
	body.add_child(HSeparator.new())
	var texts := UiKit.col([UiKit.title(pr.name, 19), UiKit.label("Mark %d" % sim.mark_of(current), 14, UiKit.ACCENT, false, 600), UiKit.para(pr.desc, 14)], 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add(UiKit.row([UiKit.image(Defs.thumb(current), 96), texts], 12))
	stat("Price", func() -> String: return Defs.money(sim.unit_price(current)), "money")
	if not sim.unlock("design_bureau"):
		add(UiKit.panel(UiKit.para("Improvements open with the Design Bureau, after directive 3."), "Well"))
		return
	var pending := false
	for s: String in pr.stats:
		var cert := int(m.cert[s])
		var draft := int(m.draft[s])
		pending = pending or draft > cert
		var pips := UiKit.row([], 4)
		for i in Defs.STAT_MAX:
			var col := UiKit.ACCENT if i < cert else (Color("e0a52b") if i < draft else Color("d5dad8"))
			var pip := UiKit.bar(1, 8, col)
			UiKit.bar_color(pip, col)
			pips.add_child(pip)
		var value := str(sim.stat_value(current, s))
		if draft > cert:
			value += " → %d" % sim.stat_value(current, s, "draft")
		var left := UiKit.col([UiKit.stat_row(s, value, UiKit.WARN if draft > cert else UiKit.INK), pips], 4)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cost := sim.upgrade_stat_cost(current, s)
		var btn := action("Improve", func() -> void:
			if sim.upgrade_stat(current, s):
				Sfx.play("success", 0.5), func() -> String: return sim.check_stat(current, s))
		var price := UiKit.label("%d pts, %s" % [cost.rp, Defs.money(cost.money)] if draft < Defs.STAT_MAX else "Maximum", 13, UiKit.INK2)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var right := UiKit.col([btn, price], 2)
		right.custom_minimum_size.x = 118
		add(UiKit.row([left, right], 14))
	if pending:
		add(UiKit.panel(UiKit.row([UiKit.icon("warn", 20, UiKit.WARN), UiKit.para("Amber improvements are on paper. Pass a test to put them into production.", 14)], 10), "Well"))
	section("Field test", "%s per test" % Defs.money(sim.test_cost(current)))
	add(test_controls(self, current))


## Requirement text plus the Run button. Also used by the proving ground panel.
static func test_controls(p: SidePanel, base: String, compact := false) -> Control:
	var sim := p.sim
	var info := UiKit.para("", 14)
	var bar := UiKit.bar(0, 8)
	var btn := UiKit.button("Run test", func() -> void:
		if sim.test.is_empty():
			if sim.start_test(base):
				p.hud.watch_test()
		else:
			p.hud.watch_test(), "" if compact else "Primary", "fire")
	p.live.append(func() -> void:
		var mine: bool = sim.test.get("base", "") == base
		bar.visible = mine
		if mine:
			bar.value = float(sim.test.t) / float(sim.test.dur)
			btn.text = "Watch"
			btn.disabled = false
			info.text = "Test in progress"
			return
		btn.text = "Run test"
		var plan := sim.plan_test(base)
		btn.disabled = plan.error != ""
		var t: Dictionary = Defs.TESTS[base]
		if plan.error != "":
			info.text = plan.error
		elif int(t.ideal) > 0:
			var k := clampf(float(plan.dist) / float(t.ideal), 0.4, 1.2)
			info.text = "Range %d m, %d%% data quality" % [plan.dist, k * 100]
			if k < 1.0:
				info.text += ". Best at %d m" % (int(t.ideal))
		else:
			info.text = "Ready"
		info.add_theme_color_override("font_color", UiKit.WARN if plan.error != "" else UiKit.INK2))
	var left := UiKit.col([info, bar], 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return UiKit.row([left, btn], 12)
