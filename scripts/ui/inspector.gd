class_name Inspector
extends SidePanel
## Details and controls for the selected building. Each kind of building shows its own mechanic.

const PRIORITIES := ["Low", "Normal", "High"]

var b: Building
var _moving := false      ## the list of sections is open


func show_building(x: Building, h: Hud) -> Inspector:
	b = x
	title = x.def.name
	setup(h)
	return self


func _build() -> void:
	if not sim.buildings.has(b.id):
		return
	_header()
	match b.def_id:
		"hq":
			_hq()
			return
		"raw_yard":
			_yard()
		"power_plant":
			_power()
		"warehouse":
			_stock_list("Nothing in store yet")
		"truck_depot":
			_depot()
		"rail_station":
			_station()
		"housing":
			section("Homes")
			stat("Beds in this block", func() -> String: return str(int(b.def.beds) * b.level))
			stat("Workers and beds in total", func() -> String: return "%d of %d" % [sim.workforce, sim.beds()])
			add(UiKit.button("Hire workers", hud.open_panel.bind("workers"), "", "workers"))
		"canteen":
			section("Meals")
			stat("Can feed", func() -> String: return "%d workers" % (int(b.def.serves) * b.level))
			stat("Your workforce", func() -> String: return str(sim.workforce))
			stat("Morale", func() -> String: return "%d%%" % sim.morale)
		"design_bureau":
			section("Research")
			stat("Points per day", func() -> String: return "%.1f" % (0.16 * b.speed * sim.mod("research") * Defs.DAY), "research")
			stat("Points to spend", func() -> String: return str(int(sim.rp)))
			add(UiKit.button("Open Designs", hud.open_panel.bind("designs"), "Primary", "design"))
		_:
			if b.def.has("recipes"):
				_line()
	if b.def.cat == "range":
		add(UiKit.button("Open proving ground", hud.open_panel.bind("range"), "Primary", "range"))
		add(_demolish_button())
		return
	_links()
	_crew()
	_upkeep()


