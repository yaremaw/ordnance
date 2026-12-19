class_name BayWays
extends RefCounted
## Where the goods of every bay go inside a building: an open way from the bay through the wall to a place where the
## forklifts of the house can get at it. A way runs straight in, or straight, sideways and on, round whatever stands
## there. All ways of one building are planned together, so that none of them shuts in the end of another one.
## Everything is in the frame of the building, metres, as Vector2(x, z).

const HALF := 0.72           ## half the width of a way
const GAP := 1.34            ## from the middle of one way to the middle of the next
const BODY := 1.3            ## from the middle of a way to the middle of a forklift that drives past
const STEP := 0.5
const TURNS := 3

static var _floor := {}      ## def_id -> [half, width, height, cells]: 1 where a machine, post or crate stands
static var _low := {}        ## def_id -> low walls that a gate can be put into: Rect2
static var _zones := {}      ## def_id -> HallFloor.split of the empty floor
static var _spots := {}      ## def_id -> {place: where a forklift stands for it}
static var _live := {}       ## building id -> the plan of its bays

var b: Building
var ways := {}               ## id -> {pts, a, wide, stand}
var lost := []               ## ids without an end that can be reached
var grid := AStarGrid2D.new()   ## for the forklifts, with everything that stands here and the ways
var slots := []              ## [{p, a, r, off, stand}]
var parts := PackedInt32Array()   ## see FloorView._survey
var _done := []              ## segments of all ways so far: [a, b, half]
var _stands := []
var _posts := []           ## where forklifts stand at the machines: [[place, roles], ...]
var _taken := []             ## cells of the ways
var _busy := PackedByteArray()   ## 1 near a way or a place where a forklift stands
var _laid := PackedByteArray()   ## 1 near a place for pallets
var _wants := {}             ## id -> what was asked for
var _none := []              ## roles that have no place in this building
var _asked := {}             ## see has_room
var _cells := PackedByteArray()  ## 1 where the grid is solid
var _map := []               ## the parts of the floor as it is now, see _split, empty when it has to be made anew
var _key := ""
var _yaw := 0.0
var _at := Vector2.ZERO


## The plan for a building as it is now. Ways that were there before stay where they are. Every change is a new object.
static func live(sim: Sim, building: Building, skip := 0) -> BayWays:
	var wants := []
	for r: Dictionary in sim.transport.routes.values():
		if r.id == skip:
			continue
		for e in 2:
			if (r.a if e == 0 else r.b) == building.id:
				for y: Dictionary in r.bays[e]:
					wants.append_array(wants_of(sim, building, sim.buildings[r.b if e == 0 else r.a], y))
	var name_: Variant = [building.id, skip] if skip else building.id
	if skip and _live.size() > 200:
		_live.clear()
	var old: BayWays = _live.get(name_, _live.get(building.id))
	if old and (old.b != building or not is_equal_approx(old._yaw, building.yaw) or old._at != building.pos):
		old = null
	var key := str(wants.map(_sign))
	if old == null or old._key != key:
		var o := BayWays.new()
		o.b = building
		o._key = key
		o._yaw = building.yaw
		o._at = building.pos
		o._work(wants, old)
		_live[name_] = o
		old = o
	return old


static func name_of(y: Dictionary) -> String:
	return "%d %d %.2f %s" % [y.b, y.side, y.x, y.type]


static func _sign(w: Dictionary) -> Array:
	return [w.id, w.from.snappedf(0.05), w.dir.snappedf(0.01), w.roles, w.wide]


