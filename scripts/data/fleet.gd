class_name Fleet
extends RefCounted
## The vehicles that carry goods inside the plant, what they can take, and how big the loads are.
## Lengths in metres. A vehicle is placed by its fixed axle: that point follows the lane, the rest swings around it.

## front, rear: reach of the body from the fixed axle. axle: distance to the steered axle (minus = behind).
## dock: the fixed axle to the wall when the forks are under a load. clear: the same when the forks are free of it.
## style: how it uses a bay. nose = drives in with the forks ahead, tail = backs in, through = drives past the wall.
## slot: width of a bay. turn: tightest radius of the fixed axle. rough: share of the speed
## that is left on gravel. load: how much it wears a road. tracks: wears it as Defs.ROADS "tracks" says.
const TYPES := {
	"electric": {"name": "Electric forklift", "short": "Electric", "cost": 4000, "run": 25, "style": "nose", "pallets": 1, "heavy": false, "gun": false,
		"speed": 5.2, "rough": 0.5, "load": 0.3, "accel": 1.4, "width": 1.2, "front": 1.62, "rear": 1.75, "axle": -1.35, "turn": 2.2, "dock": 1.95, "clear": 3.25, "slot": 3.2, "lift": 0.6,
		"desc": "2.5 t. One pallet of light goods. Quick and cheap on short runs."},
	"diesel": {"name": "Diesel forklift", "short": "Diesel", "cost": 9000, "run": 60, "style": "nose", "pallets": 2, "heavy": true, "gun": false,
		"speed": 6.8, "rough": 0.65, "load": 0.6, "accel": 1.4, "width": 1.6, "front": 1.85, "rear": 2.7, "axle": -2.1, "turn": 3.2, "dock": 2.15, "clear": 3.6, "slot": 4.0, "lift": 0.6,
		"desc": "5 t. Two pallets at once, also castings and engines."},
	"telehandler": {"name": "Telehandler", "short": "Telehandler", "cost": 20000, "run": 130, "style": "nose", "pallets": 3, "heavy": true, "gun": false,
		"speed": 9.0, "rough": 0.9, "load": 0.8, "accel": 1.4, "width": 2.3, "front": 3.55, "rear": 2.35, "axle": -1.4, "turn": 4.0, "dock": 3.85, "clear": 5.3, "slot": 5.0, "lift": 0.6,
		"desc": "4 t on a long boom. Fast over longer ways, stacks three pallets high."},
	"heavy": {"name": "Heavy forklift", "short": "Heavy", "cost": 45000, "run": 210, "style": "nose", "pallets": 4, "heavy": true, "gun": false,
		"speed": 6.6, "rough": 0.6, "load": 1.6, "accel": 1.0, "width": 2.5, "front": 3.0, "rear": 4.1, "axle": -3.2, "turn": 4.8, "dock": 3.3, "clear": 5.9, "slot": 5.2, "lift": 0.6,
		"desc": "16 t. Four pallets of castings or engines at once."},
	"tugger": {"name": "Tugger train", "short": "Tugger", "cost": 18000, "run": 60, "style": "through", "pallets": 4, "heavy": false, "gun": false,
		"speed": 6.4, "rough": 0.5, "load": 0.5, "accel": 1.0, "width": 1.3, "front": 1.75, "rear": 0.75, "axle": 1.15, "turn": 3.2, "dock": 2.75, "clear": 2.75, "slot": 17.4, "lift": 0.0,
		"trailers": 2, "hitch": 0.62, "bar": 2.2, "tail": 1.25, "trailer": 1.4,
		"desc": "Tow tractor with two long trailers. Steady supply of light goods over long ways."},
	"truck": {"name": "Flatbed truck", "short": "Truck", "cost": 85000, "run": 260, "style": "tail", "pallets": 8, "heavy": true, "gun": true,
		"speed": 11.0, "rough": 0.7, "load": 1.6, "accel": 1.2, "width": 2.5, "front": 5.6, "rear": 2.15, "axle": 4.3, "turn": 5.6, "dock": 2.75, "clear": 2.75, "slot": 13.5, "lift": 0.0,
		"desc": "12 t over any distance. A mobile crane at each end loads it, guns too."},
}
const ORDER := ["electric", "diesel", "telehandler", "heavy", "tugger", "truck"]

