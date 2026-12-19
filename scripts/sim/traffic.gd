class_name Traffic
extends RefCounted
## Keeps vehicles apart. Before a vehicle moves on it reserves the ground it will sweep, up to the next place where it
## may stand without being in anybody's way: not in a junction, not before a loading bay, not in a tight bend.
## It may reserve ground behind a vehicle that reserved it earlier and will clear it; then it follows and waits its turn.
## Every reservation only waits for older ones. On a narrow street with many yards they can still stand in a ring, each in
## the next one's place: then the one that has waited longest squeezes past.

const GAP := 0.06            ## air between the outlines, which already have a margin
const STEP := Leg.STEP
const POLITE := 3            ## so many times a vehicle in a bay lets the traffic on the road pass before it insists
const PATIENCE := 15.0       ## seconds a vehicle keeps a junction free for the others while the one ahead stands

const OUT := 900             ## ticks after which the road lets a vehicle out of its bay
const KNOT := 9.0           ## seconds after which a vehicle in a ring of waiting ones squeezes past the others
const NEED := 20.0           ## seconds after which the others let a vehicle on the road go first

var rigs := {}               ## id -> Rig, everything that stands or drives on the site
var jams := 0                ## vehicles that had to be taken home, should stay 0
var _grid := {}              ## cell -> {rig: circles in it, with the sample each belongs to, in order}
var _turn := 0


# ============================================================ reservations ==
func _hold(r: Rig, i: int) -> void:
	var discs := r.leg.discs(i)
	var cells := r.leg.cells(i)
	for n in range(0, cells.size(), 2):
		var c := cells[n + 1]
		if not _grid.has(c):
			_grid[c] = {}
		var cell: Dictionary = _grid[c]
		if not cell.has(r.id):
			cell[r.id] = PackedVector4Array()
		var q := discs[cells[n]]
		cell[r.id].append(Vector4(q.x, q.y, q.z, i))


## Ground is always given back in the order in which it was taken.
func _free(r: Rig, i: int) -> void:
	var cells := r.leg.cells(i)
	for n in range(0, cells.size(), 2):
		var c := cells[n + 1]
		if not _grid.has(c) or not _grid[c].has(r.id):
			continue
		var cell: Dictionary = _grid[c]
		while not cell[r.id].is_empty() and cell[r.id][0].w <= i:
			cell[r.id].remove_at(0)
		if cell[r.id].is_empty():
			cell.erase(r.id)
			if cell.is_empty():
				_grid.erase(c)


## Who else has reserved the ground a vehicle needs at a sample of its line: {rig id: last sample in common}.
func _touch(own: int, leg: Leg, at: int) -> Dictionary:
	var out := {}
	var discs := leg.discs(at)
	var cells := leg.cells(at)
	for n in range(0, cells.size(), 2):
		var cell: Variant = _grid.get(cells[n + 1])
		if cell == null:
			continue
		var q := discs[cells[n]]
		for id: int in cell:
			if id == own:
				continue
			var list: PackedVector4Array = cell[id]
			var top := int(out.get(id, -1))
			for k in range(list.size() - 1, -1, -1):   # the latest first, it is the one that counts
				var o := list[k]
				if o.w <= top:
					break
				var d := q.z + o.z + GAP
				if (q.x - o.x) * (q.x - o.x) + (q.y - o.y) * (q.y - o.y) < d * d:
					out[id] = int(o.w)
					break
	return out


static func _next(r: Rig, i: int) -> int:
	return mini(i + 2, r.leg.count() - 1)


## Is the vehicle that was in the way still standing where it stood?
func _same_block(r: Rig) -> bool:
	if r.blocked.is_empty() or not rigs.has(r.blocked[0]):
		return false
	var b: Rig = rigs[r.blocked[0]]
	return b.trip == r.blocked[1] and b.end == r.blocked[2]