## The ways that a bay needs: [{id, dir_: in, out or gun, from, dir, least: metres, roles, wide, x}]. other: where the
## goods come from and go to, null when that is not known yet.
static func wants_of(sim: Sim, building: Building, other: Building, y: Dictionary) -> Array:
	var rec: bool = building.def.has("recipes")
	var gives := ["parts"]
	var gets := ["parts"]
	var guns := false
	if other:
		var carries := func(k: String) -> bool: return Fleet.can_carry(y.type, k)
		gives = sim.transport.cargo(building, other).filter(carries)
		gets = sim.transport.cargo(other, building).filter(carries)
		guns = (gives + gets).any(Fleet.is_gun)
	var plain := func(q: String) -> bool: return not Fleet.is_gun(q)
	var style: String = Fleet.spec(y.type).style
	var f := Transform3D(Basis(Vector3.UP, building.yaw), building.center()).affine_inverse() * HallFloor.bay(building, y)
	var d := Geo.v2(f.basis * Vector3(0, 0, -1)).normalized()
	var x: Array = {"through": [HallFloor.TRAIL[0], HallFloor.TRAIL[3]], "tail": HallFloor.LANE_X}.get(style, [0.68, -0.68])
	var least: float = {"through": 1.5, "tail": 2.5}.get(style, 1.0)
	var out := []
	if gets.any(plain):
		out.append({"kind": "in", "least": least, "roles": ["in"] if rec else ["any"], "wide": false, "x": x[0]})
	if gives.any(plain):
		out.append({"kind": "out", "least": least, "roles": ["out"] if rec else ["any"], "wide": false, "x": x[1]})
	if guns:
		out.append({"kind": "gun", "least": 3.0, "roles": ["gun"], "wide": true, "x": HallFloor.GUN_X})
	for w: Dictionary in out:
		w.id = name_of(y) + " " + w.kind
		w.from = Geo.v2(f * Vector3(w.x, 0, 0))
		w.dir = d
	return out


## Is there room for the ways of one bay more?
func has_room(sim: Sim, y: Dictionary, other: Building = null) -> bool:
	var key := name_of(y) + (" %d" % other.id if other else "")
	if not _asked.has(key):
		var was := [ways.duplicate(), _done.size(), _stands.size(), _taken.size(), slots.map(func(s: Dictionary) -> bool: return s.off), _busy.duplicate(), _map]
		var good := true
		for w: Dictionary in wants_of(sim, b, other, y):
			var way := _find(w) if not w.roles in _none else {}
			if way.is_empty():
				good = false
				break
			_lay(w, way)
		ways = was[0]
		_map = was[6]
		_done.resize(was[1])
		_stands.resize(was[2])
		_busy = was[5]
		for i in range(was[3], _taken.size()):
			_block(_taken[i], false)
		_taken.resize(was[3])
		for i in slots.size():
			slots[i].off = was[4][i]
		_asked[key] = good
	return _asked[key]


## The same when the ways of the others may be laid anew.
func could_have(sim: Sim, y: Dictionary, other: Building = null) -> bool:
	var key := "~" + name_of(y) + (" %d" % other.id if other else "")
	if not _asked.has(key):
		var more := wants_of(sim, b, other, y)
		if more.any(func(w: Dictionary) -> bool: return w.roles in _none):
			_asked[key] = false
		else:
			var o := BayWays.new()
			o.b = b
			o._work(more + _wants.values(), null, 1)   # with the others where they are there is no room, see has_room
			_asked[key] = o.lost.is_empty()
	return _asked[key]


# ==================================================================== floor ==
## Low walls of a hall: 0.3 m thick, a good metre high, along the axes.
static func low_walls(def_id: String) -> Array:
	if not _low.has(def_id):
		var out := []
		for e: Dictionary in HallFloor.solids().get(def_id, []):
			var q: Array = e.b
			if not e.has("s") and absf(q[6]) < 0.01 and minf(q[3], q[5]) < 0.32 and maxf(q[3], q[5]) > 1.2 and q[4] > 0.9 and q[4] < 1.3 and q[1] < 0.9:
				out.append(Rect2(q[0] - q[3] * 0.5, q[2] - q[5] * 0.5, q[3], q[5]))
		_low[def_id] = out
	return _low[def_id]


