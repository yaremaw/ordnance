class_name Leg
extends RefCounted
## One trip of a vehicle from bay to bay as a ready line: where its fixed axle is, where it points, how fast it may
## go, and where it must not stop. Vehicles only ever move along such lines, so a wheel never slides sideways.

const STEP := 0.5
const LANE := 1.75               ## middle of a lane to the middle of the road
const HIGHWAY_LANE := 1.75       ## the same on the forest road
const SIDE_PULL := 1.5           ## sideways acceleration a driver accepts, m/s²
const BRAKE := 1.3

var type := ""
var pos := PackedVector2Array()
var yaw := PackedFloat32Array()      ## heading of the body, as an angle of (x, z)
var bend := PackedFloat32Array()     ## curvature of the line, positive to the right
var gear := PackedInt32Array()       ## 1 forwards, -1 in reverse
var vmax := PackedFloat32Array()
const STREET := 22.0
var keep := PackedByteArray()        ## 1 = keep clear: junctions, the mouths of bays, tight bends
var lane := PackedInt32Array()       ## road * 2 + direction, -1 away from roads
var trail := []                      ## per trailer: PackedVector3Array of x, z, heading
var length := 0.0
var guarded := false

var _metres := {}                    ## road -> metres on it
var _discs := {}                     ## sample -> circles
var _cells := {}                     ## sample -> [circle, cell, circle, cell, ...]
var _axis := PackedFloat32Array()    ## circles of the body along its axis
var _tail_axis := PackedFloat32Array()
var radius := 0.0
var tail_radius := 0.0


func count() -> int:
	return pos.size()


## Position, heading of the body at a distance: Vector3(x, z, heading).
func pose(s: float) -> Vector3:
	var f := clampf(s / STEP, 0.0, pos.size() - 1.001)
	var i := int(f)
	var p := pos[i].lerp(pos[i + 1], f - i)
	return Vector3(p.x, p.y, lerp_angle(yaw[i], yaw[i + 1], f - i))


func trailer(k: int, s: float) -> Vector3:
	var f := clampf(s / STEP, 0.0, pos.size() - 1.001)
	var i := int(f)
	var a: Vector3 = trail[k][i]
	var b: Vector3 = trail[k][i + 1]
	return Vector3(lerpf(a.x, b.x, f - i), lerpf(a.y, b.y, f - i), lerp_angle(a.z, b.z, f - i))


func at(list: PackedFloat32Array, s: float) -> float:
	var f := clampf(s / STEP, 0.0, list.size() - 1.001)
	var i := int(f)
	return lerpf(list[i], list[i + 1], f - i)


## How far it goes on each road: {id: metres}.
func metres() -> Dictionary:
	if _metres.is_empty():
		for on in lane:
			if on > 1:
				_metres[on >> 1] = float(_metres.get(on >> 1, 0.0)) + STEP
	return _metres


func index(s: float) -> int:
	return clampi(int(s / STEP), 0, pos.size() - 1)


## Circles that cover the whole vehicle with its trailers at a sample: x, z, radius.
func discs(i: int) -> PackedVector3Array:
	if not _discs.has(i):
		var out := PackedVector3Array()
		var d := Vector2.from_angle(yaw[i])
		for a in _axis:
			var p := pos[i] + d * a
			out.append(Vector3(p.x, p.y, radius))
		for t: PackedVector3Array in trail:
			d = Vector2.from_angle(t[i].z)
			for a in _tail_axis:
				out.append(Vector3(t[i].x + d.x * a, t[i].y + d.y * a, tail_radius))
		_discs[i] = out
	return _discs[i]


const CELL := 3.0

## The squares of the ground every circle touches, for Traffic.
func cells(i: int) -> PackedInt32Array:
	if not _cells.has(i):
		var out := PackedInt32Array()
		var list := discs(i)
		for k in list.size():
			var q := list[k]
			for y in range(floori((q.y - q.z) / CELL), floori((q.y + q.z) / CELL) + 1):
				for x in range(floori((q.x - q.z) / CELL), floori((q.x + q.z) / CELL) + 1):
					out.append(k)
					out.append((y + 512) * 2048 + x + 512)
		_cells[i] = out
	return _cells[i]


# ================================================================ building ==
## parts: [{line: PackedVector2Array, gear, lane (or -1), top (speed limit)}]
static func make(kind: String, parts: Array) -> Leg:
	var l := Leg.new()
	l.type = kind
	var spec := Fleet.spec(kind)
	var own := Fleet.discs(spec.front, spec.rear, spec.width + 0.1)
	l._axis = own[0]
	l.radius = own[1]
	var s := 0.0       # where the part begins
	var next := 0.0    # where the next sample lies
	for p: Dictionary in parts:
		var line: PackedVector2Array = p.line
		var g := int(p.get("gear", 1))
		var top := float(p.get("top", 99.0))
		var on := int(p.get("lane", -1))
		for i in line.size() - 1:
			var d := line[i].distance_to(line[i + 1])
			while next < s + d - 0.0001:
				l._put(line[i].lerp(line[i + 1], (next - s) / d), g, top, on)
				next += STEP
			s += d
	var last: Dictionary = parts[-1]
	l._put(last.line[-1], int(last.get("gear", 1)), float(last.get("top", 99.0)), int(last.get("lane", -1)))
	if l.pos.size() > 2 and l.pos[-1].distance_to(l.pos[-2]) < 0.02:
		l._drop(l.pos.size() - 2)
	l.length = (l.pos.size() - 1) * STEP
	l._headings()
	l._turns()
	l._speeds(spec)
	if spec.has("trailers"):
		l._tow(spec)
	return l


