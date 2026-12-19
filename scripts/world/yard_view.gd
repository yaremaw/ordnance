class_name YardView
extends Node3D
## The loading bays and the open roller ways between them and the insides of the houses. What a vehicle puts down rolls
## through a gate in the wall to the place where the forklifts of the house take it, and what they bring rolls out to
## the vehicle. It is one and the same pallet all the way. With the mobile crane beside a truck, posts, and signs.
## A bay is drawn in its own frame: the origin is at the edge of the grounds, +z leads out to the road, x runs along it.

const ROLL_Y := 0.44         ## height of the low rollers
const ROLL_Z := 1.22
const PICK_Z := 3.4          ## where the crane takes and sets down
const GUN_Z := 2.2
const PER := {"electric": 1, "diesel": 2, "telehandler": 3, "heavy": 2, "tugger": 1, "truck": 2}   ## pallets in one stack
const CRANE := Vector3(4.12, 0, 4.4)
const HIGH := 5.4            ## the hook travels at this height with a load under it
const SLING := 0.87          ## from the hook down to the top of the load
const TIP_Y := 7.9           ## top of the boom
const BOOM := 6.23           ## length of the boom when it is drawn in
const START := 2.5
const REST := Vector3(-0.2, 4.6, 3.6)
const CART := 0.34           ## guns stand on electric platforms of this height
const CART_SPEED := 1.5

var sim: Sim
var world: World
var fleet: FleetView
var _bays := {}              ## key -> what is drawn at a bay
var version := 0             ## counts every change of the bays
var floors := {}             ## building id -> FloorView, the houses near enough to see somebody work
var marks := {}              ## building id -> the plan of its ways
var late := 0                ## pallets that were not at the front in time, for the tests
var jams := 0                ## pallets set down on others, for the tests
var lost := []               ## ways without an end that can be reached, for the tests
var _still: Node3D
var _signs: Node3D
var _dirty := true
var _signs_dirty := true
var _clock := 0.0
var _marks: MeshInstance3D   ## coloured grounds of the sections, the way of a connection


func attach(w: World, f: FleetView) -> void:
	world = w
	sim = w.sim
	fleet = f
	sim.transport.bays_changed.connect(func() -> void:
		_dirty = true
		_signs_dirty = true)
	sim.sections.changed.connect(func() -> void: _signs_dirty = true)


## Colours the grounds of the sections on the map, and the way of one connection. link 0 = none.
func mark(grounds: bool, link := 0) -> void:
	if _marks == null:
		_marks = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_marks.material_override = m
		_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_marks)
	var sk := Sketch.new()
	if grounds:
		for sec: Dictionary in sim.sections.list.values():
			var c := Sections.color_of(sec)
			for g in sim.sections.grounds(sec.id):
				sk.poly(g, Color(c, 0.2), 0.2)
				sk.line(g, 0.6, Color(c, 0.85), 0.24, true)
	if sim.transport.routes.has(link):
		var r: Dictionary = sim.transport.routes[link]
		for e in 2:
			for q: Dictionary in r.bays[e]:
				sk.poly(sim.transport.pad(q), Color(0.75, 0.86, 1.0, 0.35), 0.22)
			var trip := sim.transport._trip(r.type, r.bays[e][0], r.bays[1 - e][0], 1)
			for way: Dictionary in (trip[0] if not trip.is_empty() else []):
				if way.line.size() > 1:
					sk.line(Geo.resample(way.line, 1.5), 0.6, Color(1, 1, 1, 0.8), 0.26)
	_marks.mesh = sk.commit()


## Frame of a bay: at the wall, looking out.
func frame(y: Dictionary) -> Transform3D:
	return HallFloor.bay(sim.buildings[y.b], y)


