class_name ProductionView
extends Control
## The flow sheet of the plant on blueprint: every product from raw material to delivery, or the whole plant at once.
## Cards are stages with their real numbers, bands are goods: the solid part flows now, the pale part is what the next
## stage could use. Numbers come from PlantFacts twice a second; nothing runs while the sheet is closed.

const ALL := "all"
const OUT := "out"           ## the stage behind the product: delivery
const SIDE := 226.0

static var product := ALL    ## the sheet that was open last

var hud: Hud
var sim: Sim
var facts: PlantFacts
var _nodes := {}             ## key -> {rect, stage, col, name}
var _gap := 90.0             ## between two columns
var _bands := []             ## [{from, to, pts, wide, need, now, text, note, bad, route}]
var _over := ""              ## key of the card under the mouse
var _over_band := -1
var _lit := {}               ## cards that belong to it
var _fault := {}             ## see PlantFacts
var _fault_key := ""
var _rest := 0.0
var _slow := 0.0
var _paper: Control
var _list: VBoxContainer
var _rows := {}              ## product -> [note, dot, button]
var _title: Label
var _lamp: TextureRect
var _say: Label
var _show_btn: Button
var _act_btn: Button
var _card: StyleBoxTexture
var _note: StyleBoxTexture
var _pics := {}              ## pictures that are drawn: they would be unloaded between two frames otherwise
var _signs: Array[Rect2] = []
var _found := {}             ## product -> what holds its chain up
var _queue := []             ## products to look into again


