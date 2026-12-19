class_name LinkPanel
extends SidePanel
## One connection: what it carries, which vehicles drive there and how many. Vehicles are bought and sold here.

var id := 0
var _choose := false      ## the list of vehicle types is open


func show_route(route: int, h: Hud) -> LinkPanel:
	id = route
	title = "Connection"
	setup(h)
	return self


static func thumb(type: String, size_: int) -> TextureRect:
	return UiKit.pic(FleetView.MODEL[type], size_)


## Goods of a connection that its vehicles cannot lift.
static func left_behind(s: Sim, r: Dictionary) -> Array:
	var a: Building = s.buildings[r.a]
	var b: Building = s.buildings[r.b]
	return (s.transport.cargo(a, b) + s.transport.cargo(b, a)).filter(func(k: String) -> bool: return not Fleet.can_carry(r.type, k))


## The cheapest vehicle that lifts everything here, "" when there is no room for any.
static func stronger(s: Sim, r: Dictionary) -> String:
	var goods := left_behind(s, r)
	for type: String in Fleet.ORDER:
		if goods.all(func(k: String) -> bool: return Fleet.can_carry(type, k)) and s.transport.check_type(r.id, type) in ["", "Not enough money"]:
			return type
	return ""


## [text, colour] for a connection.
static func state_of(s: Sim, r: Dictionary) -> Array:
	if r.error != "":
		return [r.error, UiKit.BAD]
	if s.transport.rigs_of(r.id).is_empty():
		return ["No vehicle", UiKit.BAD]
	var lost := left_behind(s, r)
	if not lost.is_empty():
		return ["Cannot lift " + Defs.item_name(lost[0]).to_lower(), UiKit.WARN]
	return ["%s goods a day" % PlantFacts.amount(r.flow) if r.flow > 0.05 else "Waiting for goods", UiKit.INK2]


## A line for lists: from where to where, the vehicles, the state. near: the building whose panel it is in.
static func row_of(hud: Hud, live: Array[Callable], r: Dictionary, near: Building = null) -> Control:
	var s := hud.sim
	var a: Building = s.buildings[r.a]
	var b: Building = s.buildings[r.b]
	var head := "%s → %s" % [a.def.name, b.def.name]
	if near:
		head = ("To " + b.def.name) if near == a else ("From " + a.def.name)
	var state := UiKit.label("", 13, UiKit.INK2)
	var count := UiKit.label("", 16, UiKit.INK, true, 600)
	var name_ := UiKit.label(head, 15, UiKit.INK, false, 600)
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var txt := UiKit.col([name_, state], 0)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live.append(func() -> void:
		if not s.transport.routes.has(r.id):
			return
		var x := state_of(s, r)
		state.text = x[0]
		state.add_theme_color_override("font_color", x[1])
		count.text = "× %d" % s.transport.rigs_of(r.id).size())
	return UiKit.card(UiKit.row([thumb(r.type, 44), txt, count], 10), hud.show_link.bind(r.id), "", 8, Fleet.TYPES[r.type].name)


