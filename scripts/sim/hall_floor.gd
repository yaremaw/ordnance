class_name HallFloor
extends RefCounted
## What stands on the floor of every kind of building, read from the files that the model scripts write, and where
## forklifts can drive in there. The simulation and the view both use it. Everything is in the frame of the building.

const FLOOR := 0.15
const REACH := {"house": 1.1, "electric": 1.1, "diesel": 1.42, "telehandler": 2.95, "heavy": 1.8}   ## from the axle to the pallet
const TRAIL := [2.39, 1.07, -1.07, -2.39]   ## pallets on the two trailers of a tugger train, across the bay
const LANE_X := [-2.3, -3.8]   ## ways of a truck bay, in and out
const GUN_X := -3.9
const CELL := 0.5
const MARGIN := 0.62         ## from the middle of a forklift to anything that stands around
const NOSES := [1.35, 1.1, 0.85, 0.65]    ## metres straight ahead into a place, the first that the room allows

static var _files := {}
static var _lock := Mutex.new()
static var _blocked := {}    ## def_id -> [origin, width, height, cells]


static func _file(name_: String) -> Dictionary:
	if not _files.has(name_):
		_files[name_] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/%s.json" % name_))
	return _files[name_]


## Machines, places for pallets, lines: {def_id: [{k, p, a, ...}]}
static func halls() -> Dictionary:
	return _file("halls")


## Boxes of everything that stands there.
static func solids() -> Dictionary:
	return _file("solids")


static func walls() -> Dictionary:
	return _file("walls")


## A bay: the origin is at the edge of the grounds, +z leads out to the road, x runs along it.
static func bay(b: Building, y: Dictionary) -> Transform3D:
	var w := Lanes.wall(b, y.side, y.x)
	var n: Vector2 = w[1]
	return Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Geo.v3(w[0], 0.06))


static func useful(def_id: String) -> bool:
	return halls().get(def_id, []).any(func(e: Dictionary) -> bool: return e.k == "slot")


static func ahead(a: float) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))


## Cells of a kind of building in which something stands.
static func blocked(def_id: String) -> Array:
	_lock.lock()   # the maps of the forklifts are made on other threads
	if not _blocked.has(def_id):
		_blocked[def_id] = _cells_of(def_id)
	var out: Array = _blocked[def_id]
	_lock.unlock()
	return out


static func _cells_of(def_id: String) -> Array:
	var half: Vector2 = Defs.BUILDINGS[def_id].size * 0.5
	var w := int(half.x * 2.0 / CELL)
	var h := int(half.y * 2.0 / CELL)
	var cells := PackedByteArray()
	cells.resize(w * h)
	var fill := func(x: float, z: float, sx: float, sz: float, a: float) -> void:
		var r := Vector2(sx, sz).length()
		for j in range(maxi(0, int((z - r + half.y) / CELL)), mini(h, int((z + r + half.y) / CELL) + 1)):
			for i in range(maxi(0, int((x - r + half.x) / CELL)), mini(w, int((x + r + half.x) / CELL) + 1)):
				var d := Vector2((i + 0.5) * CELL - half.x - x, (j + 0.5) * CELL - half.y - z).rotated(a)
				if absf(d.x) < sx and absf(d.y) < sz:
					cells[j * w + i] = 1
	var all: Dictionary = solids()
	for e: Dictionary in all.get(def_id, []):
		var q: Array = e.b
		if e.has("s") or q[1] - q[4] * 0.5 > 2.2 or q[1] + q[4] * 0.5 < 0.34:
			continue
		fill.call(q[0], q[2], q[3] * 0.5 + MARGIN, q[5] * 0.5 + MARGIN, float(q[6]))
	for e: Dictionary in halls().get(def_id, []):
		match e.k:
			"slot":
				var gun: bool = e.r == "gun"
				fill.call(e.p[0], e.p[2], (0.9 if gun else 0.62) + 0.5, (1.4 if gun else 0.62) + 0.5, float(e.a))
			"assembly":
				for x: float in e.at:
					fill.call(x, e.line, 4.6, 2.1, 0.0)
			"park":
				fill.call(e.p[0], e.p[2], 4.6, 2.1, 0.0)
	return [half, w, h, cells]


## Can a forklift stand here?
static func reachable(def_id: String, p: Vector3) -> bool:
	var m := blocked(def_id)
	var i := int((p.x + m[0].x) / CELL)
	var j := int((p.z + m[0].y) / CELL)
	return i >= 0 and j >= 0 and i < m[1] and j < m[2] and m[3][j * m[1] + i] == 0


static func before(o: Dictionary, reach: float, nose := 1.35) -> Vector3:
	var p: Vector3 = o.p - ahead(o.a) * (reach + nose)
	return Vector3(p.x, FLOOR, p.z)


## The forklifts of a house: short ones that turn on the spot.
static func fork_of(_def_id: String) -> String:
	return "house"


## How far in front of a place the forklift of the house stops, 0 when it cannot get there.
static func nose(def_id: String, o: Dictionary) -> float:
	var reach: float = REACH[fork_of(def_id)]
	for n: float in NOSES:
		if reachable(def_id, before(o, reach, n)):
			return n
	return 0.0


## Which part of the floor a point belongs to. Some plants have two houses with no way between them for forklifts.
static func split(cells: PackedByteArray, w: int) -> PackedInt32Array:
	var z := PackedInt32Array()
	z.resize(cells.size())
	var n := 0
	for start in z.size():
		if z[start] or cells[start]:
			continue
		n += 1
		z[start] = n
		var todo := [start]
		while not todo.is_empty():
			var c: int = todo.pop_back()
			for d: int in [-1, 1, -w, w]:
				var q := c + d
				if q < 0 or q >= z.size() or z[q] or cells[q] or (absi(d) == 1 and q / w != c / w):
					continue
				z[q] = n
				todo.append(q)
	return z