func setup(h: Hud, first := "") -> void:
	hud = h
	sim = h.sim
	facts = h.facts
	if first != "":
		product = first
	if product != ALL and not sim.unlock(product):
		product = ALL
	_card = UiKit.surface("card", 8, 0, Vector4.ZERO)
	_note = UiKit.surface("note", 28, 12, Vector4.ZERO)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 14
	offset_right = -14
	offset_top = 72
	offset_bottom = -96
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title = UiKit.caps("Production", 17, UiKit.CREAM)
	var head := UiKit.row([UiKit.spacer(6, 1), UiKit.icon("production", 20, UiKit.CREAM2), _title, UiKit.spacer()], 8)
	_legend(head)
	head.add_child(UiKit.button("", hud.close_flow, "Dark", "close", "Close (Esc or P)"))
	_list = UiKit.col([], 2)
	var left := UiKit.panel(UiKit.scroll(_list), "Sheet")
	left.custom_minimum_size.x = SIDE
	_paper = Control.new()
	_paper.clip_contents = true
	_paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_paper.draw.connect(_draw_paper)
	_paper.gui_input.connect(_on_paper)
	_paper.mouse_exited.connect(_hover.bind(""))
	_paper.resized.connect(func() -> void:
		_look()
		_paper.queue_redraw())
	_lamp = UiKit.icon("lamp", 22, UiKit.LAMP_GOOD)
	_say = UiKit.para("", 16, UiKit.CREAM)
	_show_btn = UiKit.button("Show", func() -> void:
		if sim.buildings.has(_fault.get("at", 0)):
			hud.go_to(sim.buildings[_fault.at]), "Key", "show", "Fly there")
	_act_btn = UiKit.button("", func() -> void:
		hud.act(_fault.get("do", []))
		_rest = 0.0
		_slow = 0.0, "Signal")
	var strip := UiKit.row([UiKit.spacer(4, 1), _lamp, _say, _show_btn, _act_btn, UiKit.spacer(2, 1)], 10)
	strip.custom_minimum_size.y = 44
	var right := UiKit.col([_paper, strip], 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var both := UiKit.row([left, right], 6)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame := UiKit.panel(UiKit.col([head, both], 4), "Frame")
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	_fill_list()
	_refresh_list()
	UiKit.pop_in(self)


func _legend(into: Control) -> void:
	for l: Array in [["flows now", 0.85], ["needed at full work", 0.3]]:
		var c := ColorRect.new()
		c.color = Color(UiKit.GOODS.steel, l[1])
		c.custom_minimum_size = Vector2(26, 8)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		into.add_child(c)
		into.add_child(UiKit.label(l[0], 14, UiKit.CREAM2))
		into.add_child(UiKit.spacer(8, 1))


func _fill_list() -> void:
	UiKit.clear(_list)
	_rows = {}
	for p: String in [ALL] + Defs.PRODUCT_ORDER.filter(sim.unlock):
		var name_ := "Whole plant" if p == ALL else Defs.item_name(p)
		var note := UiKit.label("", 13, UiKit.INK2)
		var dot := UiKit.image(World.dot_texture(), 10)
		var pic_ := UiKit.icon("production", 34, UiKit.INK2) if p == ALL else UiKit.pic(p, 40)
		var c := UiKit.card(UiKit.row([pic_, UiKit.expand(UiKit.col([UiKit.label(name_, 15, UiKit.INK, false, 600), note], 0)), dot], 8), _choose.bind(p), "Ghost", 7)
		_rows[p] = [note, dot, c.get_meta("btn")]
		_list.add_child(c)
	_mark()


func _choose(p: String) -> void:
	product = p
	_over = ""
	_over_band = -1
	_mark()
	_refresh_fault()
	_look()
	_paper.queue_redraw()


func _mark() -> void:
	for p: String in _rows:
		var b: Button = _rows[p][2]
		for k: String in ["normal", "hover"]:
			b.remove_theme_stylebox_override(k)
		if p == product:
			UiKit.choose(b)
	_title.text = "Production" if product == ALL else "Production: " + Defs.item_name(product)


## The products with their state, all at once when the sheet opens, later one by one.
func _refresh_list() -> void:
	for p: String in _rows:
		if p != ALL:
			_look_into(p)
	_show_list()


func _look_into(p: String) -> void:
	_found[p] = facts.bottleneck(p) if not facts.makers(p).is_empty() else {}


func _show_list() -> void:
	var bad := 0
	for p: String in _rows:
		if p == ALL:
			continue
		var halls := facts.makers(p)
		var c: Dictionary = _found.get(p, {})
		var made := 0.0
		for b: Building in halls:
			made += facts.output(b)
		_rows[p][0].text = "Not made" if halls.is_empty() else "%s a day" % PlantFacts.amount(made)
		_rows[p][1].modulate = UiKit.INK3 if halls.is_empty() else (UiKit.GOOD if c.is_empty() else [UiKit.GOOD, Color("d19a26"), UiKit.BAD][c.bad])
		bad += 1 if not c.is_empty() else 0
	_rows[ALL][0].text = "All chains run well" if bad == 0 else ("1 chain held up" if bad == 1 else "%d chains held up" % bad)
	_rows[ALL][1].modulate = UiKit.GOOD if bad == 0 else Color("d19a26")
	_refresh_fault()


func _refresh_fault() -> void:
	_fault = {}
	if product == ALL:
		for p: String in Defs.PRODUCT_ORDER:
			var c: Dictionary = _found.get(p, {})
			if not c.is_empty() and (_fault.is_empty() or c.bad > _fault.bad):
				_fault = c
	else:
		_fault = facts.bottleneck(product)
	_fault_key = _key_of(_fault)
	_lamp.modulate = UiKit.LAMP_GOOD if _fault.is_empty() else (UiKit.LAMP_BAD if _fault.bad == 2 else UiKit.LAMP_WARN)
	_say.text = _fault.get("text", "Nothing holds this chain up." if product != ALL else "Nothing holds the plant up.")
	_show_btn.visible = _fault.get("at", 0) != 0 and _fault.do != ["show", _fault.at]
	_act_btn.visible = _fault.get("act", "") != ""
	_act_btn.text = _fault.get("act", "")
	_act_btn.theme_type_variation = "Key" if _act_btn.text.begins_with("Show") else "Signal"


## The card that a finding is about.
func _key_of(c: Dictionary) -> String:
	if c.is_empty():
		return ""
	var b: Building = sim.buildings.get(c.at)
	if b:
		if b.role in ["truck_depot", "rail_station"]:
			return OUT
		return b.import_kind if b.role == "raw_yard" else (Defs.base_of(b.recipe) if b.recipe != "" else "")
	if c.do.size() > 1 and c.do[0] == "build":
		for k: String in (PlantFacts.tree(product) if product != ALL else Defs.RECIPES.keys()):
			if PlantFacts.maker_of(k) == c.do[1] and facts.makers(k).is_empty():
				return k
	return ""


# ================================================================== layout ==
func _process(dt: float) -> void:
	_rest -= dt
	_slow -= dt
	if not _queue.is_empty():   # one chain a picture
		_look_into(_queue.pop_back())
		if _queue.is_empty():
			_show_list()
	elif _slow <= 0.0:
		_slow = 2.0
		_queue = _rows.keys().filter(func(p: String) -> bool: return p != ALL)
	elif _rest <= 0.0:
		_rest = 0.5
		_look()
		_paper.queue_redraw()


## Works out every card and band. Positions follow from the recipes alone, so nothing jumps while one looks.
func _look() -> void:
	var s := _paper.size
	if s.x < 100.0 or s.y < 100.0:
		return
	_nodes = {}
	var cols: Array[Array] = [[], [], [], []]
	var keys: Array = PlantFacts.tree(product) if product != ALL else _plant_goods()
	for k: String in keys:
		cols[PlantFacts.depth(k)].append(k)
	cols = cols.filter(func(c: Array) -> bool: return not c.is_empty())
	cols.append(["truck_depot", "rail_station"] if product == ALL else [OUT])
	var big := product != ALL
	var wide := clampf((s.x - 40.0) / (cols.size() * 1.6 - 0.6), 130.0, 210.0)
	_gap = (s.x - 40.0 - wide * cols.size()) / (cols.size() - 1)
	for i in cols.size():
		var n: int = cols[i].size()
		var high := minf(132.0 if big else 66.0, (s.y - 48.0) / n - 8.0)
		var step := minf((s.y - 40.0) / n, high * (1.9 if big else 2.1))
		for j in n:
			var k: String = cols[i][j]
			var y := s.y * 0.5 + (j - (n - 1) * 0.5) * step - high * 0.5
			if big and n == 1 and cols.size() > 3 and i > 0 and i < cols.size() - 2:
				y -= high * 0.25   # so that the bands that pass it can be seen
			_nodes[k] = {"rect": Rect2(20.0 + i * (wide + _gap), y, wide, high).abs(), "stage": facts.stage(k) if Defs.RECIPES.has(k) or k in Defs.RAW else {}, "col": i}
	_make_bands()
	if _over != "" and not _nodes.has(_over):
		_over = ""


func _plant_goods() -> Array:
	var out := Defs.RAW.duplicate()
	for k: String in ["parts", "explosives", "castings", "engine"]:
		if sim.unlock(PlantFacts.maker_of(k)):
			out.append(k)
	for p: String in Defs.PRODUCT_ORDER:
		if sim.unlock(p):
			out.append(p)
	return out


func _make_bands() -> void:
	_bands = []
	for to: String in _nodes:
		if Defs.RECIPES.has(to):
			for k: String in Defs.recipe(Defs.BUILDINGS[PlantFacts.maker_of(to)], to).in:
				if _nodes.has(k):
					_bands.append(_band(k, to))
	for p: String in _nodes:
		if Defs.PRODUCTS.has(p):
			if product != ALL:
				_bands.append(_band(p, OUT))
			else:
				_bands.append(_band(p, "rail_station" if Defs.PRODUCTS[p].ship != "light" or sim.first_role("truck_depot") == null else "truck_depot"))
	# widths: the fullest side of a card decides the scale
	var most := 0.001
	for k: String in _nodes:
		var a := 0.0
		var b := 0.0
		for x: Dictionary in _bands:
			if x.from == k:
				a += x.need
			if x.to == k:
				b += x.need
		most = maxf(most, maxf(a, b) / (_nodes[k].rect.size.y * 0.8))
	var scale_ := minf(1.0 / most, 9.0)
	for x: Dictionary in _bands:
		x.wide = maxf(x.need * scale_, 3.0)
		x.solid = minf(x.now * scale_, x.wide)
		if x.now > 0.01:
			x.solid = maxf(x.solid, 2.5)
	# side by side at each card, in the order of the other ends
	for k: String in _nodes:
		for side: String in ["from", "to"]:
			var other := "to" if side == "from" else "from"
			var l := _bands.filter(func(x: Dictionary) -> bool: return x[side] == k)
			l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _nodes[a[other]].rect.get_center().y < _nodes[b[other]].rect.get_center().y)
			var r: Rect2 = _nodes[k].rect
			var sum := 0.0
			for x: Dictionary in l:
				sum += x.wide
			var air := clampf((r.size.y * 0.86 - sum) / maxf(1.0, l.size()), 0.0, 18.0)
			var y := r.get_center().y - (sum + air * (l.size() - 1)) * 0.5
			for x: Dictionary in l:
				x["y_" + side] = y + x.wide * 0.5
				y += x.wide + air
	for x: Dictionary in _bands:
		var a := Vector2(_nodes[x.from].rect.end.x, x.y_from)
		var b := Vector2(_nodes[x.to].rect.position.x, x.y_to)
		var pts := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			pts.append(Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, smoothstep(0.08, 0.92, t))))
		x.pts = pts