## The way from a sample up to the next place to stand: [last sample, {sample: {rig: sample of it}}].
## Empty when somebody stands there, r.blocked tells who.
## picky: 1 = also empty when one of those ahead stands and waits itself, for nothing is won by taking the ground behind
## it; 2 = also empty when anybody else comes first. Then r.after tells who.
func _survey(r: Rig, leg: Leg, from: int, picky := 0) -> Array:
	r.after = []
	var last := leg.count() - 1
	var list := PackedInt32Array()
	var i := from
	while i < last:
		i = mini(i + 2, last)
		list.append(i)
		if leg.keep[i] == 0:
			break
	var found := {}
	list.reverse()   # the far end first: that is where somebody stands most often
	for k in list:
		var t := _touch(r.id, leg, k)
		for id: int in t.keys():
			var o: Rig = rigs[id]
			if r.squeeze > 0 and o.state == "drive" and o.stuck > 1.0:
				t.erase(id)
				continue
			if t[id] >= o.end:   # that is where the other one will stay
				r.blocked = [id, o.trip, o.end]
				return []
			if picky == 2 or (picky == 1 and o.stuck > 1.0 and t[id] >= o.held):
				r.after = [id, o.trip, t[id]]
				return []
		if not t.is_empty():
			found[k] = t
	return [i, found]


## Tries to reserve the way up to the next place to stand. False when somebody stands there.
func _extend(r: Rig) -> bool:
	if r.end >= r.leg.count() - 1:
		return false
	if r.stuck > KNOT and r.squeeze == 0 and (_turn + r.id) % 5 == 0 and _waits_for(r, r):
		r.squeeze = 3
		r.blocked = []
		r.again = 0
	if _turn < r.again or _same_block(r):
		return false
	var picky := 1 if r.stuck < PATIENCE else 0
	if picky and _still(r, 1):
		return false
	r.blocked = []
	var way := _survey(r, r.leg, r.end, picky)
	if way.is_empty():
		if r.blocked.is_empty():
			r.again = _turn + 6
		return false
	if r.squeeze == 0 and _in_need(r, r.leg, _next(r, r.end), way[0]):
		r.again = _turn + 6
		return false
	r.squeeze = maxi(r.squeeze - 1, 0)
	_book(r, way)
	return true


## Is the one that a vehicle lets go first still there? picky: 1 = only while that one stands.
func _still(r: Rig, picky: int) -> bool:
	if r.after.is_empty() or not rigs.has(r.after[0]):
		return false
	var o: Rig = rigs[r.after[0]]
	return o.trip == r.after[1] and o.held <= r.after[2] and (picky == 2 or o.stuck > 1.0)


func _book(r: Rig, way: Array) -> void:
	while r.end < way[0]:
		r.end = _next(r, r.end)
		_hold(r, r.end)
	for k: int in way[1]:
		var g := {}
		for id: int in way[1][k]:
			g[id] = [rigs[id].trip, way[1][k][id]]
		r.gates[k] = g


## Does one vehicle wait for another one to move on, directly or through others? It may wait because somebody stands
## in its way, because it follows somebody, or because it lets somebody go first.
func _waits_for(a: Rig, b: Rig) -> bool:
	var seen := {a.id: true}
	var list: Array[Rig] = [a]
	while not list.is_empty():
		var o: Rig = list.pop_back()
		var ids := [o.lets]
		if not o.blocked.is_empty():
			ids.append(o.blocked[0])
		if not o.after.is_empty():
			ids.append(o.after[0])
		for i: int in o.gates:
			if not _open(o.gates[i]):
				ids.append_array(o.gates[i].keys())
		for id: int in ids:
			if id == b.id:
				return true
			if not seen.has(id) and rigs.has(id):
				seen[id] = true
				list.append(rigs[id])
	return false


