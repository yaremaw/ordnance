class_name ChainView
extends Node3D
## What can be laid over the plant: the flow of goods along the real ways of the vehicles, power, heat, wear, sections.
## One mesh for the guides, one for the grounds, both made anew only when something changed. The names over the buildings
## are in `tags`; the HUD draws them (OverlayTags).

signal changed

const MODES := ["goods", "power", "heat", "wear", "sections"]
const STARVED := Color("e8452c")
const GOOD := Color("7fbf6a")
const WARN := Color("e0a52b")
const COLD := Color("6f9fc4")
const GREY := Color("98a08f")
const LIFT := 0.9          ## over the road

var world: World
var sim: Sim
var facts: PlantFacts
var mode := ""             ## chosen with the buttons, "" = only the goods of a selected building
var tags := []             ## [{at: Vector3, text, col, id}]
var _guides := MeshInstance3D.new()
var _grounds := MeshInstance3D.new()
var _lines := {}           ## route and direction -> PackedVector2Array
var _key := ""
var _rest := 3.0          ## not while the game prepares its materials
var _high := {}


func setup(w: World, f: PlantFacts) -> void:
	world = w
	sim = w.sim
	facts = f
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chain.gdshader")
	m.render_priority = 20
	_guides.material_override = m
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.vertex_color_use_as_albedo = true
	g.no_depth_test = true
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.render_priority = 15
	_grounds.material_override = g
	for x: MeshInstance3D in [_guides, _grounds]:
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x.visible = false
		add_child(x)
	# something to draw while the game is loading, so that the first real picture does not wait for the graphics card
	_guides.mesh = _ribbon([[PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0)]), Color(1, 1, 1, 0.01), 0.0]])
	var sk := Sketch.new()
	sk.disc(Vector2.ZERO, 0.1, Color(1, 1, 1, 0.01))
	_grounds.mesh = sk.commit()
	var moved := func(_x: Variant = null) -> void:
		_lines = {}
		_key = ""
	sim.transport.bays_changed.connect(moved)
	sim.transport.route_added.connect(moved)
	sim.transport.route_changed.connect(moved)
	sim.transport.route_removed.connect(moved)
	sim.roads_changed.connect(func(_l: Array, _a: bool) -> void: moved.call())
	sim.power_changed.connect(moved)
	sim.building_removed.connect(func(b: Building) -> void:
		_high.erase(b.id)
		moved.call())
	if sim.has_signal("pipes_changed"):
		sim.connect("pipes_changed", moved)


func set_mode(m: String) -> void:
	var was := mode
	mode = "" if m == mode else m
	if was == "sections" or mode == "sections":
		world.yard.mark(mode == "sections")
	refresh(true)
	changed.emit()


func next_mode() -> void:
	var i := MODES.find(mode) + 1
	set_mode(MODES[i] if i < MODES.size() else mode)


func _process(dt: float) -> void:
	if sim == null or world.field:
		return
	_rest -= dt
	if _rest <= 0.0:
		_rest = 0.5
		refresh()


## Draws everything anew when it looks different from the last time.
func refresh(force := false) -> void:
	var sel: Building = sim.buildings.get(world.selected)
	var what := mode if mode != "" else ("goods" if sel else "")
	if what == "" or world.field:
		if _guides.visible or _grounds.visible or not tags.is_empty():
			_guides.visible = false
			_grounds.visible = false
			tags = []
			_key = ""
		return
	var list := _flows(sel) if what == "goods" else []
	var key := "%s %d " % [what, world.selected]
	for f: Array in list:
		key += "%s%d%d " % [f[0], int(f[4]), int(f[5] * 9.0)]
	if what in ["power", "heat", "wear"]:
		for b: Building in sim.buildings.values():
			key += "%d%s%d" % [b.net, b.status, int(b.condition / 5.0)]
	if key != _key or force:
		_key = key
		_grounds.visible = what != "goods" and what != "sections"
		_guides.visible = what in ["goods", "heat", "power"]
		match what:
			"goods":
				_guides.mesh = _ribbon(list.map(func(f: Array) -> Array: return [_line(f[1], f[2]), Color(STARVED if f[4] else UiKit.good_color(f[3]), f[5]), f[6]]))
			"power":
				_power()
			"heat":
				_heat()
			"wear":
				_wear()
	_tag(what, sel, list)


