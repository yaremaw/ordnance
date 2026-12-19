class_name Rails
extends RefCounted
## The tracks at the station. Geo.rail_z() is the old bed of the line; where a station stands the loading road keeps it, and
## the main line swings north around it. From the station outwards: loading road, main line, stabling road with a buffer
## stop at its western end. x runs along the line, a route is measured in metres from its western end (s).

const EDGE := 3.0            ## from the back edge of a building to the middle of the loading road
const GAP := 5.3             ## between the middles of two tracks
const GAUGE := 0.795         ## from the middle of a track to the middle of a rail head
const TOP := 0.55            ## height of the rail heads above the ground on the main line
const LOW := 0.30            ## and beside the buildings, where forklifts reach into the wagons
const FOOT := 0.18           ## height of a rail
const THROAT := 70.0         ## length of a turnout with its curve
const SWING := 120.0         ## the main line needs so much to move aside
const HALF := 66.0           ## the loading road is straight so far on both sides of the station
const BEND := 130.0          ## and comes back to the old bed over this length
const FRONT := 98.0          ## it goes on at least so far east of the middle of the station
const BACK := 80.0           ##   and so far west of it
const HELPERS := ["rail_warehouse", "rail_crane", "loco_shed"]
const AT_TRACK := ["rail_station", "rail_warehouse", "rail_crane", "loco_shed"]
const NEAR := 220.0          ## so far from the station a helper may stand
## Metres over the couplers.
const LENGTH := {"loco": 16.96, "flat": 14.62, "box": 14.72, "gondola": 13.92, "tankcar": 12.02}

var open := false            ## is there a station
var sx := 0.0                ## its middle
var west := 0.0              ## points of the first and last turnout
var east := 0.0
var home := 0.0              ## x of the signal at which trains wait
var shed := {}               ## place of the engine shed: {pos, yaw}
var _table := []             ## z of the three tracks along the yard, every 2 m
var _from := 0.0             ## where that begins
var _routes := []            ## two of {x, z, top, s}: along the main line, over the loading road


static var _at := NAN         ## x of the station, for buildings that are placed beside it


static var _line := Vector3(NAN, 0, 0)   ## the straight at a station: x of the station, z there, slope


static func _straight(station: float) -> Vector3:
	if _line.x != station:
		var mid := 0.0
		var up := 0.0
		var sum := 0.0
		for i in range(-6, 7):
			mid += Geo.rail_z(station + i * 10.0) / 13.0
		for i in range(-6, 7):
			up += i * 10.0 * (Geo.rail_z(station + i * 10.0) - mid)
			sum += i * i * 100.0
		_line = Vector3(station, mid, up / sum)
	return _line