## Would a way up to a sample take ground that somebody on the road has been waiting for far too long?
func _in_need(r: Rig, leg: Leg, from: int, to: int) -> bool:
	r.lets = 0
	for o: Rig in rigs.values():
		if o == r:
			continue
		if not o.plea.is_empty():
			if _pleads(o) and not (r.state == "drive" and r.stuck >= NEED * 1.5) and not (_pleads(r) and r.plea.since <= o.plea.since) and not _waits_for(o, r):
				for i in range(from, to + 1, 2):
					var c := leg.cells(i)
					for n in range(1, c.size(), 2):
						if o.plea.want.has(c[n]):
							r.lets = o.id
							return true
			continue
		if o.state != "drive" or o.stuck < NEED or (r.state == "drive" and r.stuck >= o.stuck) or _waits_for(o, r):
			continue
		if o.wish.is_empty() or o.wish[0] != o.trip or o.wish[1] != o.end:
			o.wish = [o.trip, o.end, _wants(o.leg, o.end)]
		for i in range(from, to + 1, 2):
			var c := leg.cells(i)
			for n in range(1, c.size(), 2):
				if o.wish[2].has(c[n]):
					r.lets = o.id
					return true
	return false


## The ground from a sample up to the next place to stand: {cell: true}.
func _wants(leg: Leg, from: int) -> Dictionary:
	var out := {}
	var k := from
	while k < leg.count() - 1:
		k = mini(k + 2, leg.count() - 1)
		var c := leg.cells(k)
		for n in range(1, c.size(), 2):
			out[c[n]] = true
		if leg.keep[k] == 0:
			break
	return out


## Has a vehicle been waiting for the road in its bay for too long? Then the others stop before its way out.
func _pleads(r: Rig) -> bool:
	return not r.plea.is_empty() and _turn - r.plea.last < 20 and _turn - r.plea.since > OUT


## Puts a vehicle at the start of a line. False when the way out is taken; then it stays where it is.
## standing: it only has to find room there, not a free way.
func start(r: Rig, leg: Leg, standing := false) -> bool:
	if not standing:
		if r.plea.is_empty() or _turn - r.plea.last >= 100:
			r.plea = {"leg": null, "since": _turn}
		if r.plea.leg != leg:
			r.plea.leg = leg
			r.plea.want = _wants(leg, 0)
		r.plea.last = _turn
	if not standing and (_turn < r.again or (r.leg and _same_block(r) and (_turn - r.plea.since < KNOT * 20.0 or (_turn + r.id) % 5 > 0))):
		return false
	if not standing and _turn - r.plea.since > KNOT * 20.0 and (_turn + r.id) % 5 == 0 and _waits_for(r, r):
		r.squeeze = 3
	r.blocked = []
	var way := []
	if not standing:
		# later it goes behind others too, but not behind one that stands: it would only keep the road for itself
		var picky := 2 if r.asked + 1 < POLITE else (1 if r.asked < 60 else 0)
		if not (picky and _still(r, picky)):
			way = _survey(r, leg, 0, picky)
		if way.is_empty():
			if r.blocked.is_empty():   # somebody else goes first
				r.asked += 1
				r.again = _turn + 10
			return false
		if r.squeeze == 0 and r.asked < 150 and _in_need(r, leg, 0, way[0]):
			r.asked += 1
			r.again = _turn + 10
			return false
	for id: int in _touch(r.id, leg, 0):
		r.blocked = [id, rigs[id].trip, rigs[id].end]
		return false
	_release(r)
	r.plea = {}
	r.leg = leg
	r.trip += 1
	r.s = 0.0
	r.was = 0.0
	r.speed = 0.0
	r.held = 0
	r.end = 0
	r.gates = {}
	r.after = []
	r.lets = 0
	r.stuck = 0.0
	r.asked = 0
	r.again = 0
	r.squeeze = 0
	_hold(r, 0)
	if not standing:
		_book(r, way)
	return true


## A vehicle has come to the end of its line and needs only the ground it stands on.
func settle(r: Rig) -> void:
	r.s = r.leg.length
	r.speed = 0.0
	r.gates = {}
	while r.held < r.end:
		_free(r, r.held)
		r.held = _next(r, r.held)