# =================================================================== goods ==
## Who brings what to whom: [name, route, forwards, good, the receiver starves, strength, place beside the others].
func _flows(sel: Building) -> Array:
	var out := []
	var near := {}
	if sel:   # everything to and from it; through the store only what it has to do with
		near[sel.id] = true
	for r: Dictionary in sim.transport.routes.values():
		if r.error != "":
			continue
		var both := []
		for fwd: bool in [true, false]:
			var a: Building = sim.buildings[r.a if fwd else r.b]
			var b: Building = sim.buildings[r.b if fwd else r.a]
			for k: String in _goods(a, b):
				var k_strength := 1.0
				if sel and not (near.has(a.id) or near.has(b.id)):
					if a.role == "warehouse" and _linked(sel, a) and not _goods(sel, a).is_empty() and k in _goods(sel, a) \
							or b.role == "warehouse" and _linked(sel, b) and k in _goods(b, sel):
						k_strength = 0.4
					else:
						continue
				both.append([r, fwd, k, _starves(b, k), k_strength])
		for i in both.size():
			var f: Array = both[i]
			out.append(["%d%s%s" % [f[0].id, f[1], f[2]], f[0], f[1], f[2], f[3], f[4], (i - (both.size() - 1) * 0.5) * (1.0 if f[1] else -1.0)])
	for b: Building in sim.buildings.values():   # armour goes by itself
		if b.role == "vehicle_assembly" and (sel == null or sel == b or sel.role == "rail_station"):
			var st := sim.first_of("rail_station")
			if st and sim.transport.armour_way(b, st):
				out.append(["armour%d" % b.id, {"id": -b.id, "type": "armour", "a": b.id, "b": st.id}, true, b.recipe, false, 1.0, 0.0])
	return out


func _linked(a: Building, b: Building) -> bool:
	return not sim.transport.between(a.id, b.id).is_empty()


## Goods that really go from a to b now, with the products that are set.
func _goods(a: Building, b: Building) -> Array:
	var have: Array
	if a.role == "warehouse":
		have = b.rec.in.keys() if b.recipe != "" else a.stock.keys().map(Defs.base_of).filter(func(k: String) -> bool: return Defs.PRODUCTS.has(k))
	else:
		have = [a.import_kind if a.role == "raw_yard" else a.recipe]
	return have.filter(func(k: String) -> bool: return sim.wants(b, k) and (b.recipe == "" or b.rec.in.has(k)) and not Fleet.self_driving(k)).slice(0, 4)


func _starves(b: Building, key: String) -> bool:
	return b.status == "no_input" and b.recipe != "" and b.count(key) < int(b.rec.in.get(key, 0))


## The way of the vehicles, thinned out.
func _line(r: Dictionary, fwd: bool) -> PackedVector2Array:
	var k := "%d%s" % [r.id, fwd]
	if _lines.has(k):
		return _lines[k]
	var t := sim.transport
	var way: Array
	if r.type == "armour":
		way = t._leg("armour", t.gates[r.a][0], t.gates[r.b][0], 1)
	else:
		if r.bays[0].is_empty() or r.bays[1].is_empty():
			return PackedVector2Array()
		way = t._leg(r.type, r.bays[0 if fwd else 1][0], r.bays[1 if fwd else 0][0], 1)
	var out := PackedVector2Array()
	if not way.is_empty():
		var pos: PackedVector2Array = way[0].pos
		for i in range(0, pos.size(), 3):   # reversing out of a bay would draw a knot
			if i == 0 or (way[0].gear[i] > 0 and pos[i].distance_to(out[-1]) > 1.2):
				out.append(pos[i])
		out.append(pos[-1])
	_lines[k] = out
	return out


## One mesh of all lines: [[points, colour, place beside the others]].
func _ribbon(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for l: Array in list:
		var p: PackedVector2Array = l[0]
		if p.size() < 2:
			continue
		var base := v.size()
		var run := 0.0
		for i in p.size():
			var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
			if i:
				run += p[i].distance_to(p[i - 1])
			for s: float in [-1.0, 1.0]:
				v.append(Vector3(p[i].x, LIFT, p[i].y))
				n.append(Vector3(-d.y, 0, d.x))
				c.append(l[1])
				uv.append(Vector2(s, run))
				uv2.append(Vector2(l[2], 0))
			if i:
				var q := base + i * 2
				idx.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
	if v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(Geo.LAND.position.x, -5, Geo.LAND.position.y), Vector3(Geo.LAND.size.x, 30, Geo.LAND.size.y))
	return m


# ================================================================= grounds ==
func _fill(sk: Sketch, b: Building, col: Color, a := 0.22) -> void:
	sk.poly(b.poly(0.8), Color(col, a))
	sk.line(b.poly(0.8), 0.6, Color(col, 0.9), 0.36, true)


## The edge of what a service building reaches, with round corners.
static func reach(b: Building, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 4:
		var c: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][k] * b.half
		for i in 13:
			out.append(b.to_world(c + Vector2.from_angle(PI * 0.5 * (k + i / 12.0)) * r))
	return out


func _power() -> void:
	var sk := Sketch.new()
	var lines := []
	for b: Building in sim.buildings.values():
		if not sim.takes_power(b):
			continue
		_fill(sk, b, _power_col(b))
		if b.role == "substation":
			sk.line(reach(b, Defs.SERVICES.substation.reach), 0.5, Color(GOOD, 0.6), 0.36, true)
	for c: Dictionary in sim.cables.values():
		lines.append([sim.cable_ends(c), Color(WARN, 0.75), 0.0])
	_grounds.mesh = sk.commit()
	_guides.mesh = _ribbon(lines)


