class_name YardView
extends Node3D
## The loading bays at the walls: hatches, roller tables, waiting pallets, the mobile crane beside a truck, posts, and
## the signs of the sections. Pallets come out of a hatch when there is something to fetch and go in when they arrived.
## A bay is drawn in its own frame: the origin is at the wall, +z leads out to the road, x runs along the wall.

const SLIDE := 1.3           ## metres a second that pallets roll
const INSIDE := -0.72        ## middle of a pallet behind the curtain
const TRAIL_X := 1.73        ## middle of a trailer along the wall when a tugger has stopped
const ROLL_Y := 0.44         ## height of the low rollers
const ROLL_Z := 1.22
const LANE_X := [-2.95, -4.4]   ## two roller lanes of a truck bay
const LANE_Z := [0.95, 2.3, 3.65, 5.0]
const GUN_X := -3.7
const GUN_Z := 2.2
const CRANE := Vector3(4.12, 0, 4.4)
const HIGH := 4.8            ## the hook travels at this height with a load under it
const SLING := 0.87          ## from the hook down to the top of the load
const TIP_Y := 7.6           ## top of the boom
const BOOM := 6.23           ## length of the boom when it is drawn in
const LIFT := 3.5            ## seconds for one pallet, as in Transport.handling
const START := 2.5
const REST := Vector3(-0.2, 4.6, 3.6)

var sim: Sim
var world: World
var fleet: FleetView
var _bays := {}              ## key -> what is drawn at a bay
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
	var w := Lanes.wall(sim.buildings[y.b], y.side, y.x)
	var n: Vector2 = w[1]
	return Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Geo.v3(w[0], 0.06))


# ============================================================ what stands ==
static func _name(y: Dictionary) -> String:
	return "%d %d %.2f %s" % [y.b, y.side, y.x, y.type]


## Builds the fixed parts of all bays again. One MultiMesh for each kind of part.
func rebuild() -> void:
	_dirty = false
	if _still:
		_still.queue_free()
	_still = Node3D.new()
	add_child(_still)
	var was := _bays
	_bays = {}
	var xfs := {"bay_hatch": [], "bay_table": [], "bay_rollers": [], "bay_post": []}
	for r: Dictionary in sim.transport.routes.values():
		var gun := false
		var a: Building = sim.buildings[r.a]
		var b: Building = sim.buildings[r.b]
		for k: String in sim.transport.cargo(a, b) + sim.transport.cargo(b, a):
			gun = gun or (FleetView.is_gun(k) and Fleet.can_carry(r.type, k))
		for e in 2:
			for i in r.bays[e].size():
				var y: Dictionary = r.bays[e][i]
				var k := _name(y)
				var f := frame(y)
				var o: Dictionary = was.get(k, {"pile": [], "out": 0.0, "kind": "", "hook": REST, "from": REST, "ask": randf()})
				o.merge({"y": y, "route": r.id, "end": e, "bay": i, "xf": f, "gun": gun}, true)
				_bays[k] = o
				_furnish(r.type, gun, f, xfs, _depth(y, 4.5 if r.type == "truck" else (2.5 if r.type == "tugger" else 1.0)))
				var half := Transport.slot_of(y.type) * 0.5 - 0.12
				for s: float in [-1.0, 1.0]:
					xfs.bay_post.append(f.translated_local(Vector3(s * half, 0, 0.35)))
	for l: Array in sim.transport.stalls.values():
		for y: Dictionary in l:
			for s: float in [-1.0, 1.0]:
				xfs.bay_post.append(frame(y).translated_local(Vector3(s * 1.8, 0, 0.3)))
	for id: String in xfs:
		if not xfs[id].is_empty():
			Models.multi(id, xfs[id], _still, id == "bay_hatch")