# ============================================================ what stands ==
## Builds the fixed parts of all bays again. One MultiMesh for each kind of part.
func rebuild() -> void:
	_dirty = false
	version += 1
	fleet.forget_marks()
	if _still:
		_still.queue_free()
	_still = Node3D.new()
	add_child(_still)
	var was := _bays
	_bays = {}
	marks = {}
	lost = []
	var xfs := {"way_roll": [], "way_turn": [], "way_end": [], "way_gate": [], "way_plate": [], "bay_post": []}
	for r: Dictionary in sim.transport.routes.values():
		for e in 2:
			var b: Building = sim.buildings[r.b if e else r.a]
			var plan := BayWays.live(sim, b)
			marks[b.id] = plan
			for i in r.bays[e].size():
				var y: Dictionary = r.bays[e][i]
				var k := BayWays.name_of(y)
				var m := {"o": was.get(k, {"hook": REST, "from": REST})}
				m.o.merge({"y": y, "route": r.id, "end": e, "bay": i, "xf": frame(y), "type": r.type, "style": Fleet.spec(r.type).style, "ends": [], "gun": false}, true)
				_bays[k] = m.o
				for q: String in ["in", "out", "gun"]:
					if plan.ways.has(k + " " + q):
						m[q] = [plan._wants[k + " " + q], plan.ways[k + " " + q]]
				m.o.gun = m.has("gun")
				_lay(m, b, xfs)
				var half := Transport.slot_of(y.type) * 0.5 - 0.12
				for q: float in [-1.0, 1.0]:
					xfs.bay_post.append(Transform3D(m.o.xf).translated_local(Vector3(q * half, 0, 0.35)))
	for id: int in marks:
		for q: Variant in marks[id].lost:
			lost.append([sim.buildings[id].def_id, q])
	for l: Array in sim.transport.stalls.values():
		for y: Dictionary in l:
			for s: float in [-1.0, 1.0]:
				xfs.bay_post.append(frame(y).translated_local(Vector3(s * 1.8, 0, 0.3)))
	for id: String in xfs:
		if not xfs[id].is_empty():
			Models.multi(id, xfs[id], _still, id in ["way_gate", "way_roll"])


## Height of the undersides of the pallets at a bay, over the ground of the bay.
static func high(type: String) -> float:
	return FleetView.TABLE if Fleet.spec(type).style == "nose" else ROLL_Y


## Metres from the edge of the grounds out to the pallets that wait for a vehicle.
static func front(type: String) -> float:
	match Fleet.spec(type).style:
		"nose":
			return float(Fleet.spec(type).dock) - float(HallFloor.REACH[type])
		"through":
			return ROLL_Z
	return PICK_Z


## Puts the ways of one bay on the ground. m: {o, in: [want, way], out: [want, way], gun: [want, way]}
func _lay(m: Dictionary, b: Building, xfs: Dictionary) -> void:
	var o: Dictionary = m.o
	var f: Transform3D = o.xf
	var base := Transform3D(Basis(Vector3.UP, b.yaw), b.center())
	var h := f.origin.y + high(o.type)
	var z := front(o.type)
	var line := func(l: Array) -> PackedVector3Array:   # from the front to the end inside
		var w: Vector3 = f * Vector3(l[0].x, 0, GUN_Z if l[0].wide else z)
		var pts := PackedVector3Array([Vector3(w.x, h, w.z)])
		for i in range(1, l[1].pts.size()):
			var q: Vector3 = base * Geo.v3(l[1].pts[i])
			pts.append(Vector3(q.x, h, q.z))
		return pts
	var into: PackedVector3Array = line.call(m["in"]) if m.has("in") else PackedVector3Array()
	var out: PackedVector3Array = line.call(m["out"]) if m.has("out") else PackedVector3Array()
	var sign := [o.type, into, out]
	var same: bool = o.get("laid") == sign   # what lies on it stays there
	o.laid = sign
	var back := out.duplicate()
	back.reverse()
	if not same:
		o.merge({"list": [], "list2": [], "down": [], "coming": [], "given": 0, "taken": 0, "job": "", "seen": -9.0, "go": false, "t": 0.0, "into": null, "out": null, "row": 0.0, "cart": {}}, true)
		if o.style == "tail":
			o.into = RollerWay.new(into) if not into.is_empty() else null
			o.out = RollerWay.new(back) if not back.is_empty() else null
		elif not (into.is_empty() and back.is_empty()):
			# one line: out of the house, along in front of the vehicle, and in again
			var wide: float = HallFloor.TRAIL[0] if o.style == "through" else 0.68
			var all := back.duplicate()
			for x: float in [-wide, wide]:
				var q: Vector3 = f * Vector3(x, 0, z)
				all.append(Vector3(q.x, h, q.z))
			if not into.is_empty():
				all.append_array(into.slice(1))
			var clean := PackedVector3Array()
			for q in all:
				if clean.is_empty() or clean[-1].distance_to(q) > 0.05:
					clean.append(q)
			o.into = RollerWay.new(clean, 1.16 if o.type == "heavy" else 1.34)
			o.out = o.into
			o.row = Geo.length3(out) + wide   # the middle of the bay on it
	# rollers, corners, ends and gates
	var lines := []
	if o.style == "tail":
		lines = [into, back]
	elif o.into:
		lines = [o.into.pts]
	for l: PackedVector3Array in lines:
		_furnish(l, h - f.origin.y, f.origin.y, "way_roll", xfs)
	for k: String in ["in", "out"]:
		if m.has(k):
			var way: Dictionary = m[k][1]
			var q: PackedVector2Array = way.pts
			var tip: Vector3 = base * Geo.v3(q[-1])
			var d := q[-1] - q[-2]
			var yaw := b.yaw + atan2(d.x, d.y)
			if absf(angle_difference(b.yaw + float(way.a), yaw)) > 0.1:   # the fork comes from the side, the stop is ahead
				xfs.way_end.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(tip.x, f.origin.y, tip.z)).translated_local(Vector3(0, 0, 0.72)))
			_gates(b, base, q, f.origin.y, 1.0, xfs)
			o.ends.append({"dir": k, "p": Vector3(q[-1].x, h - base.origin.y, q[-1].y), "a": float(way.a), "stand": way.stand, "way": o.into if k == "in" else o.out})
	if m.has("gun"):
		var way: Dictionary = m.gun[1]
		var l: PackedVector3Array = line.call(m.gun)
		o.guns = l
		_furnish(l, 0.0, f.origin.y, "way_plate", xfs)
		_gates(b, base, way.pts, f.origin.y, 1.95, xfs)
		o.ends.append({"dir": "gun", "p": Vector3(way.pts[-1].x, FloorView.FLOOR, way.pts[-1].y), "a": float(way.a), "stand": way.stand, "way": null})