static func floor_of(def_id: String) -> Array:
	if _floor.has(def_id):
		return _floor[def_id]
	var half: Vector2 = Defs.BUILDINGS[def_id].size * 0.5
	var w := int(half.x * 2.0 / STEP)
	var h := int(half.y * 2.0 / STEP)
	var cells := PackedByteArray()
	cells.resize(w * h)
	var low := low_walls(def_id)
	var fill := func(x: float, z: float, sx: float, sz: float, a: float) -> void:
		var r := Vector2(sx, sz).length()
		for j in range(maxi(0, int((z - r + half.y) / STEP)), mini(h, int((z + r + half.y) / STEP) + 1)):
			for i in range(maxi(0, int((x - r + half.x) / STEP)), mini(w, int((x + r + half.x) / STEP) + 1)):
				var d := Vector2((i + 0.5) * STEP - half.x - x, (j + 0.5) * STEP - half.y - z).rotated(a)
				if absf(d.x) < sx and absf(d.y) < sz:
					cells[j * w + i] = 1
	for e: Dictionary in HallFloor.solids().get(def_id, []):
		var q: Array = e.b
		if e.has("s") or q[1] - q[4] * 0.5 > 2.4 or q[1] + q[4] * 0.5 < 0.34:
			continue
		if absf(q[6]) < 0.01 and low.has(Rect2(q[0] - q[3] * 0.5, q[2] - q[5] * 0.5, q[3], q[5])):
			continue
		fill.call(q[0], q[2], q[3] * 0.5 + HALF, q[5] * 0.5 + HALF, float(q[6]))
	for e: Dictionary in HallFloor.halls().get(def_id, []):
		match e.k:
			"assembly":
				fill.call((e.at[0] + e.at[-1]) * 0.5, e.line, absf(e.at[0] - e.at[-1]) * 0.5 + 6.0, 2.6, 0.0)
			"park":
				fill.call(e.p[0], e.p[2], 4.8, 2.4, 0.0)
			"gate":
				fill.call(e.p[0], e.p[2], 9.0, 2.6, 0.0)
			"feed", "pack":   # room for the forklift that serves it
				var d := HallFloor.ahead(float(e.a))
				fill.call(e.p[0] - d.x * 1.6, e.p[2] - d.z * 1.6, 1.0, 1.0, 0.0)
	_floor[def_id] = [half, w, h, cells]
	return _floor[def_id]


static func is_free(def_id: String, p: Vector2) -> bool:
	var m := floor_of(def_id)
	var i := int((p.x + m[0].x) / STEP)
	var j := int((p.y + m[0].y) / STEP)
	return i >= 0 and j >= 0 and i < m[1] and j < m[2] and m[3][j * m[1] + i] == 0


## Every wall that a way goes through: [[place, direction], ...]
static func gates(def_id: String, pts: PackedVector2Array) -> Array:
	var out := []
	var rows := low_walls(def_id).duplicate()
	for q: Array in HallFloor.walls().get(def_id, []):
		if minf(q[2], q[3]) > 0.2 and minf(q[2], q[3]) < 0.36:
			rows.append(Rect2(q[0] - q[2] * 0.5, q[1] - q[3] * 0.5, q[2], q[3]))
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]).normalized()
		for r: Rect2 in rows:
			var along := r.size.x > r.size.y
			if absf(d.y if along else d.x) < 0.9:
				continue
			var c := r.get_center()
			var hit: Variant = Geometry2D.segment_intersects_segment(pts[i], pts[i + 1], Vector2(r.position.x, c.y) if along else Vector2(c.x, r.position.y), Vector2(r.end.x, c.y) if along else Vector2(c.x, r.end.y))
			if hit != null and not out.any(func(g: Array) -> bool: return g[0].distance_to(hit) < 0.8):
				out.append([hit, d])
	return out


