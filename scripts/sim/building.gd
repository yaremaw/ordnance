class_name Building
extends RefCounted
## State of one placed building. Behaviour is in Sim.

const SAVED := ["id", "def_id", "pos", "yaw", "stock", "recipe", "spec", "progress", "active", "retool", "level",
	"priority", "crew_xp", "condition", "auto_service", "pace", "heat", "import_kind", "boost", "sell", "trucks",
	"wait", "cooldown", "working", "section", "line", "rollout", "refits"]

var id := 0
var def_id := ""
var pos := Vector2.ZERO   ## centre on the ground, metres (x, z)
var yaw := 0.0            ## radians, 0 = front to the south
var stock := {}          ## key -> int
var inbound := {}        ## key -> int, on the way here
var recipe := ""
var spec := ""
var progress := 0.0      ## 0..1 of the current job
var working := false     ## inputs already consumed
var active := true
var retool := 0.0
var level := 1
var priority := 1        ## 0 low, 1 normal, 2 high
var staffed := 0         ## workers present now
var crew_xp := 0.0
var condition := 100.0
var auto_service := true
var pace := 1
var heat := 0.0          ## foundry furnace 0..1
var import_kind := "steel"
var boost := false
var sell := false        ## dispatch buildings: also sell goods nobody ordered
var trucks := []         ## [{state, t, cargo}]
var wait := 0.0
var cooldown := 0.0
var line := []           ## assembly halls: what stands at each station, "" = nothing, see Assembly
var rollout := []        ## finished vehicles on the grounds, the first one is the furthest: [{key, s, v, row}]
var refits := []         ## modernisations it has, see Defs.REFITS
var section := 0         ## part of the plant, see Sections
# derived every tick
var power := 0.0         ## 0..1 satisfaction
var net := -1
var speed := 0.0
var status := "ok"
var road_link := false
var highway_path := PackedVector2Array()

var def: Dictionary:
	get:
		return Defs.BUILDINGS[def_id]


## What it does, whatever its size: "warehouse" for a shed and for a big store. See Defs.BUILDINGS "role".
var role: String:
	get:
		return def.get("role", def_id)


## The recipe it works by now. Small workshops may have one of their own.
var rec: Dictionary:
	get:
		return Defs.recipe(def, recipe)


## Half of the footprint, along the building's own axes.
var half: Vector2:
	get:
		return (def.size as Vector2) * 0.5


func center() -> Vector3:
	return Vector3(pos.x, 0, pos.y)


func to_local(p: Vector2) -> Vector2:
	return (p - pos).rotated(yaw)


func to_world(p: Vector2) -> Vector2:
	return pos + p.rotated(-yaw)


func at(x: float, z: float, y := 0.0) -> Vector3:
	var p := to_world(Vector2(x, z))
	return Vector3(p.x, y, p.y)


func poly(grow := 0.0) -> PackedVector2Array:
	return corners(pos, half + Vector2.ONE * grow, yaw)


## Distance from a point to the footprint, 0 inside.
func distance(p: Vector2) -> float:
	var l := to_local(p).abs() - half
	return Vector2(maxf(l.x, 0.0), maxf(l.y, 0.0)).length()


## The point of the footprint outline closest to p.
func edge(p: Vector2) -> Vector2:
	var l := to_local(p)
	if absf(l.x) < half.x and absf(l.y) < half.y:
		if half.x - absf(l.x) < half.y - absf(l.y):
			l.x = half.x * signf(l.x)
		else:
			l.y = half.y * signf(l.y)
	return to_world(l.clamp(-half, half))


## True when the segment passes over the footprint.
func crosses(a: Vector2, b: Vector2, grow := 0.0) -> bool:
	var p := to_local(a)
	var d := to_local(b) - p
	var h := half + Vector2.ONE * grow
	var t0 := 0.0
	var t1 := 1.0
	for i in 2:
		if absf(d[i]) < 0.0001:
			if absf(p[i]) > h[i]:
				return false
			continue
		var u := (-h[i] - p[i]) / d[i]
		var v := (h[i] - p[i]) / d[i]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return t0 < t1


static func corners(c: Vector2, h: Vector2, angle: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(c + (h * k).rotated(-angle))
	return out


## Do two turned rectangles overlap?
static func overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for q: PackedVector2Array in [a, b]:
		for i in 2:
			var n := (q[i + 1] - q[i]).orthogonal()
			var a0 := INF
			var a1 := -INF
			var b0 := INF
			var b1 := -INF
			for k in 4:
				a0 = minf(a0, n.dot(a[k]))
				a1 = maxf(a1, n.dot(a[k]))
				b0 = minf(b0, n.dot(b[k]))
				b1 = maxf(b1, n.dot(b[k]))
			if a1 <= b0 or b1 <= a0:
				return false
	return true


func slots() -> int:
	return int(def.workers)


func power_need() -> float:
	return float(def.power) * (1.0 + 0.3 * (level - 1))


func stars() -> int:
	return 3 if crew_xp > 700.0 else (2 if crew_xp > 300.0 else (1 if crew_xp > 100.0 else 0))


func count(key: String) -> int:
	return int(stock.get(key, 0))


func total() -> int:
	var n := 0
	for k: String in stock:
		n += int(stock[k])
	return n


func add(key: String, n: int) -> void:
	var v := count(key) + n
	if v <= 0:
		stock.erase(key)
	else:
		stock[key] = v


func product_key() -> String:
	return Defs.make_key(recipe, spec) if Defs.PRODUCTS.has(recipe) else recipe


func to_dict() -> Dictionary:
	var d := {}
	for k: String in SAVED:
		d[k] = get(k)
	return d


static func from_dict(d: Dictionary) -> Building:
	var b := Building.new()
	for k: String in SAVED:
		if d.has(k):
			b.set(k, d[k])
	return b