# --------------------------------------------------------------- header ------
func _header() -> void:
	var dot := UiKit.image(World.dot_texture(), 10)
	var st := UiKit.label("", 15, UiKit.INK, false, 600)
	var fix := UiKit.para("", 14)
	var texts := UiKit.col([UiKit.row([dot, st], 7), fix], 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add(UiKit.row([UiKit.image(Defs.thumb(b.def_id), 84), texts], 12))
	live.append(func() -> void:
		var s := status_of(sim, b)
		st.text = s[0]
		fix.text = s[1]
		fix.visible = s[1] != ""
		dot.modulate = s[2])
	if b.def.mech != "" and Settings.v.hints:
		add(UiKit.panel(UiKit.para(b.def.mech, 14), "Well"))


## [headline, what to do about it, colour]
static func status_of(s: Sim, x: Building) -> Array:
	if x.def.cat == "range" or x.def_id == "hq":
		return ["Ready", x.def.desc, UiKit.GOOD]
	match x.status:
		"no_power":
			return ["No power", "Draw a power line from a Power Plant, or from any building that has power.", UiKit.BAD]
		"low_power":
			return ["Short of power", "Runs slower. Build or upgrade a Power Plant.", UiKit.WARN]
		"no_workers":
			return ["No workers", "Hire more people, or raise the priority below.", UiKit.BAD]
		"no_input":
			var miss := []
			var miss_keys := []
			for k: String in Defs.RECIPES[x.recipe].in:
				if x.count(k) < int(Defs.RECIPES[x.recipe].in[k]):
					miss.append(Defs.item_name(k).to_lower())
					miss_keys.append(k)
			return ["Waiting for " + ", ".join(miss), _supply_hint(s, x, miss_keys[0]), UiKit.WARN]
		"output_full":
			for r: Dictionary in s.transport.of_building(x.id):
				if not s.transport.cargo(x, s.buildings[r.b if r.a == x.id else r.a]).is_empty():
					return ["Storage is full", "The buildings it supplies have enough for now, or the vehicles are on their way.", UiKit.GOOD]
			return ["Storage is full", "Pick Connect and lead a vehicle route to the building that needs these goods." if s.has_outputs(x) else "Goods are waiting for transport.", UiKit.WARN]
		"no_road":
			return ["No road", "Draw a road from here to the highway in the west.", UiKit.BAD]
		"no_money":
			return ["Cannot buy materials", "The company is out of money.", UiKit.BAD]
		"retool":
			return ["Changing over", "Ready in %d s." % ceili(x.retool), UiKit.ACCENT]
		"paused":
			return ["Paused", "", UiKit.INK3]
	if x.def.has("supply"):
		return ["Running", "", UiKit.GOOD]
	return ["Working", "", UiKit.GOOD]


## Why a good does not arrive, and what to do.
static func _supply_hint(s: Sim, x: Building, key: String) -> String:
	for r: Dictionary in s.transport.of_building(x.id):
		var o: Building = s.buildings[r.b if r.a == x.id else r.a]
		if key in s.transport.cargo(o, x):
			if not Fleet.can_carry(r.type, key):
				return "The %s from the %s cannot lift this. Choose a stronger vehicle below." % [Fleet.TYPES[r.type].name.to_lower(), o.def.name]
			if r.error != "":
				return "The connection to the %s is broken: %s." % [o.def.name, r.error.to_lower()]
			if o.count(key) == 0:
				return "The %s has none ready yet." % o.def.name
			return "It is on its way. One more vehicle would bring it faster."
	return "Pick Connect and lead a vehicle route here from a building that has it."


# ---------------------------------------------------------- connections ------
func _links() -> void:
	if not sim.has_outputs(b) and not sim.has_inputs(b):
		return
	section("Connections")
	var list := sim.transport.of_building(b.id)
	for r: Dictionary in list:
		add(LinkPanel.row_of(hud, live, r, b))
	if b.def_id == "vehicle_assembly":
		add(UiKit.para("Finished vehicles drive to the Railway Station by themselves. All they need is a road.", 14))
	elif list.is_empty():
		add(UiKit.para("No vehicle comes here yet.", 14))
	if sim.has_outputs(b):
		add(UiKit.button("Connect to another building", func() -> void: hud.use_link(b), "", "link"))


## The section this building belongs to, with the choice of another one.
func _section() -> void:
	if not sim.sections.list.has(b.section):
		return
	var sec := sim.sections.of(b)
	var dot := UiKit.image(World.dot_texture(), 10, Sections.color_of(sec))
	add(UiKit.row([UiKit.label("Section", 14, UiKit.INK2), UiKit.spacer(), dot, UiKit.label(sec.name, 15, UiKit.INK, false, 600), UiKit.button("Change", func() -> void:
		_moving = not _moving
		rebuild(), "Ghost")]))
	if not _moving:
		return
	var box := UiKit.col([], 4)
	for o: Dictionary in sim.sections.list.values():
		if o.id != sec.id:
			box.add_child(UiKit.card(UiKit.row([UiKit.image(World.dot_texture(), 10, Sections.color_of(o)), UiKit.label(o.name, 15)], 8), func() -> void: _move(o.id), "", 8))
	if sim.sections.members(sec.id).size() > 1:
		box.add_child(UiKit.card(UiKit.row([UiKit.icon("plus", 14, UiKit.INK2), UiKit.label("New section", 15)], 8), func() -> void: _move(0), "", 8))
	add(box)


func _move(to: int) -> void:
	_moving = false
	sim.sections.move(b, to)
	rebuild()


func _hq() -> void:
	section("Company")
	stat("Cash", func() -> String: return "$" + Defs.commas(int(sim.money)), "money")
	stat("Government trust", func() -> String: return "%d of 100" % sim.trust, "trust")
	stat("Difficulty", func() -> String: return Defs.DIFFICULTY[sim.difficulty].name)
	section("Delivered so far")
	var any := false
	for p: String in Defs.PRODUCT_ORDER:
		if sim.delivered.get(p, 0) > 0:
			any = true
			var r := UiKit.stat_row(Defs.PRODUCTS[p].name, "%d %s" % [sim.delivered[p], Defs.PRODUCTS[p].unit])
			r.add_child(UiKit.image(Defs.thumb(p), 34))
			r.move_child(r.get_child(-1), 0)
			add(r)
	if not any:
		add(UiKit.para("Nothing has left the factory yet."))


# ----------------------------------------------------------- production ------
func _line() -> void:
	if b.def.recipes.size() > 1:
		section("Product")
		var row := UiKit.row([], 6)
		for r: String in b.def.recipes:
			var open: bool = sim.unlock(r)
			var tile := UiKit.col([UiKit.image(Defs.thumb(r), 56), UiKit.label(Defs.PRODUCTS[r].name if open else "Locked", 13, UiKit.INK if open else UiKit.INK3, false, 600)], 2)
			tile.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			(tile.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			(tile.get_child(1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var c := UiKit.card(tile, func() -> void:
				sim.set_recipe(b, r)
				rebuild(), "", 6, Defs.PRODUCTS[r].desc if open else "Unlocks later in the campaign")
			var btn: Button = c.get_meta("btn")
			btn.disabled = not open
			if not open:
				tile.modulate.a = 0.5
			if b.recipe == r:
				btn.add_theme_stylebox_override("normal", UiKit.box(UiKit.ACCENT_SOFT, 6, 2, UiKit.ACCENT))
				btn.add_theme_stylebox_override("hover", UiKit.box(UiKit.ACCENT_SOFT, 6, 2, UiKit.ACCENT))
			row.add_child(UiKit.expand(c))
		add(row)
	if sim.unlock("specs") and Defs.PRODUCTS.has(b.recipe):
		section("Specification", "Special finishes cost 6% more to build")
		var opts := []
		for s: String in Defs.SPEC_ORDER:
			opts.append([Defs.SPECS[s].name, Defs.SPECS[s].icon])
		add(UiKit.segmented(opts, Defs.SPEC_ORDER.find(b.spec), func(i: int) -> void: sim.set_spec(b, Defs.SPEC_ORDER[i])))
	section("Production")
	var rec: Dictionary = Defs.RECIPES[b.recipe]
	var flow := UiKit.row([], 10)
	for k: String in rec.in:
		flow.add_child(_good(k, func() -> Array:
			var n := b.count(k)
			return ["%d / %d" % [n, rec.in[k]], UiKit.INK if n >= int(rec.in[k]) or b.working else UiKit.WARN], "Needs %d per batch" % rec.in[k]))
	flow.add_child(UiKit.row([UiKit.label("→", 22, UiKit.INK3),
		_good(b.recipe, func() -> Array: return ["%d ready" % b.count(b.product_key()), UiKit.INK], "Makes %d per batch" % rec.out)], 8))
	var fl := FlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	for c in flow.get_children():
		flow.remove_child(c)
		fl.add_child(c)
	flow.free()
	add(fl)
	var bar := UiKit.bar(0, 8)
	add(bar)
	live.append(func() -> void: bar.value = b.progress)
	stat("Output at this speed", func() -> String: return "%.1f per day" % _rate())
	if b.def_id in ["machine_shop", "engine_works", "chem_plant"]:
		var chem := b.def_id == "chem_plant"
		section("Safety" if chem else "Pace")
		var names := []
		for p: Array in Defs.PACES:
			names.append([p[0], "", "%d%% speed" % roundi(p[1] * 100)])
		var note := UiKit.para("", 14)
		var explain := func(i: int) -> void:
			note.text = ["Slow and safe. No accidents.", "Small risk of an accident.", "35% faster. High risk of an explosion."][i] if chem \
				else ["Slow. Machines last much longer.", "Normal speed and wear.", "35% faster. Machines wear almost three times as fast."][i]
		add(UiKit.segmented(names, b.pace, func(i: int) -> void:
			b.pace = i
			explain.call(i)))
		explain.call(b.pace)
		add(note)
	elif b.def_id == "foundry":
		section("Furnace")
		var h := UiKit.bar(0, 8, Color("d9661f"))
		add(h)
		live.append(func() -> void: h.value = b.heat)
		stat("Temperature", func() -> String: return "%d °C" % (200 + 1300 * b.heat))
		add(UiKit.para("A cold furnace casts at a third of its speed. It cools whenever it has nothing to do.", 14))


func _rate() -> float:
	var r: Dictionary = Defs.RECIPES[b.recipe]
	var sp := b.speed
	if b.def_id in ["machine_shop", "engine_works", "chem_plant"]:
		sp *= Defs.PACES[b.pace][1]
	elif b.def_id == "foundry":
		sp *= 0.35 + 0.65 * b.heat
	return Defs.DAY / float(r.time) * int(r.out) * sp


func _good(key: String, getter: Callable, tip := "") -> Control:
	var v := UiKit.label("", 14, UiKit.INK, true, 500)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n := UiKit.label(Defs.item_name(key), 13, UiKit.INK2)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var im := UiKit.image(Defs.thumb(key), 46)
	im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var c := UiKit.col([im, n, v], 0)
	c.custom_minimum_size.x = 74
	c.tooltip_text = tip
	live.append(func() -> void:
		var x: Array = getter.call()
		v.text = x[0]
		v.add_theme_color_override("font_color", x[1]))
	return c


func _yard() -> void:
	section("Import", "Today's price")
	for k: String in Defs.RAW:
		var price := UiKit.label("", 16, UiKit.INK, true, 500)
		var trend := UiKit.label("", 13, UiKit.INK2)
		trend.custom_minimum_size.x = 52
		trend.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var c := UiKit.card(UiKit.row([UiKit.image(Defs.thumb(k), 36), UiKit.label(Defs.ITEMS[k].name, 15, UiKit.INK, false, 600), UiKit.spacer(), price, trend], 10), func() -> void:
			b.import_kind = k
			b.progress = 0.0
			rebuild(), "", 10)
		if b.import_kind == k:
			var sb := UiKit.box(UiKit.ACCENT_SOFT, 6, 2, UiKit.ACCENT)
			c.get_meta("btn").add_theme_stylebox_override("normal", sb)
			c.get_meta("btn").add_theme_stylebox_override("hover", sb)
		add(c)
		live.append(func() -> void:
			var m: float = sim.price_of(k) / float(Defs.ITEMS[k].price)
			price.text = Defs.money(sim.price_of(k))
			trend.text = "%+d%%" % roundi((m - 1.0) * 100)
			trend.add_theme_color_override("font_color", UiKit.BAD if m > 1.08 else (UiKit.GOOD if m < 0.92 else UiKit.INK2)))
	_stock_list("Deliveries are on the way")


func _stock_list(empty: String) -> void:
	section("In stock")
	var box := UiKit.col([], 4)
	add(box)
	var last := {"v": null}
	live.append(func() -> void:
		if last.v == b.stock and last.v != null:
			return
		last.v = b.stock.duplicate()
		UiKit.clear(box)
		if b.stock.is_empty():
			box.add_child(UiKit.para(empty))
		for k: String in b.stock:
			var r := UiKit.stat_row(Defs.item_name(k), str(b.stock[k]))
			r.add_child(UiKit.image(Defs.thumb(Defs.base_of(k)), 30))
			r.move_child(r.get_child(-1), 0)
			box.add_child(r))


func _power() -> void:
	section("Grid")
	var bar := UiKit.bar(0, 8)
	add(bar)
	stat("Produced here", func() -> String: return "%d MW" % roundi(sim.plant_output(b)), "power")
	stat("Needed by all buildings", func() -> Array:
		return ["%d of %d MW" % [roundi(sim.power_demand), roundi(sim.power_supply)], UiKit.BAD if sim.power_demand > sim.power_supply else UiKit.INK])
	live.append(func() -> void:
		var k := sim.power_demand / maxf(1.0, sim.power_supply)
		bar.value = k
		UiKit.bar_color(bar, UiKit.BAD if k > 1.0 else (Color("c98a12") if k > 0.85 else UiKit.ACCENT)))
	add(UiKit.toggle("Boost: 30% more power, double fuel", b.boost, func(v: bool) -> void: b.boost = v))


func _depot() -> void:
	_stock_list("No crates waiting")
	section("Lorries", "%d lorries, %d crates each" % [Defs.TRUCKS[b.level - 1].count, Defs.TRUCKS[b.level - 1].cap])
	stat("Ready to leave", func() -> String: return str(b.trucks.filter(func(t: Dictionary) -> bool: return t.state == "idle").size()))
	stat("On the road", func() -> String: return str(b.trucks.filter(func(t: Dictionary) -> bool: return t.state != "idle").size()))
	_sell_toggle()


func _station() -> void:
	_stock_list("No goods waiting")
	var t: Dictionary = Defs.TRAINS[b.level - 1]
	section("Train", "%d wagons, %d crates each" % [t.wagons, t.cap])
	stat("Next train", func() -> String:
		match sim.train.state:
			"away":
				return "in %d s" % ceili(sim.train.t)
			"load":
				return "loading"
			"in":
				return "arriving"
		return "leaving", "train")
	add(UiKit.para(["Carries shells and howitzers. Level 2 adds armoured carriers.", "Carries armoured carriers. Level 3 adds tanks and self-propelled guns.", "Carries everything the factory makes on land."][b.level - 1], 14))
	_sell_toggle()


func _sell_toggle() -> void:
	add(UiKit.toggle("Sell spare goods at 70% of the price", b.sell, func(v: bool) -> void: b.sell = v,
		"When off, only goods for directives and contracts are shipped."))


# ----------------------------------------------------------------- crew ------
func _crew() -> void:
	if b.slots() > 0:
		section("Crew")
		stat("Workers", func() -> Array: return ["%d of %d" % [b.staffed, b.slots()], UiKit.BAD if b.staffed < b.slots() else UiKit.INK], "workers")
		stat("Experience", func() -> String: return ["New crew", "Trained, +10% speed", "Skilled, +20% speed", "Expert, +30% speed"][b.stars()], "star")
		var opts := []
		for p: String in PRIORITIES:
			opts.append([p, "", "Who gets workers and goods first when there are not enough"])
		add(UiKit.row([UiKit.label("Priority", 14, UiKit.INK2), UiKit.expand(UiKit.segmented(opts, b.priority, func(i: int) -> void: b.priority = i))], 12))


func _upkeep() -> void:
	section("Building", "Level %d" % b.level)
	if b.def.power > 0:
		stat("Power use", func() -> String: return "%d MW" % roundi(b.power_need()), "power")
	_section()
	if b.road_link and b.def.cat == "production":
		stat("Road access", func() -> String: return "+10% speed", "road")
	if b.def_id in ["machine_shop", "engine_works"] or b.condition < 99.0:
		var bar := UiKit.bar(1, 8)
		stat("Condition", func() -> Array:
			bar.value = b.condition / 100.0
			UiKit.bar_color(bar, UiKit.BAD if b.condition < 35 else (Color("c98a12") if b.condition < 60 else UiKit.GOOD))
			return ["%d%%" % roundi(b.condition), UiKit.BAD if b.condition < 60 else UiKit.INK], "wrench")
		add(bar)
		var fix := action("Service now", func() -> void: sim.service(b), func() -> String:
			return "In good shape" if b.condition >= 99.0 else ("" if sim.can_pay(sim.service_cost(b)) else "Not enough money"))
		live.append(func() -> void: fix.text = "Service now" if b.condition >= 99.0 else "Service, " + Defs.money(sim.service_cost(b)))
		add(UiKit.row([UiKit.toggle("Automatic", b.auto_service, func(v: bool) -> void: b.auto_service = v, "Serviced whenever condition drops below 60%"), UiKit.spacer(), fix]))
	if b.level < 3:
		var up := action("Upgrade to level %d, %s" % [b.level + 1, Defs.money(sim.upgrade_cost(b))], func() -> void:
			if sim.upgrade(b):
				Sfx.play("success", 0.6)
				rebuild(), func() -> String: return sim.check_upgrade(b), "Primary", "up")
		add(up)
		var note := UiKit.para(_upgrade_note(), 14)
		add(note)
		live.append(func() -> void:
			var why := sim.check_upgrade(b)
			note.text = why if why != "" else _upgrade_note())
	var pause := UiKit.button("", func() -> void:
		b.active = not b.active
		rebuild(), "", "")
	pause.text = "Pause" if b.active else "Resume"
	pause.icon = Defs.icon("pause" if b.active else "play")
	add(UiKit.row([UiKit.expand(pause), UiKit.expand(_demolish_button())]))


func _demolish_button() -> Button:
	return UiKit.button("Demolish, +" + Defs.money(sim.refund_of(b)), func() -> void:
		sim.demolish(b.id)
		Sfx.play("demolish", 0.7), "Danger", "demolish")


func _upgrade_note() -> String:
	var n := b.level
	match b.def_id:
		"truck_depot":
			return "%d lorries carrying %d crates each" % [Defs.TRUCKS[n].count, Defs.TRUCKS[n].cap]
		"rail_station":
			return "%d wagons, and %s" % [Defs.TRAINS[n].wagons, ["armoured carriers can be loaded", "tanks and self-propelled guns can be loaded"][n - 1]]
		"power_plant":
			return "60% more power"
		"housing":
			return "40 more beds"
		"canteen":
			return "Feeds 60 more workers"
		"warehouse":
			return "Holds 40 more of every item"
	return "40% more speed, 30% more power use"
