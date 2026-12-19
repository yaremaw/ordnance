class_name Assembly
extends RefCounted
## Vehicles and guns are built on a line: the hull leaves the welding cell, gets its wheels and tracks, its engine, its
## turret and its paint, and drives out of the hall. Every car is real and keeps its model, also when the hall is
## switched to another one. The view reads the same places, so what the player sees is what the simulation counts.

const STATIONS := {"vehicle_assembly": 4, "artillery_plant": 3}   ## stations after the welding cell
const FINISHED := 2          ## finished vehicles or guns a hall has room for
const SPEED := 2.8           ## metres a second on the grounds of a plant
const PULL := 0.9
const GAP := 10.0            ## from one waiting vehicle to the next
const CLEAR := 9.0           ## so far the last one has to be out of the paint booth before the next comes in
const BOOTH := Vector2(22.0, 8.0)        ## last station of the vehicle hall, its line runs along x
const INSET := 4.0           ## a tank at the edge of the grounds stands so far inside, see Fleet "armour"
const TURN := 4.0            ## a tank turns on the spot in the time it needs for so many metres
const STRIP := 24.0          ## line of the way along the front of the vehicle hall
const CORNER := 48.5         ## and beside its gate
const HOMES := ["vehicle_assembly", "rail_station"]
const ROWS := [-1.6, -6.0]   ## the station parks tanks in two rows under its gantry
const PARK := 34.0           ## first place of a row, the others are GAP behind it
const PLACES := 6

static var _ways := {}


## The places where tanks can leave or enter: side of the building and place along it, the best first.
static func doors(def_id: String) -> Array:
	if def_id == "rail_station":
		return [[3, -3.0], [3, -4.5], [3, -6.0], [3, -7.0]]
	return [[0, BOOTH.y]]   # the hall is one house without grounds: the tanks leave straight through the east door


static func is_door(def_id: String, side: int, x: float) -> bool:
	return doors(def_id).any(func(d: Array) -> bool: return d[0] == side and absf(d[1] - x) < 0.05)


## Part of the front that the way to a gate needs, nobody else can have a bay there: [from, to].
static func strip(b: Building, side: int, x: float) -> Array:
	return [-b.half.x, x + 2.5] if b.def_id == "vehicle_assembly" and side == 3 else [x - 2.5, x + 2.5]


## Way of a finished vehicle from the paint booth to the edge of the grounds, in the axes of the hall.
static func way_out(b: Building, gate: Dictionary) -> PackedVector2Array:
	var k := "%d %.1f" % [gate.get("side", 3), gate.get("x", -CORNER)]
	if not _ways.has(k):
		var n: Vector2 = Lanes.OUT[int(gate.get("side", 3))]
		var end := n * absf(n.dot(b.half)) + Vector2(-n.y, n.x) * float(gate.get("x", -CORNER)) - n * INSET
		var pts := PackedVector2Array([BOOTH])
		if gate.get("side", 3) != 0:
			pts.append(Vector2(CORNER, BOOTH.y))
			if absf(end.x - CORNER) > 0.1:
				pts.append(Vector2(CORNER, STRIP))
		pts.append(end)
		_ways[k] = Way.rounded(pts, 5.0) if pts.size() > 2 else pts
	return _ways[k]


## Way of a tank from the gate of the station to the end of its row.
static func way_in(gate: Dictionary, row: int) -> PackedVector2Array:
	var x := -float(gate.get("x", -3.0))
	var k := "row %d %.1f" % [row, x]
	if not _ways.has(k):
		_ways[k] = Way.rounded(PackedVector2Array([Vector2(x, 12.0), Vector2(x, ROWS[row]), Vector2(PARK, ROWS[row])]), 5.0)
	return _ways[k]


static func way(b: Building, gate: Dictionary, row := 0) -> PackedVector2Array:
	return way_in(gate, row) if b.def_id == "rail_station" else way_out(b, gate)


## Angle that is left to turn at the gate.
static func _bend(b: Building, gate: Dictionary) -> float:
	if b.def_id == "rail_station":
		return 0.0
	var l := way_out(b, gate)
	return angle_difference(Way.dir(l, Geo.length(l)).angle(), Lanes.OUT[int(gate.get("side", 3))].angle())