func _build() -> void:
	if not sim.transport.routes.has(id):
		return
	var t := sim.transport
	var r: Dictionary = t.routes[id]
	var a: Building = sim.buildings[r.a]
	var b: Building = sim.buildings[r.b]
	var spec: Dictionary = Fleet.TYPES[r.type]
	hud.world.yard.mark(false, id)
	add(UiKit.row([_end(a), UiKit.label("→" if t.cargo(b, a).is_empty() else "↔", 24, UiKit.INK3), _end(b)], 8))
	var goods := UiKit.row([], 6)
	var shown := t.cargo(a, b)
	for k: String in t.cargo(b, a):
		if not k in shown:
			shown.append(k)
	for k: String in shown.slice(0, 8):
		var im := UiKit.pic(k, 36, Color.WHITE if Fleet.can_carry(r.type, k) else Color(1, 1, 1, 0.3))
		im.tooltip_text = Defs.item_name(k)
		im.mouse_filter = Control.MOUSE_FILTER_STOP
		goods.add_child(im)
	add(goods)
	var lost := left_behind(sim, r)
	if not lost.is_empty() and r.error == "":
		var names := lost.map(func(k: String) -> String: return Defs.item_name(k).to_lower())
		var text := UiKit.para("The %s cannot lift %s." % [spec.name.to_lower(), ", ".join(names)], 14, UiKit.INK)
		var c := UiKit.col([text], 8)
		var better := stronger(sim, r)
		if better != "":
			c.add_child(action("Change to %s, %s" % [Fleet.TYPES[better].name.to_lower(), _price(better)], func() -> void: _set_type(better),
				func() -> String: return t.check_type(id, better) if t.routes.has(id) else "", "Primary"))
		add(UiKit.panel(c, "Accent"))

	section("Vehicles", "%s a day each" % Defs.money(spec.run))
	var n := UiKit.label("", 22, UiKit.INK, true, 600)
	n.custom_minimum_size.x = 34
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var less := action("", func() -> void: t.sell(id), func() -> String: return "" if t.rigs_of(id).size() > 1 else "The last one. Remove the connection instead", "", "minus")
	var more := action("", func() -> void:
		if t.buy(id):
			Sfx.play("connect"), func() -> String: return t.check_buy(id) if t.routes.has(id) else "", "", "plus")
	var name_ := UiKit.col([UiKit.label(spec.name, 16, UiKit.INK, false, 600), UiKit.label("One more: " + Defs.money(spec.cost), 13, UiKit.INK2)], 0)
	add(UiKit.row([thumb(r.type, 64), UiKit.expand(name_), less, n, more], 8))
	var why := UiKit.para("", 13, UiKit.INK2)
	add(why)
	live.append(func() -> void:
		if not t.routes.has(id):
			return
		n.text = str(t.rigs_of(id).size())
		why.text = t.check_buy(id)
		why.visible = why.text != "")
	add(UiKit.button("Other vehicle", func() -> void:
		_choose = not _choose
		rebuild(), "", "forklift"))
	if _choose:
		for type: String in Fleet.ORDER:
			if type != r.type:
				add(_choice(type))

	section("Traffic")
	stat("State", func() -> Array: return state_of(sim, r))
	stat("Road", func() -> String: return _roads(t))
	stat("Carried so far", func() -> String: return "%d goods" % r.sent)
	stat("On the way", func() -> String: return "%d of %d" % [t.rigs_of(id).filter(func(v: Rig) -> bool: return v.state == "drive").size(), t.rigs_of(id).size()])
	add(UiKit.button("Remove, +" + Defs.money(t.rigs_of(id).size() * spec.cost * Fleet.SELL), func() -> void:
		t.remove(id)
		Sfx.play("demolish", 0.7), "Danger", "demolish"))


## What the way is made of and how fast this vehicle is on it.
func _roads(t: Transport) -> String:
	if not t.routes.has(id) or t.routes[id].error != "":
		return "–"
	var r: Dictionary = t.routes[id]
	var run := {}
	var all := 0.0
	var time := 0.0
	if r.bays[0].is_empty() or r.bays[1].is_empty():
		return "–"
	var way: Array = t._leg(r.type, r.bays[0][0], r.bays[1][0], 1)
	if way.is_empty():
		return "–"
	var m: Dictionary = way[0].metres()
	for k: int in m:
		if sim.roads.has(k):
			var kind: String = sim.roads[k].kind
			run[kind] = float(run.get(kind, 0.0)) + m[k]
			all += m[k]
			time += m[k] / Fleet.pace(r.type, kind)
	if all == 0.0:
		return "Forest road"
	var main: String = run.keys().reduce(func(a: String, b: String) -> String: return a if run[a] >= run[b] else b)
	var pace := roundi(all / time * 100.0)
	return "%s, %s" % ["Mostly " + Defs.ROADS[main].name.to_lower() if run.size() > 1 else Defs.ROADS[main].name, "full speed" if pace > 99 else "%d%% speed" % pace]


func _end(b: Building) -> Control:
	var l := UiKit.label(b.def.name, 13, UiKit.INK, false, 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var im := UiKit.pic(b.def_id, 64)
	im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return UiKit.expand(UiKit.card(UiKit.col([im, l], 2), func() -> void:
		hud.world.camera.focus(b.center(), minf(hud.world.camera.dist, 110))
		hud.world.select(b.id)
		hud._on_picked(b), "Ghost", 6, "Show this building"))


## What the change costs after the old vehicles are sold.
func _price(type: String) -> String:
	var r: Dictionary = sim.transport.routes[id]
	var back: float = sim.transport.rigs_of(id).size() * Fleet.TYPES[r.type].cost * Fleet.SELL
	var left := float(Fleet.TYPES[type].cost) - back
	return Defs.money(left) if left >= 0.0 else "%s back" % Defs.money(-left)


func _choice(type: String) -> Control:
	var spec: Dictionary = Fleet.TYPES[type]
	var text := UiKit.para(spec.desc, 13)
	var head := UiKit.row([UiKit.label(spec.name, 15, UiKit.INK, false, 600), UiKit.spacer(), UiKit.label(_price(type), 14, UiKit.INK2, true, 500)])
	var c := UiKit.card(UiKit.row([thumb(type, 60), UiKit.expand(UiKit.col([head, text], 0))], 10), func() -> void: _set_type(type), "", 8)
	var why := sim.transport.check_type(id, type)
	if why != "":
		text.text = why
		c.modulate.a = 0.55
		c.get_meta("btn").disabled = true
	return c


func _set_type(type: String) -> void:
	_choose = false
	if sim.transport.set_type(id, type):
		Sfx.play("connect")
	rebuild()
