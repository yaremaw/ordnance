class_name FinancePanel
extends SidePanel
## Where the money came from and where it went, today and yesterday.

const ORDER := ["Sales", "Bonuses", "Rewards", "Events", "Materials", "Wages", "Fuel", "Transport", "Vehicles", "Road repairs", "Maintenance", "Testing", "Research", "Penalties", "Construction", "Bailout"]


func _init() -> void:
	title = "Finance"


static func total(l: Dictionary) -> float:
	var t := 0.0
	for v: float in l.values():
		t += v
	return t


func _build() -> void:
	stat("Cash", func() -> String: return "$" + Defs.commas(int(sim.money)), "money")
	var box := UiKit.col([], 6)
	add(box)
	live.append(func() -> void:
		UiKit.clear(box)
		box.add_child(_line("", "Yesterday", "Today", UiKit.INK2, UiKit.INK2))
		var cats := ORDER.duplicate()
		for l: Dictionary in [sim.ledger, sim.ledger_prev]:
			for k: String in l:
				if k not in cats:
					cats.append(k)
		for k: String in cats:
			var a := float(sim.ledger_prev.get(k, 0.0))
			var t := float(sim.ledger.get(k, 0.0))
			if absf(a) >= 1.0 or absf(t) >= 1.0:
				box.add_child(_line(k, _fmt(a), _fmt(t), _col(a), _col(t)))
		box.add_child(HSeparator.new())
		var x := total(sim.ledger_prev)
		var y := total(sim.ledger)
		box.add_child(_line("Result", _fmt(x), _fmt(y), _col(x), _col(y), true)))
	section("Prices paid today")
	for p: String in Defs.PRODUCT_ORDER:
		if sim.unlock(p):
			var r := UiKit.stat_row(Defs.PRODUCTS[p].name, Defs.money(sim.unit_price(p)))
			r.add_child(UiKit.pic(p, 30))
			r.move_child(r.get_child(-1), 0)
			add(r)
	add(UiKit.para("Contracts pay more than this. Goods nobody ordered sell for 70%.", 14))


func _fmt(v: float) -> String:
	return "–" if absf(v) < 1.0 else ("+" if v > 0 else "") + Defs.money(v)


func _col(v: float) -> Color:
	return UiKit.INK3 if absf(v) < 1.0 else (UiKit.GOOD if v > 0 else UiKit.INK)


func _line(n: String, a: String, b: String, ca: Color, cb: Color, bold := false) -> Control:
	var l := UiKit.label(n, 15, UiKit.INK if bold else UiKit.INK2, false, 600 if bold else 400)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var out := UiKit.row([l])
	for x: Array in [[a, ca], [b, cb]]:
		var v := UiKit.label(x[0], 15, x[1], true, 500)
		v.custom_minimum_size.x = 96
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		out.add_child(v)
	return out
