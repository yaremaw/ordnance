class_name ContractsPanel
extends SidePanel


func _init() -> void:
	title = "Contracts"


func _build() -> void:
	if not sim.orders_changed.is_connected(rebuild):
		sim.orders_changed.connect(rebuild)
	if sim.directive < 2:
		add(UiKit.para("Other clients will write to you once the first two directives are done."))
		return
	section("In progress", "%d of %d" % [sim.orders.size(), sim.max_orders()])
	if sim.orders.is_empty():
		add(UiKit.para("No contracts signed. Pick one below for extra income."))
	for o: Dictionary in sim.orders:
		add(_card(o, true))
	section("Offers")
	if sim.offers.is_empty():
		add(UiKit.para("No offers right now. New ones arrive every couple of days."))
	for o: Dictionary in sim.offers:
		add(_card(o, false))


func _card(o: Dictionary, active: bool) -> Control:
	var it: Dictionary = o.items[0]
	var pr: Dictionary = Defs.PRODUCTS[it.base]
	var c := UiKit.col([], 8)
	var left := UiKit.label("", 14, UiKit.INK2)
	var head := UiKit.row([UiKit.label(o.client, 16, UiKit.INK, true, 600)])
	if o.rush:
		head.add_child(UiKit.tag("Urgent", UiKit.BAD))
	head.add_child(UiKit.spacer())
	head.add_child(left)
	c.add_child(head)
	live.append(func() -> void:
		var d: float = float(o.deadline) - sim.day if active else float(o.days)
		left.text = "%.1f days left" % maxf(0, d) if active else "%d days" % int(d)
		left.add_theme_color_override("font_color", UiKit.BAD if active and d < 1.5 else UiKit.INK2))
	var what := UiKit.label("%d × %s" % [it.need, pr.name], 16)
	var lines := UiKit.col([what], 2)
	if it.spec != "":
		lines.add_child(UiKit.row([UiKit.icon(Defs.SPECS[it.spec].icon, 16, UiKit.ACCENT), UiKit.label("%s finish" % Defs.SPECS[it.spec].name, 14, UiKit.ACCENT)], 6))
	if it.has("stat"):
		var req := UiKit.label("", 14)
		var ic := UiKit.icon("check", 16)
		lines.add_child(UiKit.row([ic, req], 6))
		live.append(func() -> void:
			var have := sim.stat_value(it.base, it.stat)
			var ok: bool = have >= int(it.min)
			req.text = "%s %d or better%s" % [it.stat, it.min, "" if ok else ", yours is %d" % have]
			var col := UiKit.GOOD if ok else UiKit.WARN
			ic.texture = Defs.icon("check" if ok else "warn")
			ic.modulate = col
			req.add_theme_color_override("font_color", col))
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.add_child(UiKit.row([UiKit.image(Defs.thumb(it.base), 60), lines], 12))
	if active:
		var bar := UiKit.bar(0, 8)
		var n := UiKit.label("", 14, UiKit.INK, true, 500)
		live.append(func() -> void:
			bar.value = float(it.done) / float(it.need)
			n.text = "%d / %d delivered" % [it.done, it.need])
		c.add_child(UiKit.row([bar, n], 10))
	var price := sim.unit_price(it.base) * float(it.pay)
	c.add_child(UiKit.stat_row("Pays", "%s each, %s bonus" % [Defs.money(price), Defs.money(o.bonus)], UiKit.GOOD))
	if active:
		c.add_child(UiKit.stat_row("If late", "-%s and trust" % Defs.money(o.penalty), UiKit.INK2))
	else:
		c.add_child(UiKit.stat_row("Whole order", Defs.money(price * int(it.need) + float(o.bonus))))
		var sign_ := action("Sign", func() -> void:
			sim.accept_offer(o.id)
			Sfx.play("success", 0.5), func() -> String: return "" if sim.orders.size() < sim.max_orders() else "Three contracts at a time", "Primary", "check")
		c.add_child(UiKit.row([UiKit.expand(sign_), UiKit.button("Decline", func() -> void: sim.decline_offer(o.id))]))
	return UiKit.panel(c, "Card")