static func _soft(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


## The loading road as if it had no ends. Along the station it is straight, the old bed winds.
static func road_z(x: float, station: float) -> float:
	var z := Geo.rail_z(x)
	if absf(x - station) >= HALF + BEND:
		return z
	var l := _straight(station)
	return lerpf(z, l.y + (x - station) * l.z, 1.0 - _soft(HALF, HALF + BEND, absf(x - station)))


## Position and yaw of the station or a helper with its back to the loading road.
static func beside(x: float, half: Vector2, helper := false) -> Array:
	var st := _at if helper and not is_nan(_at) else x
	var p := Vector2(x, road_z(x, st))
	var d := Vector2(half.x * 2.0, road_z(x + half.x, st) - road_z(x - half.x, st)).normalized()
	var n := Vector2(-d.y, d.x)
	var most := 0.0
	for i in 21:
		var r := x + (i / 10.0 - 1.0) * half.x * d.x
		most = maxf(most, (Vector2(r, road_z(r, st)) - p).dot(n))
	return [p + n * (half.y + EDGE + most), -d.angle()]


## Lays the tracks for a station and its helpers: {def_id, pos, yaw, half}.
func lay(station: Vector2, others: Array) -> void:
	open = true
	sx = station.x
	_at = sx
	var l := sx - BACK
	var r := sx + FRONT
	shed = {}
	for o: Dictionary in others:
		l = minf(l, o.pos.x - o.half.x - (24.0 if o.def_id == "loco_shed" else 8.0))
		r = maxf(r, o.pos.x + o.half.x + 8.0)
		if o.def_id == "loco_shed":
			shed = {"pos": o.pos, "yaw": o.yaw, "half": o.half}
	west = l - THROAT
	east = r + THROAT
	home = west - 40.0
	_table = []
	_from = west - SWING - 20.0
	for k in 3:
		var zs := PackedFloat64Array()
		for i in int((east + SWING + 20.0 - _from) / 2.0) + 2:
			zs.append(_find(k, _from + i * 2.0))
		_table.append(zs)
	_routes = [_route(0), _route(1)]


## No station yet, or none any more: one track on the old bed.
func main_z(x: float) -> float:
	var z := Geo.rail_z(x)
	if not open or x < west - SWING - 12.0 or x > east + SWING + 12.0:
		return z
	var aside := smoothstep(west - SWING - 10.0, west - 10.0, x) - smoothstep(east + 10.0, east + SWING + 10.0, x)
	return lerpf(z, load_z(x) - _gap(x), aside)


static func _gap(x: float) -> float:
	return GAP / Geo.rail_dir(x).x


func load_z(x: float) -> float:
	return road_z(x, sx)


## z of a track: 0 main line, 1 loading road, 2 stabling road. Where a track has come together with the main line it is that.
func track_z(k: int, x: float) -> float:
	var u := (x - _from) * 0.5
	if not open or u < 0.0 or u >= _table[k].size() - 1:
		return Geo.rail_z(x)
	var i := int(u)
	return lerpf(_table[k][i], _table[k][i + 1], u - i)


func _find(k: int, x: float) -> float:
	var z := main_z(x)
	match k:
		1:
			return lerpf(z, load_z(x), _apart(x, west, east))
		2:
			return z - _gap(x) * _apart(x, west - 1000.0, stable_east())
	return z


static func _apart(x: float, a: float, b: float) -> float:
	return smoothstep(0.0, THROAT, x - a) * smoothstep(0.0, THROAT, b - x)


func stable_west() -> float:
	return sx - BACK + 10.0


func stable_east() -> float:
	return sx + FRONT + 20.0


func top(k: int, x: float) -> float:
	if not open or k != 1:
		return TOP
	return lerpf(TOP, LOW, smoothstep(west + 24.0, west + THROAT, x) * (1.0 - smoothstep(east - THROAT, east - 24.0, x)))


## From where to where a track is there.
func reach(k: int) -> Vector2:
	match k:
		1:
			return Vector2(west, east)
		2:
			return Vector2(stable_west(), stable_east())
	return Vector2(-Geo.RAIL_END, Geo.RAIL_END)


## The track into the engine shed: [[x, z, height of the rail heads]], from the loading road on.
func spur() -> Array:
	var out := []
	if shed.is_empty():
		return out
	var at := Transform2D(-float(shed.yaw), shed.pos)
	var back := at.affine_inverse()
	for i in 49:
		var u := -64.0 + i * 2.0
		var w := at * Vector2(u, -shed.half.y - EDGE)
		var z := (back * Vector2(w.x, track_z(1, w.x))).y
		var p := at * Vector2(u, lerpf(z, -5.4, smoothstep(-62.0, -10.0, u)))
		out.append([p.x, p.y, lerpf(top(1, p.x), 0.33, smoothstep(-60.0, -20.0, u))])
	return out


func _route(k: int) -> Dictionary:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	var ts := PackedFloat64Array()
	var ss := PackedFloat64Array()
	var x := -Geo.RAIL_END
	var s := 0.0
	while x <= Geo.RAIL_END:
		var z := track_z(k, x)
		if not xs.is_empty():
			s += Vector2(x, z).distance_to(Vector2(xs[-1], zs[-1]))
		xs.append(x)
		zs.append(z)
		ts.append(top(k, x))
		ss.append(s)
		x += 4.0 if absf(x - Geo.LAND.get_center().x) < Geo.LAND.size.x * 0.5 + 700.0 else 14.0
	return {"x": xs, "z": zs, "top": ts, "s": ss}


## Where a route is after s metres: x, height of the rail heads, z.
func at(route: int, s: float) -> Vector3:
	var r: Dictionary = _routes[route]
	var ss: PackedFloat64Array = r.s
	var i := clampi(ss.bsearch(s, false) - 1, 0, ss.size() - 2)
	var f := (s - ss[i]) / (ss[i + 1] - ss[i])
	return Vector3(lerpf(r.x[i], r.x[i + 1], f), lerpf(r.top[i], r.top[i + 1], f), lerpf(r.z[i], r.z[i + 1], f))


func s_of(route: int, x: float) -> float:
	var r: Dictionary = _routes[route]
	var xs: PackedFloat64Array = r.x
	var i := clampi(xs.bsearch(x, false) - 1, 0, xs.size() - 2)
	return lerpf(r.s[i], r.s[i + 1], (x - xs[i]) / (xs[i + 1] - xs[i]))


func length(route: int) -> float:
	return _routes[route].s[-1]