# ===================================================================== plan ==
## first: the turn to begin with. Then it only matters whether all find a way, and it ends when that is not possible.
func _work(wants: Array, old: BayWays, first := 0) -> void:
	var m := HallFloor.blocked(b.def_id)
	grid.region = Rect2i(0, 0, m[1], m[2])
	grid.cell_size = Vector2.ONE * STEP
	grid.offset = -Vector2(m[0]) + Vector2.ONE * STEP * 0.5
	grid.jumping_enabled = true
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	_cells = PackedByteArray(m[3])
	for i in m[3].size():
		if m[3][i]:
			grid.set_point_solid(Vector2i(i % m[1], i / m[1]))
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):
		if e.k == "slot":
			slots.append({"p": Vector2(e.p[0], e.p[2]), "r": e.r, "off": false, "stand": _stand(Vector2(e.p[0], e.p[2]), float(e.a))})
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):
		if e.k in ["feed", "pack"]:
			var p := _stand(Vector2(e.p[0], e.p[2]), float(e.a))
			var l: Array = ["in"] if e.k == "feed" else ["out"]
			if p.is_finite() and _joined(p, l):
				_posts.append([p, l])
	for l: Array in [["in"], ["out"], ["any"], ["gun"]]:
		if not slots.any(func(q: Dictionary) -> bool: return q.r in l):
			_none.append(l)
	_busy.resize(m[1] * m[2])
	_laid.resize(m[1] * m[2])
	for q: Dictionary in slots:
		for c: Vector2i in _cells_of(PackedVector2Array([q.p, q.p + Vector2(0.01, 0)]), HALF + 0.62, true):
			_laid[c.y * m[1] + c.x] = 1
	var order := wants.duplicate()
	for turn in range(first, TURNS):
		_clean()
		var kept := []
		if old and turn == 0:   # nothing moves when it does not have to
			for w: Dictionary in order:
				if old.ways.has(w.id) and not w.id in old.lost and str(_sign(old._wants.get(w.id, w))) == str(_sign(w)):
					_lay(w, old.ways[w.id])
					kept.append(w.id)
		for w: Dictionary in order:
			if w.id in kept:
				continue
			var way := _find(w)
			if way.is_empty():
				lost.append(w.id)
				if first and turn == TURNS - 1:
					return
			else:
				_lay(w, way)
		if lost.is_empty() or turn == TURNS - 1:
			break
		# the ones that found no way choose first in the next turn
		var before := order.filter(func(w: Dictionary) -> bool: return w.id in lost)
		order = before + order.filter(func(w: Dictionary) -> bool: return not w.id in lost)
	for w: Dictionary in wants:
		_wants[w.id] = w
		if w.id in lost:
			ways[w.id] = {"pts": PackedVector2Array([w.from, w.from + w.dir * maxf(1.5, float(w.least))]), "a": w.dir.angle(), "stand": Vector2.INF, "wide": w.wide, "roles": w.roles}
	for s: Dictionary in slots:
		s.off = s.off or (s.r != "gun" and not s.stand.is_finite())


func _clean() -> void:
	for c: Vector2i in _taken:
		_block(c, false)
	_taken = []
	_map = []
	for s: Dictionary in slots:
		s.off = false
	ways = {}
	lost = []
	_done = []
	_stands = []
	_busy.fill(0)


## Where the forklift stands before it goes for a pallet at p, INF when it cannot.
func _stand(p: Vector2, a: float) -> Vector2:
	var key := Vector3i(roundi(p.x * 20), roundi(p.y * 20), roundi(a * 10))
	var all: Dictionary = _spots.get_or_add(b.def_id, {})
	if not all.has(key):
		all[key] = _stand_at(p, a)
	return all[key]


func _stand_at(p: Vector2, a: float) -> Vector2:
	var n := HallFloor.nose(b.def_id, {"p": Vector3(p.x, 0.15, p.y), "a": a})
	if n == 0.0:
		return Vector2.INF
	var q := HallFloor.before({"p": Vector3(p.x, 0.15, p.y), "a": a}, HallFloor.REACH[HallFloor.fork_of(b.def_id)], n)
	return Vector2(q.x, q.z)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x - grid.offset.x) / STEP + 0.5), 0, grid.region.size.x - 1), clampi(int((p.y - grid.offset.y) / STEP + 0.5), 0, grid.region.size.y - 1))