func _gates(b: Building, base: Transform3D, pts: PackedVector2Array, y: float, wide: float, xfs: Dictionary) -> void:
	for g: Array in BayWays.gates(b.def_id, pts):
		var q: Vector3 = base * Geo.v3(g[0])
		xfs.way_gate.append(Transform3D(Basis(Vector3.UP, b.yaw + atan2(g[1].x, g[1].y)) * Basis.from_scale(Vector3(wide, 1.0 if wide == 1.0 else 1.15, 1)), Vector3(q.x, y, q.z)))


## Rollers along a line, transfer tables at its corners.
static func _furnish(l: PackedVector3Array, h: float, y: float, id: String, xfs: Dictionary) -> void:
	var tall := h / 0.6 if h > 0.0 else 1.0
	for i in l.size() - 1:
		var a := Vector3(l[i].x, y, l[i].z)
		var b := Vector3(l[i + 1].x, y, l[i + 1].z)
		var d := (b - a).normalized()
		var along := Basis(Vector3.UP, atan2(d.x, d.z))
		if id == "way_roll" and i > 0:
			xfs.way_turn.append(Transform3D(along * Basis.from_scale(Vector3(1, tall, 1)), a))
		a += d * (0.65 if i > 0 else -0.55)
		b -= d * (0.65 if i < l.size() - 2 else -0.55)
		var long := (b - a).dot(d)
		if long < 0.12:
			continue
		var n := maxi(1, roundi(long / 0.9))
		for j in n:
			xfs[id].append(Transform3D(along * Basis.from_scale(Vector3(1, tall, long / n / 0.9)), a + d * long * (j + 0.5) / n))


## Bays of a building with their ways to the inside.
func bays_of(id: int) -> Array:
	return _bays.values().filter(func(o: Dictionary) -> bool: return o.y.b == id)


## Pallets that are in the house but not in its stock: {good: number}. They were given out for a bay and nobody has
## brought them there yet, or they lie on the rollers while the vehicle is still being unloaded.
func owed(id: int) -> Dictionary:
	var out := {}
	for o: Dictionary in bays_of(id):
		if not sim.transport.routes.has(o.route) or not o.has("list"):
			continue
		for i in range(o.given, o.list.size()):
			if not Fleet.is_gun(o.list[i]) or gun_need(o) == "gun":
				out[o.list[i]] = int(out.get(o.list[i], 0)) + 1
		for k: String in o.down:
			out[k] = int(out.get(k, 0)) + 1
	return out


# ================================================================ signs ==
## A board with the name at every section, beside the wall that looks to the road.
func _build_signs() -> void:
	_signs_dirty = false
	if _signs:
		_signs.queue_free()
	_signs = Node3D.new()
	add_child(_signs)
	var pads := sim.transport.all_bays().map(func(y: Dictionary) -> PackedVector2Array: return sim.transport.pad(y))
	var xfs := []
	for sec: Dictionary in sim.sections.list.values():
		if sec.kind == "services":
			continue
		var at := _sign_place(sec.id, pads)
		if at.is_empty():
			continue
		var xf := Transform3D(Basis(Vector3.UP, atan2(at[1].x, at[1].y)), Geo.v3(at[0], 0.02))
		xfs.append(xf)
		var l := Label3D.new()
		l.text = String(sec.name).to_upper()
		l.font = UiKit.font(true)
		l.font_size = 64
		l.pixel_size = minf(0.0075, 2.6 / maxf(1.0, l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x))
		l.modulate = Color("eceae2")
		l.outline_size = 0
		l.visibility_range_end = 260.0
		l.transform = xf.translated_local(Vector3(0, 2.0, 0.06))
		_signs.add_child(l)
		var bar := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 0.14)
		bar.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_color = Sections.color_of(sec)
		m.roughness = 0.8
		bar.material_override = m
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.visibility_range_end = 260.0
		bar.transform = xf.translated_local(Vector3(0, 1.56, 0.06))
		_signs.add_child(bar)
	if not xfs.is_empty():
		Models.multi("section_sign", xfs, _signs)