func _furnish(type: String, gun: bool, f: Transform3D, xfs: Dictionary, deep := 0.0) -> void:
	var first: int = xfs.bay_hatch.size()
	match Fleet.spec(type).style:
		"nose":
			var wide := 2.0 if type == "heavy" else 1.0
			var tall: float = {"electric": 0.95, "telehandler": 2.0}.get(type, 1.45)
			xfs.bay_hatch.append(f * Transform3D(Basis.from_scale(Vector3(1.0 if wide == 1.0 else 1.75, tall, 1.0)), Vector3.ZERO))
			for s: float in ([0.0] if wide == 1.0 else [-0.6, 0.6]):
				xfs.bay_table.append(f.translated_local(Vector3(s, 0, 0)) * Transform3D(Basis.from_scale(Vector3(1.0 if wide == 1.0 else 0.86, 1, _table(type))), Vector3.ZERO))
		"through":
			for s: float in [-1.0, 1.0]:
				xfs.bay_hatch.append(f * Transform3D(Basis.from_scale(Vector3(1.7, 0.85, 1)), Vector3(s * TRAIL_X, 0, 0)))
				xfs.bay_rollers.append(f.translated_local(Vector3(s * TRAIL_X, 0, ROLL_Z)))
				xfs.bay_rollers.append(f * Transform3D(Basis.from_scale(Vector3(1, 1, 0.5)), Vector3(s * TRAIL_X, 0, 0.25)))
		"tail":
			if gun:
				xfs.bay_hatch.append(f * Transform3D(Basis.from_scale(Vector3(1.95, 1.25, 1.0)), Vector3(GUN_X, 0, 0)))
			for x: float in ([] if gun else LANE_X):
				xfs.bay_hatch.append(f * Transform3D(Basis.from_scale(Vector3(0.82, 0.85, 1)), Vector3(x, 0, 0)))
				for k in 2:
					xfs.bay_rollers.append(f * Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3(1, 1, 1.0)), Vector3(x, 0, 1.6 + k * 2.75)))
	if deep > 1.4:   # a covered way from the hall to the hatch
		for h: Transform3D in xfs.bay_hatch.slice(first):
			xfs.bay_hatch.append(h * Transform3D(Basis.from_scale(Vector3(0.985, 0.985, (deep - 1.15) / 1.3)), Vector3(0, 0, -1.15)))


static var _walls := {}


## Metres from the edge of the grounds back to the wall of the hall, 0 when there is none behind a bay.
func _depth(y: Dictionary, wide: float) -> float:
	if _walls.is_empty():
		_walls = JSON.parse_string(FileAccess.get_file_as_string("res://assets/walls.json"))
	var b: Building = sim.buildings[y.b]
	var w := Lanes.wall(b, y.side, y.x)
	var k := World.scale_of(b.def_id)
	var deep := 0.0
	for s: float in [-1.0, 1.0]:
		var p: Vector2 = b.to_local(w[0] + Vector2(-w[1].y, w[1].x) * s * wide) / k
		var d: Vector2 = -Vector2(w[1]).rotated(b.yaw)
		var near := INF
		for q: Array in _walls.get(b.def_id, []):
			var box := Rect2(q[0] - q[2] * 0.5, q[1] - q[3] * 0.5, q[2], q[3])
			for i in 40:
				if box.has_point(p + d * i * 0.25):
					near = minf(near, i * 0.25 * k)
					break
		if near == INF:
			return 0.0
		deep = maxf(deep, near)
	return deep


## The table reaches as far out as the pallet stands.
static func _table(type: String) -> float:
	return (float(Fleet.spec(type).dock) - float(FleetView.REACH[type]) + 0.5) / 1.5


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
				if sim.building_at(p, 1.0) or sim.road_gap(p) < 1.0 or not Geo.inside(p) or Geo.is_water(p):
					continue
				if pads.any(func(q: PackedVector2Array) -> bool: return Building.overlap(foot, q)):
					continue
				if sim.pylons.values().any(func(q: Dictionary) -> bool: return q.pos.distance_to(p) < 3.0):
					continue
				return [p, n]
	return []


# ================================================================= picture ==
func update(dt: float) -> void:
	if _dirty:
		rebuild()
	elif _signs_dirty:
		_build_signs()
	_clock += dt
	for o: Dictionary in _bays.values():
		if not sim.transport.routes.has(o.route):
			continue
		if fleet.sees(Vector2(o.xf.origin.x, o.xf.origin.z), 14.0):
			_bay(o, dt)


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