## Reserves what a vehicle has reserved before, after loading a game.
func claim(r: Rig) -> void:
	var i := r.held
	_hold(r, i)
	while i < r.end:
		i = _next(r, i)
		_hold(r, i)


func _release(r: Rig) -> void:
	if r.leg == null:
		return
	var i := r.held
	_free(r, i)
	while i < r.end:
		i = _next(r, i)
		_free(r, i)


## Takes a vehicle off the road, it stays in the list.
func lift(r: Rig) -> void:
	_release(r)
	r.leg = null


func remove(r: Rig) -> void:
	lift(r)
	rigs.erase(r.id)


# ================================================================ movement ==
func advance(dt: float) -> void:
	_turn += 1
	for r: Rig in rigs.values():
		r.was = r.s
		if r.state == "drive" and r.leg:
			_drive(r, dt)


func _drive(r: Rig, dt: float) -> void:
	var spec := Fleet.spec(r.type)
	var stop := r.speed * r.speed / (2.0 * Leg.BRAKE) + 4.0
	var last := r.leg.count() - 1
	if r.end < last and r.end * STEP - r.s < stop + 3.0 and (_turn + r.id) % 3 == 0:
		for guard in 12:
			if not _extend(r) or r.end * STEP - r.s > stop + 6.0:
				break
	var limit := minf(r.end * STEP, r.leg.length)
	# ground that somebody reserved earlier
	var i := r.held
	while i < r.end and i * STEP < r.s + stop + 2.0:
		i = _next(r, i)
		if r.gates.has(i):
			if _open(r.gates[i]):
				r.gates.erase(i)
			else:
				limit = minf(limit, maxf(i - 2, 0) * STEP)
				break
	var left := maxf(limit - r.s, 0.0)
	var top := minf(r.leg.at(r.leg.vmax, r.s), sqrt(2.0 * Leg.BRAKE * left) + 0.15)
	if left < 0.001:
		top = 0.0
	if r.speed < top:
		r.speed = minf(top, r.speed + float(spec.accel) * dt)
	else:
		r.speed = maxf(top, r.speed - 3.0 * dt)
	var go := minf(r.speed * dt, left)
	# the gear is changed at a standstill
	var now := r.leg.index(r.s)
	var ahead := r.leg.index(r.s + maxf(go, 0.3))
	if r.leg.gear[ahead] != r.leg.gear[now]:
		r.speed = minf(r.speed, 0.6)
	r.s += go
	r.stuck = r.stuck + dt if go < 0.002 and r.s < r.leg.length - 0.01 else 0.0
	var h := mini(int(r.s / STEP), last)
	while r.held < r.end and _next(r, r.held) <= h:
		_free(r, r.held)
		r.gates.erase(r.held)
		r.held = _next(r, r.held)


## Have all the others left the ground behind them?
func _open(gate: Dictionary) -> bool:
	for id: int in gate:
		if not rigs.has(id):
			continue
		var o: Rig = rigs[id]
		if o.trip == gate[id][0] and o.held <= gate[id][1]:
			return false
	return true


# =================================================================== tests ==
## Outlines of a vehicle and its trailers as they are drawn now.
static func shapes(r: Rig) -> Array[PackedVector2Array]:
	var spec := Fleet.spec(r.type)
	var out: Array[PackedVector2Array] = [box(r.leg.pose(r.s), spec.front, spec.rear, spec.width)]
	for k in r.leg.trail.size():
		out.append(box(r.leg.trailer(k, r.s), spec.trailer, spec.trailer, spec.width))
	return out


static func box(p: Vector3, front: float, rear: float, width: float) -> PackedVector2Array:
	var d := Vector2.from_angle(p.z)
	var n := Vector2(-d.y, d.x) * width * 0.5
	var c := Vector2(p.x, p.y)
	return PackedVector2Array([c + d * front + n, c + d * front - n, c - d * rear - n, c - d * rear + n])