## One good on its way from a stage to the next. need and now are in pallets a day.
func _band(k: String, to: String) -> Dictionary:
	var st: Dictionary = _nodes[k].stage
	var now := 0.0
	var need := 0.0
	var starve := false
	if Defs.RECIPES.has(to):
		var rec := Defs.recipe(Defs.BUILDINGS[PlantFacts.maker_of(to)], to)
		var per: float = float(rec.in.get(k, 0)) / int(rec.out)
		now = float(_nodes[to].stage.made) * per
		need = float(_nodes[to].stage.most) * per
		starve = _nodes[to].stage.makers.any(func(b: Building) -> bool: return b.status == "no_input" and b.count(k) < int(b.rec.in[k]))
	else:
		now = float(facts.sold.get(k, st.made))
		need = maxf(st.most, st.need)
	var n := float(Fleet.pallet(k))
	var x := {"from": k, "to": to, "now": now / n, "need": maxf(need, now) / n, "text": "%s a day" % PlantFacts.amount(now), "note": "", "bad": false, "route": 0, "rigs": 0}
	# who carries it
	var rigs := 0
	var flow := 0.0
	var room := 0.0
	var direct := 0
	var links := 0
	for w: Array in facts.ways(k):
		var b: Building = w[2]
		var last := b.role in ["truck_depot", "rail_station"] if to in [OUT, "truck_depot", "rail_station"] else b.recipe != "" and Defs.base_of(b.recipe) == to
		if not last and b.role != "warehouse":
			continue
		links += 1
		rigs += sim.transport.rigs_of(w[0].id).size()
		if last:
			var h := facts.haul(w[0], k)
			flow += h[0]
			room += h[1]
			direct += 1
			if x.route == 0 or w[0].error != "":
				x.route = w[0].id
	if Fleet.self_driving(k):
		x.note = "by itself"
	elif links == 0 or direct == 0:
		if not st.makers.is_empty() and (to == OUT or not _nodes[to].stage.is_empty() and not _nodes[to].stage.makers.is_empty()):
			x.note = "not connected"
			x.bad = true
	elif room <= 0.0:
		x.note = "blocked"
		x.bad = true
	else:
		x.note = "%d%% full" % roundi(clampf(flow / room, 0.0, 1.0) * 100)
		x.rigs = rigs
	x.starve = starve
	return x