func _bay(o: Dictionary, dt: float) -> void:
	var r: Dictionary = sim.transport.routes[o.route]
	var g := _guests(o)
	var v: Rig = g[0]
	var full := _full(r.type, o.pile.size())
	if v and v.state == "load":
		if o.kind != "load":
			o.kind = "load"
			o.from = o.hook
			o.pile = FleetView.keys_of(v.load)
		o.out = minf(_full(r.type, o.pile.size()), o.out + SLIDE * 2.0 * dt)
	elif v and v.state == "unload":
		if o.kind != "unload":
			o.kind = "unload"
			o.from = o.hook
		o.pile = FleetView.keys_of(v.load)
		o.out = _full(r.type, o.pile.size())
	elif o.kind == "load":   # taken along
		o.kind = ""
		o.pile = []
		o.out = 0.0
	elif o.kind == "unload":   # into the building
		o.out -= SLIDE * dt
		if o.out <= 0.0:
			o.kind = ""
			o.pile = []
			o.out = 0.0
	else:
		o.ask -= dt
		if o.ask <= 0.0 or not o.has("want"):
			o.ask = 1.5
			o.want = []
			# nobody puts pallets out for a train before it is known where its trailers stand
			var known: bool = o.has("xs") or Fleet.spec(r.type).style != "through" or (v != null and v.state == "wait")
			if g[1] == null and r.error == "" and known:
				var e: Array = [sim.buildings[r.a], sim.buildings[r.b]]
				o.want = FleetView.keys_of(sim.transport._gather(e[o.end], e[1 - o.end], r.type).list)
		elif g[1] != null:
			o.want = []
		if o.pile == o.want or (o.out <= 0.0):
			if o.out <= 0.0:
				o.pile = o.want.duplicate()
			o.out = minf(_full(r.type, o.pile.size()), o.out + SLIDE * dt) if not o.pile.is_empty() else 0.0
		elif o.want.size() > o.pile.size() and o.want.slice(0, o.pile.size()) == o.pile and Fleet.spec(r.type).style != "nose":
			o.pile = o.want.duplicate()   # one more behind the others
		else:
			o.out -= SLIDE * dt
	match Fleet.spec(r.type).style:
		"nose":
			if o.pile.size() > 0 and not (v and v.state in ["load", "unload"] and fleet.holds(v)):
				var z: float = Fleet.spec(r.type).dock
				var back := z - float(FleetView.REACH[r.type]) - INSIDE
				fleet.stack(r.type, o.pile, o.xf.translated_local(Vector3(0, 0, z - maxf(0.0, back - o.out))), FleetView.TABLE)
		"through":
			_rollers(o, v)
		"tail":
			_crane(o, v, dt)


## Metres of rolling until every pallet of a pile is out.
static func _full(type: String, n: int) -> float:
	match Fleet.spec(type).style:
		"nose":
			return float(Fleet.spec(type).dock) - float(FleetView.REACH[type]) - INSIDE
		"through":
			return ROLL_Z - INSIDE + maxi(0, n - 1) * 0.4
	return LANE_Z[3] - INSIDE + 1.0


# ================================================================= tuggers ==
## Pallets roll over the low tables onto the trailers, one after the other.
func _rollers(o: Dictionary, v: Rig) -> void:
	var xf: Transform3D = o.xf
	if v and v.state != "drive" and not (v.state == "wait" and o.kind == "unload"):   # where the trailers stand beside the tables
		if v.state != "unload":
			fleet._turned[v.id] = (xf.affine_inverse() * FleetView.frame(v.leg.trailer(0, v.s)).origin).x < 0.0
		o.xs = []
		for i in 4:
			var k := fleet.place(v, i)
			var to := FleetView.frame(v.leg.trailer(k / 2, v.s)).translated_local(FleetView.deck(k))
			o.xs.append((xf.affine_inverse() * to.origin).x)
	var busy := v != null and v.state in ["load", "unload"]
	for i in o.pile.size():
		var x: float = o.xs[i] if o.has("xs") else TRAIL_X * (1.0 if i < 2 else -1.0) + (0.66 if i % 2 == 0 else -0.66)
		var at := xf * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x, ROLL_Y, minf(INSIDE + maxf(0.0, float(o.out) - i * 0.4), ROLL_Z)))
		if busy:
			var k := fleet.place(v, i)
			var to := FleetView.frame(v.leg.trailer(k / 2, v.s)).translated_local(FleetView.deck(k))
			var time: float = v.fit - (v.t - sim.frac)
			var u := smoothstep(0.0, 1.0, clampf((time - 1.0 - i * 1.3) / 1.6, 0.0, 1.0))
			if v.state == "unload":
				u = 1.0 - u
			at = Transform3D(to.basis if u > 0.0 else at.basis, at.origin.lerp(to.origin, u))
		fleet.goods(o.pile[i], at)