## [place, direction it faces], empty when there is no room.
func _sign_place(id: int, pads: Array) -> Array:
	for b in sim.sections.members(id):
		for side: int in Transport.sides(b.def_id):
			var l := Lanes.width(b, side) * 0.5
			for x: float in [l - 1.8, 1.8 - l, 0.0]:
				var w := Lanes.wall(b, side, x)
				var n: Vector2 = w[1]
				var p: Vector2 = w[0] + n * 3.2
				var t := Vector2(-n.y, n.x) * 1.8
				var foot := PackedVector2Array([p - t - n * 0.5, p + t - n * 0.5, p + t + n * 0.5, p - t + n * 0.5])
				if sim.building_at(p, 1.0) or sim.road_gap(p) < 1.0 or not Geo.inside(p) or Geo.is_rough(p, 0.5):
					continue
				if pads.any(func(q: PackedVector2Array) -> bool: return Building.overlap(foot, q)):
					continue
				if sim.pylons.values().any(func(q: Dictionary) -> bool: return q.pos.distance_to(p) < 3.0):
					continue
				return [p, n]
	return []


# ================================================================= picture ==
func refresh() -> void:
	if _dirty:
		rebuild()
	elif _signs_dirty:
		_build_signs()


func update(dt: float) -> void:
	refresh()
	_clock += dt
	for o: Dictionary in _bays.values():
		if not sim.transport.routes.has(o.route):
			continue
		if fleet.sees(Vector2(o.xf.origin.x, o.xf.origin.z), 30.0):
			o.rest = o.get("rest", 0.0) + dt
			if o.get("quiet", false) and o.rest < 0.2 and not o.gun:   # nobody is there and nothing rolls: a look now and then is enough
				for w: Variant in ([o.out] if o.into == o.out else [o.into, o.out]):
					if w:
						_draw_way(o, w)
			else:
				_bay(o, o.rest)
				o.rest = 0.0
				o.quiet = _is_quiet(o)
			if o.get("ground", "") != "":
				var c := _platform(o)
				if not c.is_empty() and c.key == "" and (_served(o) or c.s >= Geo.length3(o.guns) - 0.01):
					c.key = o.ground
					o.ground = ""
				else:
					fleet.goods(o.ground, gun_front(o).translated_local(Vector3(0, CART, 0)))
			if o.gun and o.has("list"):   # after the crane has put a gun on it or taken one
				_cart(o, dt)
	for f: FloorView in floors.values():   # the cranes have put guns on them or lifted some off
		f.draw_carts()


## Does nothing move at this bay, and is no vehicle loaded in it?
func _is_quiet(o: Dictionary) -> bool:
	if not o.has("list") or o.style == "tail":   # its crane is drawn together with the rest
		return false
	var v: Rig = _guests(o)[0]
	if v != null and v.state in ["load", "unload"]:
		return false
	for w: Variant in ([o.out] if o.into == o.out else [o.into, o.out]):
		if w:
			for i in w.items.size():
				var it: Dictionary = w.items[i]
				if it.back:
					return false
				if not it.hold and it.u < minf(it.goal, INF if i == 0 else float(w.items[i - 1].u) - w.gap) - 0.001:
					return false
	return true


## Who stands in the bay, and who is on the way to it with goods: [rig, rig].
func _guests(o: Dictionary) -> Array:
	var here: Rig = null
	var coming: Rig = null
	for v: Rig in fleet.rigs_of(o.route):
		if v.state == "drive":
			if v.side != o.end and v.goal == o.bay and not v.load.is_empty():
				coming = v
		elif v.side == o.end and v.bay == o.bay and v.leg and v.state != "away":
			here = v
	return [here, coming]


## Does a house with people at work serve this bay?
func _served(o: Dictionary) -> bool:
	return floors.has(o.y.b) and floors[o.y.b].serves(o)


## Place on the line for a stack of a load of n pallets, as metres from the beginning.
func _station(o: Dictionary, j: int, n: int) -> float:
	match o.style:
		"tail":
			return o.out.long
		"through":
			return o.row + float(o.xs[j] if o.has("xs") and j < o.xs.size() else HallFloor.TRAIL[j])
	return o.row + (0.0 if o.type != "heavy" or n <= 2 else (0.58 if j == 0 else -0.58))