# ================================================================= drawing ==
func _draw_paper() -> void:
	var s := _paper.size
	_paper.draw_texture_rect(UiKit.texture("blueprint"), Rect2(Vector2.ZERO, s), true)
	_paper.draw_rect(Rect2(Vector2(6, 6), s - Vector2(12, 12)), Color(UiKit.CHALK, 0.35), false, 1.0)
	_signs = []
	for i in _bands.size():
		_draw_band(_bands[i], i)
	for k: String in _nodes:
		_draw_node(k)
	if product != ALL or _over != "" or _over_band >= 0:
		for i in _bands.size():
			_draw_note(_bands[i], i)


## 1 = in the light, less when something else is.
func _light(x: Dictionary, i: int) -> float:
	if _over_band >= 0:
		return 1.0 if i == _over_band else 0.25
	if _over != "":
		return 1.0 if _lit.has(x.from) and _lit.has(x.to) and (x.from == _over or x.to == _over or _lit[x.from] == _lit[x.to] or _lit[x.to] == 0 or _lit[x.from] == 0) else 0.15
	return 1.0


func _draw_band(x: Dictionary, i: int) -> void:
	var col := UiKit.good_color(x.from)
	var k := _light(x, i)
	_strip(x.pts, x.wide, Color(col, 0.26 * k))
	if x.solid > 0.0:
		_strip(x.pts, x.solid, Color(col, 0.9 * k))
	if x.bad or x.starve and (product != ALL or x.from == _fault_key):
		for side: float in [-0.5, 0.5]:
			var l := PackedVector2Array()
			for p: Vector2 in x.pts:
				l.append(p + Vector2(0, (x.wide + 3.0) * side))
			_paper.draw_polyline(l, Color(UiKit.LAMP_BAD, 0.9 * k), 1.5, true)
	var end: Vector2 = x.pts[-1]   # an arrow shows which way
	var a := maxf(6.0, x.solid * 0.5 + 3.0)
	_paper.draw_colored_polygon(PackedVector2Array([end + Vector2(-a, -a), end, end + Vector2(-a, a)]), Color(col.lightened(0.25), k))