func _solid(p: Vector2) -> bool:
	return grid.is_point_solid(_cell(p))


## Which part of the empty floor a point belongs to.
func _zone(p: Vector2) -> int:
	if not _zones.has(b.def_id):
		var m := HallFloor.blocked(b.def_id)
		_zones[b.def_id] = HallFloor.split(m[3], m[1])
	var c := _cell(p)
	return _zones[b.def_id][c.y * grid.region.size.x + c.x]


static func _apart(a: Vector2, b1: Vector2, c: Vector2, d: Vector2) -> float:
	var l := Geometry2D.get_closest_points_between_segments(a, b1, c, d)
	return l[0].distance_to(l[1])


func _clear(p: Vector2, q: Vector2, half: float) -> bool:
	var c := _cell(q)
	var n := _busy[c.y * grid.region.size.x + c.x]
	c = _cell(p)
	if n == 0 and _busy[c.y * grid.region.size.x + c.x] == 0:   # nothing near
		return true
	for s: Array in _done:
		if _apart(p, q, s[0], s[1]) < half + s[2] - 0.12:
			return false
	return _stands.all(func(x: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(x, p, q).distance_to(x) > half + 0.62)


func _ok(p: Vector2, d: Vector2, wide: bool) -> bool:
	if not wide:
		return is_free(b.def_id, p)
	var t := Vector2(-d.y, d.x) * 0.8
	return is_free(b.def_id, p) and is_free(b.def_id, p + t) and is_free(b.def_id, p - t)


func _find(w: Dictionary) -> Dictionary:
	var list := []   # [cost, pts, a, stand]
	var best := [INF]
	var half: float = 1.45 if w.wide else HALF
	var homes := {}   # parts of the floor with a place for these goods
	for s: Dictionary in slots:
		if s.r in w.roles and s.stand.is_finite():
			homes[_zone(s.stand)] = true
	var end := func(pts: PackedVector2Array, d: Vector2, long: float) -> void:
		if long < float(w.least) or long > best[0] + 7.0:
			return
		var p := pts[-1]
		for k in ([0] if w.wide else [0, 1, -1]):   # from ahead or from the sides
			var out := d.rotated(k * PI / 2)
			var cost := long + absi(k) * 1.5 + (pts.size() - 2) * 2.0
			if cost > best[0] + 7.0:
				continue
			var stand := p + out * 3.2
			var a := atan2(out.x, out.y)   # the forklift looks back along the way
			if w.wide:
				if _solid(stand):
					continue
			else:
				stand = _stand(p, a)
				if not stand.is_finite() or _solid(stand):
					continue
			if not homes.has(_zone(stand)) or not _clear(p + out * 0.9, stand, 0.55):
				continue
			for i in pts.size() - 1:   # sideways it must not stand on its own way
				if k and Geometry2D.get_closest_point_to_segment(stand, pts[i], pts[i + 1]).distance_to(stand) < BODY:
					cost = INF
			for i in pts.size() - 1:   # over places for pallets only when there is no other way
				for q in range(1, int(pts[i].distance_to(pts[i + 1]) / STEP) + 1):
					var c := _cell(pts[i].move_toward(pts[i + 1], q * STEP))
					if _laid[c.y * grid.region.size.x + c.x]:
						cost += 1.5
			if cost == INF:
				continue
			best[0] = minf(best[0], cost)
			list.append([cost, pts.duplicate(), a, stand])
	var d: Vector2 = w.dir
	var side := Vector2(-d.y, d.x)
	var a0: Vector2 = w.from
	var reach := 0.0
	while reach < 30.0:
		var p := a0 + d * reach
		if reach > 0.6 and (not _ok(p, d, w.wide) or not _clear(a0 + d * maxf(0.0, reach - STEP), p, half)):
			break
		if reach >= 1.0:
			end.call(PackedVector2Array([a0, p]), d, reach)
		if reach >= 0.5 and reach < best[0] + 2.0 and not w.wide and is_equal_approx(fmod(reach, 1.0), 0.0):
			for s: float in [1.0, -1.0]:
				var l := 0.5
				while l < 11.0 and reach + l < best[0] + 5.0:
					var q := p + side * s * l
					if not _ok(q, side, false) or not _clear(p + side * s * (l - STEP), q, half):
						break
					if l >= 1.5:
						end.call(PackedVector2Array([a0, p, q]), side * s, reach + l)
						var c := 0.5
						while c < 16.0 and reach + l + c < best[0] + 3.0:
							var z := q + d * c
							if not _ok(z, d, false) or not _clear(q + d * (c - STEP), z, half):
								break
							if c >= 1.5:
								end.call(PackedVector2Array([a0, p, q, z]), d, reach + l + c)
							c += STEP
					l += STEP
		reach += STEP
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in mini(list.size(), 60):
		if i > 12 and i % 4:
			continue
		var c: Array = list[i]
		if _fits(w, c):
			return {"pts": c[1], "a": c[2], "stand": c[3]}
	return {}


func _cells_of(pts: PackedVector2Array, half: float, all := false) -> Array:
	var out := {}
	for i in pts.size() - 1:
		var r := Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1])
		var p := _cell(r.position - Vector2.ONE * half)
		var q := _cell(r.end + Vector2.ONE * half)
		for x in range(p.x, q.x + 1):
			var dx := maxf(maxf(r.position.x - (x * STEP + grid.offset.x), (x * STEP + grid.offset.x) - r.end.x), 0.0)
			if dx >= half:
				continue
			var h2 := half * half - dx * dx   # ways run along the axes
			for y in range(p.y, q.y + 1):
				var dy := maxf(maxf(r.position.y - (y * STEP + grid.offset.y), (y * STEP + grid.offset.y) - r.end.y), 0.0)
				var c := Vector2i(x, y)
				if dy * dy < h2 and (all or not grid.is_point_solid(c)):
					out[c] = true
	return out.keys()