## One pallet more on its way out of the house. turn: how it stands on the rollers.
func give(o: Dictionary, turn := 0.0) -> void:
	var w: RollerWay = o.out
	var i: int = o.given
	var per: int = PER[o.type]
	if i % per == 0 or w.items.is_empty() or w.items[-1].get("j", -1) != i / per:
		w.add({"u": 0.0, "goal": 0.0, "hold": true, "out": true, "j": i / per})
	w.items[-1].keys.append(o.list[i])
	w.items[-1].turns.append(turn)
	o.given = i + 1
	o.quiet = false


## Can the next pallet be put down at the beginning of the way?
func can_give(o: Dictionary) -> bool:
	if o.out == null or o.given >= o.list.size():
		return false
	var w: RollerWay = o.out
	return w.is_open() if int(o.given) % int(PER[o.type]) == 0 else (not w.items.is_empty() and w.items[-1].u < 0.05)


## Everything stands where it belongs, as if the bay had been watched all the time.
func settle(o: Dictionary) -> void:
	for w: Variant in [o.into, o.out]:
		if w:
			w.items = []
	o.given = 0
	o.job = ""
	o.down = []
	o.cart = {}
	o.ground = ""
	o.erase("xs")
	var st := sim.transport.stage(sim.transport.routes[o.route], o.end, o.bay)
	o.list = FleetView.keys_of(st.list)
	o.go = st.go
	var v: Rig = _guests(o)[0]
	if v != null and v.state == "load":   # it is taking them right now
		o.list = FleetView.keys_of(v.load)
		o.go = true
	if o.out == null or (not o.list.is_empty() and Fleet.is_gun(o.list[0])):
		return
	while o.given < o.list.size():
		give(o)
	for it: Dictionary in o.out.items:
		it.hold = not o.go and it.keys.size() < PER[o.type]
		it.u = 0.0 if it.hold else maxf(0.0, _station(o, it.j, o.list.size()) - (it.j * o.out.gap if o.style == "tail" else 0.0))


func _bay(o: Dictionary, dt: float) -> void:
	if not o.has("list"):
		return
	var r: Dictionary = sim.transport.routes[o.route]
	if _clock - o.seen > 1.5:
		settle(o)
	o.seen = _clock
	var g := _guests(o)
	var v: Rig = g[0]
	var st := sim.transport.stage(r, o.end, o.bay)
	o.coming = FleetView.keys_of((g[1] as Rig).load) if g[1] else []
	var loads := v != null and v.state == "load"
	var unloads := v != null and v.state == "unload"
	if o.job == "load" and not loads:
		o.job = ""
		o.list = []
		o.given = 0
	elif o.job == "unload" and not unloads:
		o.job = ""
		o.down = []
	if loads and o.job == "":
		o.job = "load"
		o.from = o.hook
		o.taken = 0
		o.list = FleetView.keys_of(v.load)
	elif unloads and o.job == "":
		o.job = "unload"
		o.from = o.hook
		o.taken = 0
		o.down = []
		o.list2 = FleetView.keys_of(v.load)
	if o.job != "load" and st.list.size() != o.list.size():
		if st.list.size() < o.list.size():   # nobody wants it any more
			if o.out:
				for it: Dictionary in o.out.items:
					it.back = it.back or it.out
			o.given = 0
		o.list = FleetView.keys_of(st.list)
	o.go = st.go or loads
	o.t = st.t
	var served := _served(o)
	if o.out:
		if not served:
			if can_give(o) and not Fleet.is_gun(o.list[o.given]):
				give(o)
			if not o.out.returned().is_empty():
				o.out.items.pop_back()
		for it: Dictionary in o.out.items:
			if it.out:
				it.goal = _station(o, it.j, o.list.size())
				if it.hold and (it.keys.size() >= PER[o.type] or (o.go and o.given >= o.list.size())):
					it.hold = false
	if o.into and not served:
		var it: Dictionary = o.into.ready()
		if not it.is_empty():
			o.into.items.erase(it)
	match o.style:
		"nose":
			_forks(o, v)
		"through":
			_trailers(o, v)
		"tail":
			_crane(o, v, dt)
	for w: Variant in ([o.out] if o.into == o.out else [o.into, o.out]):
		if w:
			w.step(dt)
			_draw_way(o, w)


## How the pallets lie on the rollers, so that the vehicle gets them as it wants to have them.
static func lie(style: String) -> Basis:
	return Basis(Vector3.UP, {"through": PI / 2, "tail": PI}.get(style, 0.0))


func _draw_way(o: Dictionary, w: RollerWay) -> void:
	var b: Basis = Transform3D(o.xf).basis * lie(o.style)
	for it: Dictionary in w.items:
		var p := w.at(it.u)
		for j in it.keys.size():
			fleet.goods(it.keys[j], Transform3D(b.rotated(Vector3.UP, it.turns[j]), p))
			p.y += fleet.height(it.keys[j])