func _strip(pts: PackedVector2Array, wide: float, col: Color) -> void:
	_paper.draw_polyline(pts, col, wide, true)


## Amount and transport of a band, on a small dark sign in its middle.
func _draw_note(x: Dictionary, i: int) -> void:
	if _light(x, i) < 1.0 or product == ALL and _over_band != i and x.from != _over and x.to != _over:
		return
	if x.now <= 0.01 and not x.bad and product != ALL and (_nodes[x.from].stage.makers.is_empty() or _nodes[x.to].stage.get("makers", [0]).is_empty()):
		return   # this step does not exist yet
	# in the gap before the receiver, where every band is alone with its arrow
	var half := _gap * 0.5
	var mid: float = x.pts[-1].x - half
	if product == ALL and x.from == _over:
		mid = x.pts[0].x + half
	var t := clampf((mid - x.pts[0].x) / (x.pts[-1].x - x.pts[0].x), 0.0, 1.0)
	var p: Vector2 = x.pts[clampi(roundi(t * 24.0), 0, 24)]
	var f := UiKit.font(false, 600)
	var f2 := UiKit.font()
	var lines := [x.text, x.note] if x.note != "" else [x.text]
	var pad := 8.0
	if _gap < 76.0:   # little room: the rest is in the tooltip
		lines = [x.note if x.bad and x.note != "" else x.text]
		pad = 4.0
	var w := 0.0
	for j in lines.size():
		w = maxf(w, (f if j == 0 else f2).get_string_size(lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var r := Rect2(p - Vector2(w * 0.5 + pad, 10.0 * lines.size() + 1.0), Vector2(w + pad * 2.0, 18.0 * lines.size() + 4.0))
	r.position.x = clampf(r.position.x, 8.0, _paper.size.x - r.size.x - 8.0)
	for tries in 12:   # signs make room for each other
		var hit := _signs.filter(func(q: Rect2) -> bool: return q.grow(1.0).intersects(r))
		if hit.is_empty():
			break
		r.position.y = hit[0].end.y + 2.0 if tries < 8 else hit[0].position.y - r.size.y - 2.0
	_signs.append(r)
	_paper.draw_style_box(_note, r)
	for j in lines.size():
		_paper.draw_string(f if j == 0 else f2, r.position + Vector2(0, 15.0 + 17.0 * j), lines[j], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, UiKit.CREAM if j == 0 else (UiKit.LAMP_BAD if x.bad else UiKit.CREAM2))


func _draw_node(k: String) -> void:
	var r: Rect2 = _nodes[k].rect
	var st: Dictionary = _nodes[k].stage
	var out := st.is_empty()
	var none: bool = not out and st.makers.is_empty()
	var big := product != ALL
	_paper.draw_style_box(_card, r)
	_paper.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), UiKit.good_color(k) if not out else UiKit.CREAM2)
	var bad := k == _fault_key and not _fault.is_empty()
	if bad:
		_paper.draw_rect(r.grow(1.5), UiKit.BAD if _fault.bad == 2 else Color("d19a26"), false, 3.0)
	var tight := big and r.size.x < 160.0   # large letters on a small screen
	var pic_ := (24.0 if tight else 38.0) if big else minf(r.size.y - 12.0, 42.0)
	var tex := _pic(k)
	if out and k == OUT:
		tex = _pic("truck_depot" if Defs.PRODUCTS[product].ship == "light" and sim.first_role("truck_depot") else "rail_station")
	if tex:
		_paper.draw_texture_rect(tex, Rect2(r.position + Vector2(8 if tight else 10, 9 if big else (r.size.y - pic_) * 0.5), Vector2(pic_, pic_)), false, Color.WHITE if not none else Color(1, 1, 1, 0.4))
	var x := r.position.x + (12.0 if tight else 15.0) + pic_
	var room := r.end.x - x - (2.0 if tight else 5.0)
	if out:
		_draw_out(k, r, x, room, big)
	elif big:
		_text(Vector2(x, r.position.y + 23), Defs.item_name(k), 13 if tight else 14, UiKit.INK, room, 600)
		var who: String = Defs.BUILDINGS[PlantFacts.maker_of(k)].name
		_text(Vector2(x, r.position.y + 41), who if none or k in Defs.RAW else "%d × %s" % [st.makers.size(), who], 13, UiKit.INK2, room)
		var left := r.position.x + 14.0
		var full := r.size.x - 24.0
		if none:
			var other := facts.others(k)
			_text(Vector2(left, r.position.y + 76), "Nobody makes it", 14, UiKit.BAD, full, 600)
			_text(Vector2(left, r.position.y + 95), "Click to build" if other.is_empty() else "Set to " + Defs.item_name(other[0].recipe), 13, UiKit.INK2, full)
		else:
			_bar(Rect2(left, r.position.y + 60, full, 6), st.busy)
			_line(left, r.position.y + 83, full, "At work", "%d%%" % roundi(st.busy * 100), UiKit.INK)
			var low: bool = st.need > 0.0 and st.made < st.need * 0.85
			_line(left, r.position.y + 101, full, "Made" if tight else "Made / needed", "%s / %s" % [PlantFacts.amount(st.made), PlantFacts.amount(st.need)] if st.need > 0.0 else PlantFacts.amount(st.made), UiKit.WARN if low else UiKit.INK)
			if r.size.y > 118.0:
				_line(left, r.position.y + 119, full, "In stock", str(st.stock), UiKit.INK)
	else:
		_text(Vector2(x, r.position.y + r.size.y * 0.5 - 3.0), Defs.item_name(k), 14, UiKit.INK if not none else UiKit.INK3, room, 600)
		var t := "Not made" if none else "%s a day" % PlantFacts.amount(st.made)
		_text(Vector2(x, r.position.y + r.size.y * 0.5 + 14.0), t, 13, UiKit.INK2, room)
		if not none:
			_bar(Rect2(x, r.end.y - 9.0, room, 4), st.busy)
	if _over != "" and not _lit.has(k) or _over_band >= 0 and _bands[_over_band].from != k and _bands[_over_band].to != k:
		_paper.draw_rect(r.grow(2.0), Color(UiKit.BLUE, 0.62))
	elif k == _over:
		_paper.draw_rect(r.grow(1.5), Color(UiKit.LAMP_WARN), false, 2.0)