# =================================================================== crane ==
static func _ground(i: int, key: String) -> Vector3:
	if FleetView.is_gun(key):
		return Vector3(GUN_X, 0.02, GUN_Z)
	return Vector3(LANE_X[i % 2], ROLL_Y, LANE_Z[3 - i / 2])


func _tall(key: String) -> float:
	return 1.75 if FleetView.is_gun(key) else fleet.height(key)


## Pallets wait on two roller lanes. The crane takes them over to the truck one by one, or a whole gun.
func _crane(o: Dictionary, v: Rig, dt: float) -> void:
	var xf: Transform3D = o.xf
	var busy := v != null and v.state in ["load", "unload"]
	var hook := REST
	var dock := float(Fleet.TYPES.truck.dock)
	if busy:
		var n: int = o.pile.size()
		var time: float = v.fit - (v.t - sim.frac)
		var each := (v.fit - START * 2.0) / maxi(1, n)
		var now := floori((time - START) / each)
		var u := clampf((time - START) / each - now, 0.0, 1.0)
		for i in n:
			var key: String = o.pile[i]
			var ground := _ground(i, key)
			# the truck looks out of the bay, the frame of the bay looks to the wall
			var b := FleetView.bed(i, key)
			var bed := Vector3(-b.x, b.y, dock - b.z)
			var s := ground if v.state == "load" else bed
			var d := bed if v.state == "load" else ground
			var at := s if i > now else d
			if i == now and u < 0.75:
				at = _swing(s, d, u / 0.75, HIGH - SLING - _tall(key))
				hook = at + Vector3(0, _tall(key) + SLING, 0)
			elif i == now:   # back for the next one
				var top := d + Vector3(0, _tall(key) + SLING, 0)
				var next := REST
				if i + 1 < n:
					var key2: String = o.pile[i + 1]
					var b2 := FleetView.bed(i + 1, key2)
					next = (_ground(i + 1, key2) if v.state == "load" else Vector3(-b2.x, b2.y, dock - b2.z)) + Vector3(0, _tall(key2) + SLING, 0)
				hook = _swing(top, next, (u - 0.75) / 0.25, HIGH)
			fleet.goods(key, xf * Transform3D(Basis(Vector3.UP, PI), at))
		if now < 0 and n > 0:
			var b := FleetView.bed(0, o.pile[0])
			var first: Vector3 = (_ground(0, o.pile[0]) if v.state == "load" else Vector3(-b.x, b.y, dock - b.z)) + Vector3(0, _tall(o.pile[0]) + SLING, 0)
			hook = _swing(o.from, first, clampf(time / START, 0.0, 1.0), HIGH)
		if now >= n and n > 0:
			hook = o.hook.lerp(REST, 1.0 - exp(-dt * 2.0))
	else:
		hook = o.hook.lerp(REST, 1.0 - exp(-dt * 1.5))
		for i in o.pile.size():
			var to := _ground(i, o.pile[i])
			var z := minf(to.z, INSIDE + (0.0 if not FleetView.is_gun(o.pile[i]) else -4.6) + o.out * (1.0 if not FleetView.is_gun(o.pile[i]) else 1.6) - (i / 2) * 0.35)
			if z > INSIDE - 5.4:
				fleet.goods(o.pile[i], xf * Transform3D(Basis(Vector3.UP, PI), Vector3(to.x, to.y, z)))
	o.hook = hook
	_draw_crane(xf.translated_local(CRANE), hook - CRANE)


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