## A stack for the vehicle, taken off the rollers.
func _off(o: Dictionary, j: int) -> Dictionary:
	if o.out == null:
		return {}
	for it: Dictionary in o.out.items:
		if it.out and not it.back and it.j == j:
			o.out.items.erase(it)
			return it
	return {}


# =============================================================== forklifts ==
func _forks(o: Dictionary, v: Rig) -> void:
	if o.job == "load" and o.taken == 0 and fleet.holds(v):
		o.taken = 1
		var n := 0
		for j in ceili(float(o.list.size()) / PER[o.type]):
			n += _off(o, j).get("keys", []).size()
		late += o.list.size() - n
		if n < o.list.size() and OS.has_environment("TELL"):
			print("         late at %s: wanted %s, given %d, there %d; " % [BayWays.name_of(o.y), o.list, o.given, n], floors[o.y.b].crew.map(func(w: Dictionary) -> Array: return [w.key, w.steps.size(), w.steps[0][0] if not w.steps.is_empty() else "", w.end.get("o", {}).get("y", {})]) if _served(o) else "")
	elif o.job == "unload" and o.taken == 0 and fleet.progress(v) > 0.62:
		o.taken = 1
		if o.into == null:
			return
		o.down = o.list2
		for j in ceili(float(o.list2.size()) / PER[o.type]):
			var keys: Array = o.list2.slice(j * PER[o.type], (j + 1) * PER[o.type])
			o.into.add({"keys": keys, "turns": keys.map(func(_k: String) -> float: return 0.0), "u": _station(o, j, o.list2.size())})
	elif o.job == "unload" and o.taken == 0 and not fleet.holds(v):   # on the rollers, the forks go down
		fleet.stack(o.type, o.list2, Transform3D(o.xf).translated_local(Vector3(0, 0, Fleet.spec(o.type).dock)), FleetView.TABLE)


# ================================================================= tuggers ==
## Pallets slide from the rollers onto the trailers and back, the one that is farthest along the line first.
func _trailers(o: Dictionary, v: Rig) -> void:
	if v == null or v.state == "drive" or o.into == null:
		return
	var xf: Transform3D = o.xf
	if v.state != "unload":
		fleet._turned[v.id] = (xf.affine_inverse() * FleetView.frame(v.leg.trailer(0, v.s)).origin).x < 0.0
	var spots := []
	for i in 4:
		var k := fleet.place(v, i)
		spots.append(fleet.stand(v.leg.trailer(k / 2, v.s)).translated_local(FleetView.deck(k)))
	var x := spots.map(func(q: Transform3D) -> float: return (xf.affine_inverse() * q.origin).x)
	if v.state != "unload":
		o.xs = x
	if not v.state in ["load", "unload"]:
		return
	var time: float = v.fit - (v.t - sim.frac)
	var order := range(v.load.size())
	order.sort_custom(func(p: int, q: int) -> bool: return x[p] > x[q])
	for n in order.size():
		var i: int = order[n]
		var u := clampf((time - 1.0 - n * 1.3) / 1.6, 0.0, 1.0)
		var key: String = v.load[i][0]
		var to: Transform3D = spots[i]
		var there := Transform3D(xf.basis * lie("through"), xf * Vector3(x[i], ROLL_Y, ROLL_Z))
		if v.state == "load":
			if u > 0.0 and o.taken <= n:
				o.taken = n + 1
				var it := _off(o, i)
				late += 1 if it.is_empty() else 0
				o.get_or_add("slide", {})[i] = o.out.at(it.u) if not it.is_empty() else there.origin
			if u > 0.0:
				var s: Vector3 = o.slide[i]
				fleet.goods(key, Transform3D(_toward(there.basis, to.basis, u), s.lerp(to.origin, smoothstep(0.0, 1.0, u))))
		elif u < 1.0:
			fleet.goods(key, Transform3D(_toward(to.basis, there.basis, u), to.origin.lerp(there.origin, smoothstep(0.0, 1.0, u))))
		elif o.taken <= n:
			o.taken = n + 1
			o.down = o.down + [key]
			if o.into.items.any(func(it: Dictionary) -> bool: return absf(it.u - o.row - x[i]) < 1.0):
				jams += 1
			o.into.add({"keys": [key], "turns": [0.0], "u": o.row + x[i]})


static func _toward(a: Basis, b: Basis, u: float) -> Basis:
	return Basis(Vector3.UP, lerp_angle(a.get_euler().y, b.get_euler().y, smoothstep(0.0, 1.0, u)))