func _pic(id: String) -> Texture2D:
	if not _pics.has(id):
		_pics[id] = Defs.thumb(id)
	return _pics[id]


## The last card: how the product leaves the plant and who waits for it.
func _draw_out(k: String, r: Rect2, x: float, room: float, big: bool) -> void:
	if not big:
		var day := 0.0
		for b: Dictionary in _bands:
			if b.to == k:
				day += b.now
		_text(Vector2(x, r.get_center().y - 3.0), "By lorry" if k == "truck_depot" else "By train", 14, UiKit.INK, room, 600)
		_text(Vector2(x, r.get_center().y + 14.0), ("%s pallets a day" % PlantFacts.amount(day)) if sim.first_role(k) else "Not built", 13, UiKit.INK2, room)
		return
	var st := facts.stage(product)
	_text(Vector2(x, r.position.y + 23), "Delivery", 15, UiKit.INK, room, 600)
	_text(Vector2(x, r.position.y + 41), "by train" if Defs.PRODUCTS[product].ship != "light" else "by lorry or train", 13, UiKit.INK2, room)
	var left := r.position.x + 14.0
	var full := r.size.x - 24.0
	var waits := 0
	for b: Building in sim.buildings.values():
		if b.role in ["truck_depot", "rail_station"]:
			for s: String in b.stock:
				if Defs.base_of(s) == product:
					waits += int(b.stock[s])
	_line(left, r.position.y + 69, full, "Ordered", str(st.ordered) if st.ordered else "nothing", UiKit.INK)
	_line(left, r.position.y + 87, full, "Ready to leave", str(waits), UiKit.INK)
	_line(left, r.position.y + 105, full, "Delivered so far", str(int(sim.delivered.get(product, 0))), UiKit.INK)