## Vehicles that are not bought for a connection: road trucks of the depot, and armour on its own tracks.
const OTHERS := {
	"lorry": {"name": "Lorry", "style": "tail", "speed": 16.0, "rough": 0.8, "load": 1.6, "accel": 1.9, "width": 2.5, "front": 6.3, "rear": 2.1, "axle": 5.2, "turn": 6.0, "dock": 2.25, "clear": 2.25, "slot": 3.9},
	"armour": {"name": "Armoured vehicle", "style": "tail", "speed": 7.0, "tracks": true, "rough": 0.65, "load": 1.0, "accel": 0.8, "width": 3.2, "front": 4.2, "rear": 4.0, "axle": 0.0, "turn": 5.0, "dock": -4.0, "clear": -4.0, "slot": 5.0},
}

## Units that make one pallet. heavy: needs a machine that lifts more than 2.5 t. gun: goes as one piece.
const LOADS := {
	"steel": {"n": 64}, "chemicals": {"n": 52}, "electronics": {"n": 22}, "parts": {"n": 42}, "explosives": {"n": 42},
	"castings": {"n": 22, "heavy": true}, "engine": {"n": 5, "heavy": true},
	"rifle": {"n": 26}, "ammo": {"n": 48}, "grenade": {"n": 26}, "shell": {"n": 22}, "howitzer": {"n": 1, "gun": true},
}
const SELL := 0.5          ## share of the price that comes back
const MOST := 6            ## vehicles on one connection


static func spec(type: String) -> Dictionary:
	return TYPES[type] if TYPES.has(type) else OTHERS[type]


## Share of its speed that a vehicle reaches on a road.
static func pace(type: String, road: String) -> float:
	var s := spec(type)
	if road == "gravel":
		return s.rough
	if s.has("tracks"):
		return 1.0 if road == "slabs" else 0.8
	return 0.88 if road == "slabs" else 1.0


## Repairs for one metre that a vehicle drives on a road.
static func wear(type: String, road: String) -> float:
	var s := spec(type)
	return float(Defs.ROADS[road]["tracks" if s.has("tracks") else "wheels"]) * float(s.load)


## Units of a good in one full pallet.
static func pallet(key: String) -> int:
	return int(LOADS.get(Defs.base_of(key), {"n": 1}).n)


## Drives to the station by itself.
static func self_driving(key: String) -> bool:
	return Defs.base_of(key) in ["apc", "ifv", "tank", "spg"]


static func can_carry(type: String, key: String) -> bool:
	var l: Dictionary = LOADS.get(Defs.base_of(key), {})
	if l.is_empty():
		return false
	var t: Dictionary = TYPES[type]
	return (not l.get("gun", false) or t.gun) and (not l.get("heavy", false) or t.heavy)


static func is_gun(key: String) -> bool:
	return LOADS.get(Defs.base_of(key), {}).get("gun", false)


## How many pallets fit on one trip. A gun fills the truck.
static func places(type: String, key: String) -> int:
	if LOADS.get(Defs.base_of(key), {}).get("gun", false):
		return 1
	return int(TYPES[type].pallets)


## Circles that cover a body, as offsets along its axis from the fixed axle, and their radius.
static func discs(front: float, rear: float, width: float) -> Array:
	var l := front + rear
	var n := maxi(1, ceili(l / (width * 0.6 if width < 2.0 else (1.3 if width < 3.0 else 0.95))))   # wide ones pass each other closely
	var half := l / n * 0.5
	var out := PackedFloat32Array()
	for i in n:
		out.append(-rear + half * (2 * i + 1))
	return [out, sqrt(width * width * 0.25 + half * half)]