func _block(c: Vector2i, solid := true) -> void:
	grid.set_point_solid(c, solid)
	_cells[c.y * grid.region.size.x + c.x] = 1 if solid else 0


## The parts of the floor as it is now, made of the free strips in every row: [first strip of each row, where the strips
## begin, where they end, strip that stands for the whole part].
func _split() -> Array:
	var w := grid.region.size.x
	var rows := PackedInt32Array()
	var from := PackedInt32Array()
	var to := PackedInt32Array()
	var root := PackedInt32Array()
	var above := 0
	for y in grid.region.size.y:
		var first := from.size()
		rows.append(first)
		var last := (y + 1) * w
		var i := _cells.find(0, y * w)
		var k := above   # strip of the row above
		while i >= 0 and i < last:
			var e := _cells.find(1, i)
			if e < 0 or e > last:
				e = last
			var me := from.size()
			from.append(i)
			to.append(e)
			root.append(me)
			while k < first and to[k] + w <= i:
				k += 1
			var q := k
			while q < first and from[q] + w < e:
				var a := q
				while root[a] != a:
					a = root[a]
				var z := me
				while root[z] != z:
					z = root[z]
				root[maxi(a, z)] = mini(a, z)
				q += 1
			i = _cells.find(0, e) if e < last else -1
		above = first
	rows.append(from.size())
	for n in root.size():   # a strip stands for itself or for an earlier one
		root[n] = root[root[n]]
	return [rows, from, to, root]


func _part(c: Vector2i) -> int:
	var i := c.y * grid.region.size.x + c.x
	for n in range(_map[0][c.y], _map[0][c.y + 1]):
		if i < _map[2][n]:
			return _map[3][n] if i >= _map[1][n] else -1
	return -1