func _put(p: Vector2, g: int, top: float, on: int) -> void:
	pos.append(p)
	gear.append(g)
	vmax.append(top)
	lane.append(on)


func _drop(i: int) -> void:
	pos.remove_at(i)
	gear.remove_at(i)
	vmax.remove_at(i)
	lane.remove_at(i)


## The body points along the line, backwards when it reverses.
func _headings() -> void:
	var n := pos.size()
	yaw.resize(n)
	for i in n:
		var a := i - 1 if i > 0 and gear[i - 1] == gear[i] else i
		var b := i + 1 if i < n - 1 and gear[i + 1] == gear[i] else i
		if a == b:
			b = mini(i + 1, n - 1)
		yaw[i] = ((pos[b] - pos[a]) * gear[i]).angle()


func _turns() -> void:
	var n := pos.size()
	bend.resize(n)
	for i in n:
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, n - 1)
		var run := pos[a].distance_to(pos[b])
		bend[i] = angle_difference(yaw[a], yaw[b]) / maxf(run, 0.2) if gear[a] == gear[b] else 0.0
	var soft := bend.duplicate()   # nobody jerks the wheel
	for pass_ in 2:
		for i in range(1, n - 1):
			if gear[i - 1] == gear[i + 1]:
				soft[i] = (bend[i - 1] + bend[i] * 2.0 + bend[i + 1]) * 0.25
		bend = soft.duplicate()
	keep.resize(n)


func _speeds(spec: Dictionary) -> void:
	var n := pos.size()
	for i in n:
		var v := minf(vmax[i], float(spec.speed) * (1.9 if lane[i] == 0 or lane[i] == 1 else 1.0))
		v = minf(v, sqrt(SIDE_PULL / maxf(absf(bend[i]), 0.004)))
		if gear[i] < 0:
			v = minf(v, 1.7)
		vmax[i] = maxf(v, 0.5)
	for i in range(n - 2, -1, -1):
		vmax[i] = minf(vmax[i], sqrt(vmax[i + 1] * vmax[i + 1] + 2.0 * BRAKE * STEP))


## Every trailer is pulled by the one before it, its own wheels only roll.
func _tow(spec: Dictionary) -> void:
	var own := Fleet.discs(spec.trailer, spec.trailer, spec.width + 0.1)
	_tail_axis = own[0]
	tail_radius = own[1]
	for k in int(spec.trailers):
		trail.append(PackedVector3Array())
	var head := []
	var d := Vector2.from_angle(yaw[0])
	var hook := pos[0] - d * float(spec.hitch)
	for k in int(spec.trailers):
		var p := hook - d * float(spec.bar)
		head.append(p)
		hook = p - d * float(spec.tail)
	for i in pos.size():
		var from := pos[maxi(i - 1, 0)]
		var a0 := yaw[maxi(i - 1, 0)]
		for sub in 4:
			var w := (sub + 1) * 0.25
			hook = from.lerp(pos[i], w) - Vector2.from_angle(lerp_angle(a0, yaw[i], w)) * float(spec.hitch)
			for k in head.size():
				var dir := (hook - head[k] as Vector2).normalized()
				head[k] = hook - dir * float(spec.bar)
				if sub == 3:
					trail[k].append(Vector3(head[k].x, head[k].y, dir.angle()))
				hook = head[k] - dir * float(spec.tail)


## Marks where this vehicle must not stand. spots: [middle, radius].
func guard(spots: Array) -> void:
	guarded = true
	var box := Geo.bounds(pos, 14.0)
	var near := spots.filter(func(z: Array) -> bool: return box.has_point(z[0]))
	var long := 0.0
	for a in _axis:
		long = maxf(long, absf(a))
	var w := float(Fleet.spec(type).width)
	var tight := 1.0 / 30.0 if w > 3.0 else (1.0 / 15.0 if w > 2.0 or not trail.is_empty() else 1.0)
	# in a bend to the right the front swings over the middle of the road, where the others come towards it
	var swing := 2.0 * maxf(LANE * 2.0 - radius - 1.5, 0.05) / (long * long) if w > 2.0 else 1.0
	var n := pos.size()
	for i in n:
		keep[i] = 1 if lane[i] < 0 or gear[i] < 0 or absf(bend[i]) > tight or bend[i] > swing else 0
	var mouths := PackedByteArray()   # places that are only before somebody's yard
	mouths.resize(n)
	for z: Array in near:
		var at: Vector2 = z[0]
		var r2: float = z[1] * z[1]
		var reach := float(z[1]) + long + (0.1 if trail.is_empty() else 14.0)
		var i := 0
		while i < n:
			var far := pos[i].distance_to(at) - reach
			if far > 0.0:   # it cannot be nearer before so many samples
				i += maxi(1, int(far / STEP))
				continue
			if keep[i] == 0:
				for q in discs(i):
					if Vector2(q.x, q.y).distance_squared_to(at) < r2:
						keep[i] = 1
						mouths[i] = 1 if z.size() > 2 else 0
						break
			elif z.size() < 3 and mouths[i]:
				for q in discs(i):
					if Vector2(q.x, q.y).distance_squared_to(at) < r2:
						mouths[i] = 0
						break
			i += 1
	# along a street with one yard beside the other they stop in front of them now and then, or only one could be on it
	var since := 0
	for i in n:
		since = 0 if keep[i] == 0 else since + 1
		if mouths[i] and since * STEP > STREET:
			keep[i] = 0
			since = 0


# ================================================================ geometry ==
## A line made longer at both ends, straight on.
static func stretch(l: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := l.duplicate()
	out.insert(0, l[0] - Way.dir(l, 0.6) * by)
	out.append(l[-1] + Way.dir(l, INF) * by)
	return out