static func reach(b: Building, gate: Dictionary, row := 0) -> float:
	return Geo.length(way(b, gate, row)) + (TURN if absf(_bend(b, gate)) > 0.1 else 0.0)


## Where a vehicle is after so many metres: x, z and heading in the axes of the building, like Rig.pose.
static func pose(b: Building, gate: Dictionary, row: int, s: float) -> Vector3:
	var l := way(b, gate, row)
	var long := Geo.length(l)
	var p := Way.at(l, minf(s, long))
	var h := Way.dir(l, clampf(s, 0.01, long - 0.01)).angle()
	if s > long:
		h += _bend(b, gate) * clampf((s - long) / TURN, 0.0, 1.0)
	return Vector3(p.x, p.y, h)


static func cars(b: Building) -> int:
	return b.line.filter(func(k: String) -> bool: return k != "").size()


## Vehicles or guns that are ready.
static func finished(b: Building) -> int:
	var n := 0
	for k: String in b.stock:
		if Defs.PRODUCTS.has(Defs.base_of(k)):
			n += b.count(k)
	return n


## Seconds of one step of the line. A full line hands out one vehicle in the time of the recipe, a short one moves faster.
static func cycle(b: Building) -> float:
	var n: int = STATIONS[b.def_id]
	return float(Defs.RECIPES[b.recipe].time) * maxi(2, cars(b)) / n


## May the line move on? A vehicle that comes into the paint booth needs it empty, and a place behind it.
static func is_free(b: Building) -> bool:
	if b.line[-2] == "":
		return true
	return b.rollout.is_empty() or float(b.rollout[-1].s) >= CLEAR


static func step(b: Building, key: String) -> void:
	for i in range(b.line.size() - 1, 0, -1):
		b.line[i] = b.line[i - 1]
	b.line[0] = key


## Every vehicle in stock stands somewhere. Puts the list right after loading an older game or when somebody took one.
static func match_stock(b: Building) -> void:
	var have := {}
	for i in range(b.rollout.size() - 1, -1, -1):
		var k: String = b.rollout[i].key
		have[k] = int(have.get(k, 0)) + 1
		if have[k] > b.count(k):
			have[k] -= 1
			b.rollout.remove_at(i)
	for k: String in b.stock:
		if Fleet.self_driving(k):
			for i in b.count(k) - int(have.get(k, 0)):
				b.rollout.append({"key": k, "s": 1000.0, "v": 0.0, "row": _short_row(b)})


static func _short_row(b: Building) -> int:
	var n := b.rollout.filter(func(c: Dictionary) -> bool: return int(c.get("row", 0)) == 0).size()
	return 0 if n * 2 <= b.rollout.size() else 1


static func enter(b: Building, key: String) -> void:
	b.rollout.append({"key": key, "s": 0.0, "v": SPEED if b.def_id == "rail_station" else 0.0, "row": _short_row(b)})


## Moves everything that is under way on the grounds of a hall or of the station.
static func drive(b: Building, gate: Dictionary, dt: float) -> void:
	var ahead := {}
	for c: Dictionary in b.rollout:
		var row := int(c.get("row", 0)) if b.def_id == "rail_station" else 0
		var i: int = ahead.get(row, 0)
		ahead[row] = i + 1
		var limit := reach(b, gate, row) if i == 0 else maxf(0.0, Geo.length(way(b, gate, row)) - i * GAP)
		if float(c.s) >= limit:
			c.s = limit
			c.v = 0.0
			continue
		c.v = minf(minf(SPEED, float(c.v) + PULL * dt), sqrt(2.0 * PULL * (limit - float(c.s))) + 0.05)
		c.s = minf(limit, float(c.s) + float(c.v) * dt)


## Is the first one at the gate?
static func is_out(b: Building, gate: Dictionary) -> bool:
	return not b.rollout.is_empty() and float(b.rollout[0].s) >= reach(b, gate) - 0.02