## Is there a way between two free cells?
func _linked(a: Vector2i, z: Vector2i) -> bool:
	if _map.is_empty():
		_map = _split()
	var n := _part(a)
	return n >= 0 and n == _part(z)


## Can one walk round these cells, which were free and no longer are? Then no part of the floor has been cut in two.
func _round(new: Array) -> bool:
	var ring := {}
	for c: Vector2i in new:
		for x in range(c.x - 1, c.x + 2):
			for y in range(c.y - 1, c.y + 2):
				var q := Vector2i(x, y)
				if grid.region.has_point(q) and not grid.is_point_solid(q):
					ring[q] = true
	if ring.is_empty():
		return true
	var todo := [ring.keys()[0]]
	ring.erase(todo[0])
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if ring.erase(c + d):
				todo.append(c + d)
	return ring.is_empty()


func _joined(p: Vector2, roles: Array) -> bool:
	var a := _cell(p)
	if grid.is_point_solid(a):
		return false
	var tries := 0
	for s: Dictionary in slots:
		if s.off or not s.r in roles or (s.r != "gun" and (not s.stand.is_finite() or _solid(s.stand))):
			continue
		var z := _cell(s.stand if s.r != "gun" else s.p)
		if s.r == "gun":   # the place itself is taken by its platform
			z = _near(z)
		if z.x >= 0 and _linked(a, z):
			return true
		tries += 1
		if tries > 6:
			break
	return false


func _near(c: Vector2i) -> Vector2i:
	for r in range(0, 8):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and grid.region.has_point(q) and not grid.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


## Can a forklift get from the end of a way to a place for its goods and to a machine that takes or makes them?
func _served(p: Vector2, roles: Array) -> bool:
	if not _joined(p, roles):
		return false
	var mine := _posts.filter(func(q: Array) -> bool: return q[1] == roles)
	return mine.is_empty() or mine.any(func(q: Array) -> bool: return not _solid(q[0]) and _linked(_cell(p), _cell(q[0])))


## Can everybody still get everywhere with this way on the floor?
func _fits(w: Dictionary, c: Array) -> bool:
	var new := _cells_of(c[1], 1.6 if w.wide else BODY)
	if _map.is_empty():
		_map = _split()
	var map := _map
	for q: Vector2i in new:
		_block(q)
	if not _round(new):
		_map = []
	var good := _served(c[3], w.roles)
	for q: Array in _posts:
		good = good and _joined(q[0], q[1])
	for id: Variant in ways:
		good = good and (not ways[id].stand.is_finite() or _served(ways[id].stand, ways[id].roles))
	for q: Vector2i in new:
		_block(q, false)
	_map = map
	return good


func _lay(w: Dictionary, best: Dictionary) -> void:
	best.wide = w.wide
	best.roles = w.roles
	ways[w.id] = best
	for i in best.pts.size() - 1:
		_done.append([best.pts[i], best.pts[i + 1], 1.45 if w.wide else HALF])
		for s: Dictionary in slots:
			if Geometry2D.get_closest_point_to_segment(s.p, best.pts[i], best.pts[i + 1]).distance_to(s.p) < (2.1 if w.wide else HALF + 0.62):
				s.off = true
	for q: Vector2i in _cells_of(best.pts, (1.45 if w.wide else HALF) + 1.9, true):
		_busy[q.y * grid.region.size.x + q.x] = 1
	if best.stand.is_finite():
		_stands.append(best.stand)
		for q: Vector2i in _cells_of(PackedVector2Array([best.stand, best.stand + Vector2(0.01, 0)]), 1.45 + 0.62 + 0.5, true):
			_busy[q.y * grid.region.size.x + q.x] = 1
	for q: Vector2i in _cells_of(best.pts, 1.6 if w.wide else BODY):
		_block(q)
		_taken.append(q)
	_map = []