# ==================================================================== guns ==
## Where the platform for guns stands at the front of its way.
func gun_front(o: Dictionary) -> Transform3D:
	return Transform3D(o.xf).translated_local(Vector3(HallFloor.GUN_X, 0.04, GUN_Z)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


## What has to stand at the front: "gun", "empty" for one that is about to come, or nothing.
func gun_need(o: Dictionary) -> String:
	if o.get("ground", "") != "":
		return "empty"
	if o.job == "unload" and not o.list2.is_empty() and Fleet.is_gun(o.list2[0]):
		return "empty" if o.taken == 0 else ""
	if not o.list.is_empty() and Fleet.is_gun(o.list[0]):
		return "gun" if o.job != "load" or o.taken == 0 else ""
	if o.coming.any(Fleet.is_gun):
		return "empty"
	if sim.transport.routes[o.route].bays[o.end].size() == 1:   # it is a long way, so it sets out while the gun is still being loaded
		for v: Rig in fleet.rigs_of(o.route):
			if v.state == "load" and v.side != o.end and FleetView.keys_of(v.load).any(Fleet.is_gun):
				return "empty"
	return ""


## The same for a house that nobody has looked at so far.
func gun_soon(o: Dictionary) -> String:
	var g := _guests(o)
	for v: Rig in g:
		if v != null and v.state != "load" and FleetView.keys_of(v.load).any(Fleet.is_gun):
			return "empty"
	if g[0] != null and g[0].state == "load":
		return ""
	return "gun" if o.t < 8.0 and gun_need(o) == "gun" else ""


## The platform while nobody sees the inside of the house: it comes out of the gate and goes back there.
func _cart(o: Dictionary, dt: float) -> void:
	if _served(o):
		o.cart = {}
		return
	var need := gun_need(o)
	var long := Geo.length3(o.guns)
	if o.cart.is_empty():
		if need == "":
			return
		o.cart = {"s": long if o.t <= 0.0 and need == "gun" else 0.0, "key": o.list[0] if need == "gun" else ""}
	var c: Dictionary = o.cart
	c.s = move_toward(c.s, long if need != "" else 0.0, dt * CART_SPEED)
	if need == "" and c.s <= 0.0:
		o.cart = {}
		return
	var r := RangeShow.along_path(o.guns, 1.0 - c.s / long)
	var at := Transform3D(Basis(Vector3.UP, atan2(r[1].x, r[1].z)), Vector3(r[0].x, Transform3D(o.xf).origin.y + 0.04, r[0].z))
	fleet.put("gun_cart", "body", at)
	if c.key != "":
		fleet.goods(c.key, at.translated_local(Vector3(0, CART, 0)))


## The platform at the front right now: the one of the house or the simple one. It has "key".
func _platform(o: Dictionary) -> Dictionary:
	return floors[o.y.b].cart_at(o) if _served(o) else o.cart


# =================================================================== crane ==
func _tall(key: String) -> float:
	return 1.75 if Fleet.is_gun(key) else fleet.height(key)


## In which order the crane takes them: of every stack the upper one first.
static func _order(n: int, load: bool) -> Array:
	var out := range(n)
	if load:
		for j in range(0, n - 1, 2):
			out[j] = j + 1
			out[j + 1] = j
	return out


## Pallets wait in stacks of two at the front of their way. The crane takes them over to the truck one by one and sets
## down what comes on the other way, where it rolls on at once. Or a whole gun.
func _crane(o: Dictionary, v: Rig, dt: float) -> void:
	var xf: Transform3D = o.xf
	var hook := REST
	var dock := float(Fleet.TYPES.truck.dock)
	if o.job in ["load", "unload"]:
		var loads: bool = o.job == "load"
		var keys: Array = o.list if loads else o.list2
		var n := keys.size()
		var ids := _order(n, loads)
		var time: float = v.fit - (v.t - sim.frac)
		var each := (v.fit - START * 2.0) / maxi(1, n)
		var now := floori((time - START) / each)
		var u := clampf((time - START) / each - now, 0.0, 1.0)
		# the truck looks out of the bay, the frame of the bay looks to the wall
		var bed := func(i: int) -> Vector3:
			var b := FleetView.bed(i, keys[i])
			return Vector3(-b.x, b.y, dock - b.z)
		var ground := func(i: int) -> Vector3:
			if Fleet.is_gun(keys[i]):
				return Vector3(HallFloor.GUN_X, CART + 0.04, GUN_Z)
			return Vector3(HallFloor.LANE_X[1 if loads else 0], ROLL_Y + (fleet.height(keys[i - 1]) if i % 2 else 0.0), PICK_Z)
		var top := func(i: int, p: Vector3) -> Vector3: return p + Vector3(0, _tall(keys[i]) + SLING, 0)
		while loads and now >= o.taken and o.taken < n:   # off the rollers or the platform
			var i: int = ids[o.taken]
			o.grab = ground.call(i)
			if Fleet.is_gun(keys[i]):
				var c := _platform(o)
				late += 1 if c.get("key", "") == "" else 0
				if not c.is_empty():
					c.key = ""
			else:
				var it: Dictionary = o.out.items[0] if o.out and not o.out.items.is_empty() and not o.out.items[0].back else {}
				if it.is_empty():
					late += 1
				else:
					o.grab = xf.affine_inverse() * o.out.at(it.u)
					o.out.take(it)
					for k: String in it.keys:
						o.grab.y += fleet.height(k)
			o.taken += 1
		for q in n:
			var i: int = ids[q]
			var key: String = keys[i]
			var s: Vector3 = (o.grab if q == now else ground.call(i)) if loads else bed.call(i)
			var d: Vector3 = bed.call(i) if loads else ground.call(i)
			var at := s if q > now else d
			var shown: bool = q <= now if loads else (q > now or (q == now and u < 0.75))
			if q == now and u < 0.75:
				at = _swing(s, d, u / 0.75, HIGH - SLING - _tall(key))
				hook = top.call(i, at)
			elif q == now:   # back for the next one
				var next := REST
				if q + 1 < n:
					var i2: int = ids[q + 1]
					next = top.call(i2, ground.call(i2) if loads else bed.call(i2))
				hook = _swing(top.call(i, d), next, (u - 0.75) / 0.25, HIGH)
			if not loads and not shown and o.taken <= q:
				_set_down(o, i, n)
				o.taken = q + 1
			if shown:
				fleet.goods(key, xf * Transform3D(Basis(Vector3.UP, PI), at))
		if now < 0 and n > 0:
			var i: int = ids[0]
			hook = _swing(o.from, top.call(i, ground.call(i) if loads else bed.call(i)), clampf(time / START, 0.0, 1.0), HIGH)
		if now >= n and n > 0:
			hook = o.hook.lerp(REST, 1.0 - exp(-dt * 2.0))
	else:
		hook = o.hook.lerp(REST, 1.0 - exp(-dt * 1.5))
	o.hook = hook
	_draw_crane(xf.translated_local(CRANE), hook - CRANE)


func _set_down(o: Dictionary, i: int, n: int) -> void:
	var key: String = o.list2[i]
	o.down = o.down + [key]
	if Fleet.is_gun(key):
		o.ground = key   # it stands on the ground until a platform is there
		return
	if o.into == null:
		return
	var w: RollerWay = o.into
	if i % 2 == 0:
		if not w.items.is_empty() and w.items[-1].u < 1.0:
			jams += 1
		w.add({"u": 0.0, "hold": i + 1 < n})
	if not w.items.is_empty():
		w.items[-1].keys.append(key)
		w.items[-1].turns.append(0.0)
		if i % 2:
			w.items[-1].hold = false


## Up, across and down again. t: 0 to 1, top: height on the way.
static func _swing(a: Vector3, b: Vector3, t: float, top: float) -> Vector3:
	var h := maxf(top, maxf(a.y, b.y))
	var across := smoothstep(0.18, 0.8, t)
	var p := a.lerp(b, across)
	p.y = lerpf(a.y, h, smoothstep(0.0, 0.3, t)) if t < 0.5 else lerpf(h, b.y, smoothstep(0.68, 1.0, t))
	return p


## The crane stands with its cab to the road. hook: where the hook hangs, seen from the middle of the turntable.
func _draw_crane(at: Transform3D, hook: Vector3) -> void:
	var base := at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	fleet.put("yard_crane", "body", base)
	var yaw := atan2(-hook.x, -hook.z)
	var house := at * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	fleet.put("yard_crane", "house", house)
	var reach := Vector2(hook.x, hook.z).length() + 0.75
	var rise := TIP_Y - 2.45
	var long := maxf(BOOM, sqrt(reach * reach + rise * rise))
	var up := Basis(Vector3.RIGHT, acos(clampf(reach / long, -1.0, 1.0)))
	var joint := house.translated_local(Vector3(0, 2.45, 0.75))
	fleet.put("yard_crane", "boom", joint * Transform3D(up, Vector3.ZERO))
	fleet.put("yard_crane", "arm", joint * Transform3D(up, up * Vector3(0, 0, BOOM - long)))
	var tip := joint * (up * Vector3(0, 0, -long))
	var h := at * hook
	var rope := maxf(0.3, tip.y - h.y - 0.9)
	fleet.put("yard_crane", "hook", Transform3D(house.basis, h))
	fleet.put("bay_rope", "body", Transform3D(house.basis * Basis.from_scale(Vector3(1, rope, 1)), Vector3(h.x, h.y + 0.9 + rope, h.z)))