func _bar(r: Rect2, v: float) -> void:
	_paper.draw_rect(r, Color("cfc8b1"))
	_paper.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), UiKit.ACCENT if v > 0.5 else (Color("d19a26") if v > 0.2 else UiKit.BAD))


func _line(x: float, y: float, w: float, name_: String, value: String, col: Color) -> void:
	_paper.draw_string(UiKit.font(), Vector2(x, y), name_, HORIZONTAL_ALIGNMENT_LEFT, w, 13, UiKit.INK2)
	_paper.draw_string(UiKit.font(false, 600), Vector2(x, y), value, HORIZONTAL_ALIGNMENT_RIGHT, w, 13, col)


## Text that ends with dots when it does not fit.
func _text(p: Vector2, t: String, size_: int, col: Color, room: float, weight := 400) -> void:
	var f := UiKit.font(false, weight)
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
		while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
			t = t.left(-1)
		t = t.strip_edges() + "…"
	_paper.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col)


# =================================================================== mouse ==
func _at(p: Vector2) -> String:
	for k: String in _nodes:
		if _nodes[k].rect.has_point(p):
			return k
	return ""


func _band_at(p: Vector2) -> int:
	var best := -1
	var near := 9.0
	for i in _bands.size():
		var d: float = Geo.distance_to_line(p, _bands[i].pts) - _bands[i].wide * 0.5
		if d < near:
			near = d
			best = i
	return best