static func _power_col(b: Building) -> Color:
	if b.def.has("supply"):
		return WARN
	return STARVED if b.power <= 0.0 else (GOOD if b.power > 0.99 else Color("e07a2b"))


func _heat() -> void:
	var sk := Sketch.new()
	var lines := []
	for b: Building in sim.buildings.values():
		if b.role == "boiler_house":
			_fill(sk, b, WARN, 0.3)
		elif b.def.cat in Defs.SERVICES.boiler_house.cats:
			_fill(sk, b, Color("e0703a") if sim.aid(b, "heat") > 0.0 else COLD, 0.2)
	for p: Dictionary in sim.pipes.values():
		lines.append([Geo.resample(p.pts, 3.0), Color(Color("ee7a3c"), 0.9), 0.0])
	_grounds.mesh = sk.commit()
	_guides.mesh = _ribbon(lines)


func _wear() -> void:
	var sk := Sketch.new()
	for b: Building in sim.buildings.values():
		if b.def.cat == "range" or b.role == "hq":
			continue
		_fill(sk, b, _wear_col(b.condition))
		if b.role == "repair_shop":
			sk.line(reach(b, Defs.SERVICES.repair_shop.reach), 0.5, Color(GOOD, 0.6), 0.36, true)
	_grounds.mesh = sk.commit()


static func _wear_col(c: float) -> Color:
	return STARVED if c < 35.0 else (WARN if c < 60.0 else GOOD)


# ==================================================================== tags ==
func _top(b: Building) -> Vector3:
	if not _high.has(b.id):
		_high[b.id] = world._views[b.id].aabb.end.y * World.scale_of(b.def_id) if world._views.has(b.id) else 10.0
	return b.center() + Vector3(0, minf(_high[b.id], 22.0) + 1.0, 0)


func _tag(what: String, sel: Building, list: Array) -> void:
	tags = []
	var on := {}
	if what == "goods":
		for f: Array in list:
			on[f[1].a] = true
			on[f[1].b] = true
		if sel:
			on[sel.id] = true
	for b: Building in sim.buildings.values():
		if b.def.cat == "range" or b.role == "hq":
			continue
		var text := ""
		var col := GREY
		match what:
			"goods":
				if not on.has(b.id) and (sel or b.status != "no_input"):
					continue
				if b.status == "no_input":
					text = "No " + ", ".join(b.rec.in.keys().filter(func(k: String) -> bool: return b.count(k) < int(b.rec.in[k])).map(func(k: String) -> String: return Defs.item_name(k).to_lower()))
					col = STARVED
				elif b.status in ["no_power", "no_workers", "no_road", "no_money"]:
					text = {"no_power": "No power", "no_workers": "No workers", "no_road": "No road", "no_money": "No money"}[b.status]
					col = STARVED
				elif b.status == "output_full" and b.role != "raw_yard":
					text = "Full: " + Defs.item_name(b.recipe).to_lower()
					col = WARN
				elif b.recipe != "":
					text = "%s, %s a day" % [Defs.item_name(b.recipe), PlantFacts.amount(facts.output(b))]
					col = UiKit.good_color(b.recipe)
				elif b.role == "raw_yard":
					text = "%s, %d in stock" % [Defs.item_name(b.import_kind), b.count(b.import_kind)]
					col = UiKit.good_color(b.import_kind)
				else:
					text = b.def.name
			"power":
				if not sim.takes_power(b):
					continue
				col = _power_col(b)
				if b.def.has("supply"):
					text = "%s made" % Defs.watts(sim.plant_output(b))
				else:
					text = "No power" if b.power <= 0.0 else "%s%s" % [Defs.watts(b.power_need() * (1.0 + sim.aid(b, "draw"))), "" if b.power > 0.99 else ", gets %d%%" % roundi(b.power * 100)]
			"heat":
				if b.role == "boiler_house":
					text = "%d of %d pipes" % [sim.pipes_of(b.id).size(), int(Defs.SERVICES[b.def_id].pipes) * b.level]
					col = WARN
				elif b.def.cat in Defs.SERVICES.boiler_house.cats:
					var warm := sim.aid(b, "heat") > 0.0
					text = "Heated" if warm else "Not heated"
					col = Color("ee7a3c") if warm else COLD
			"wear":
				if b.condition < 98.5:   # the others are green on the ground
					text = "%d%%" % roundi(b.condition)
					col = _wear_col(b.condition)
		if text != "":
			tags.append({"at": _top(b), "text": text, "col": col, "id": b.id})
	if what == "sections":
		for sec: Dictionary in sim.sections.list.values():
			var m := sim.sections.members(sec.id)
			if not m.is_empty():
				var c := Vector2.ZERO
				for b in m:
					c += b.pos / m.size()
				tags.append({"at": Geo.v3(c, 14.0), "text": "%s  %d" % [sec.name, m.size()], "col": Sections.color_of(sec), "id": m[0].id})