func _on_paper(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover(_at(e.position), _band_at(e.position) if _at(e.position) == "" else -1)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var k := _at(e.position)
		if k != "":
			_press(k)
		elif _band_at(e.position) >= 0:
			_press_band(_bands[_band_at(e.position)])


func _hover(k: String, band := -1) -> void:
	if k == _over and band == _over_band:
		return
	_over = k
	_over_band = band
	_lit = {}
	if k != "":   # everything before it and everything after it
		_lit[k] = 0
		for dir: int in [-1, 1]:
			var q := [k]
			while not q.is_empty():
				var c: String = q.pop_front()
				for x: Dictionary in _bands:
					var here: String = x.to if dir < 0 else x.from
					var there: String = x.from if dir < 0 else x.to
					if here == c and not _lit.has(there):
						_lit[there] = dir
						q.append(there)
	_paper.tooltip_text = _tip()
	_paper.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if k != "" or band >= 0 else Control.CURSOR_ARROW
	_paper.queue_redraw()


## The buildings of a stage one by one.
func _tip() -> String:
	if _over_band >= 0:
		var x: Dictionary = _bands[_over_band]
		return "%s: %s%s\n%s" % [Defs.item_name(x.from), x.text, ", %d %s" % [x.rigs, "vehicle" if x.rigs == 1 else "vehicles"] if x.rigs else "", "Click to connect" if x.bad and x.route == 0 else "Click to see the connection"] if not Fleet.self_driving(x.from) else ""
	if _over == "" or _nodes[_over].stage.is_empty():
		return ""
	var st: Dictionary = _nodes[_over].stage
	if st.makers.is_empty():
		var other := facts.others(_over)
		return "Click to build: %s" % Defs.BUILDINGS[PlantFacts.maker_of(_over)].name if other.is_empty() else "The %s is set to %s.\nClick to go there and change it" % [other[0].def.name, Defs.item_name(other[0].recipe)]
	var t := ""
	for b: Building in st.makers.slice(0, 6):
		t += "%s, level %d: %s\n" % [b.def.name, b.level, Inspector.status_of(sim, b)[0].to_lower()]
	return t + ("Click to go there" if st.makers.size() == 1 else "Click to go from one to the next")


func _press(k: String) -> void:
	Sfx.play("click", 0.6)
	var list: Array
	if _nodes[k].stage.is_empty():
		list = sim.buildings.values().filter(func(b: Building) -> bool: return b.role == k or k == OUT and b.role in ["truck_depot", "rail_station"] and sim.wants(b, product))
	else:
		list = _nodes[k].stage.makers if not _nodes[k].stage.makers.is_empty() else facts.others(k)
	if list.is_empty():
		var id := PlantFacts.maker_of(k) if not _nodes[k].stage.is_empty() else Company.pick("truck_depot" if k == OUT and Defs.PRODUCTS[product].ship == "light" else ("rail_station" if k == OUT else k))
		if sim.unlock(id):
			hud.act(["build", id])
		else:
			hud.toast("The %s comes when the company is bigger" % Defs.BUILDINGS[id].name)
		return
	_last[k] = int(_last.get(k, -1)) + 1
	hud.go_to(list[_last[k] % list.size()])


static var _last := {}       ## card -> building that was shown last


func _press_band(x: Dictionary) -> void:
	if Fleet.self_driving(x.from):
		return
	Sfx.play("click", 0.6)
	if x.route:
		hud.act(["route", x.route])
	elif not _nodes[x.from].stage.makers.is_empty():
		var to: Array = [] if _nodes[x.to].stage.is_empty() else _nodes[x.to].stage.makers
		hud.act(["link", _nodes[x.from].stage.makers[0].id, to[0].id if not to.is_empty() else 0])
