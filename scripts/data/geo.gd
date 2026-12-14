class_name Geo
extends RefCounted
## Shape of the land, in metres. The coast, the highway and the railway are smooth curves
## shared by the rules, the terrain mesh, the shaders and the physics.

const HX := 300.0          ## half size of the land you can build on
const HZ := 220.0
const WATER := -1.0        ## sea level
const ROAD_W := 3.6        ## half width of a road
const HIGHWAY_W := 5.4
const RAIL_W := 3.4

static var _noise: FastNoiseLite


static func v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# ================================================================== curves ==
## Where the land ends at a given z.
static func coast_x(z: float) -> float:
	var x := 205.0 + 27.0 * sin(z * 0.0112 + 0.9) + 13.0 * sin(z * 0.0263 + 2.3) + 5.0 * sin(z * 0.067 + 0.4) + 1.8 * sin(z * 0.163)
	x += 190.0 * exp(-pow((z + 470.0) / 120.0, 2.0)) - 120.0 * exp(-pow((z - 430.0) / 130.0, 2.0))
	return x + 320.0 * exp(-pow((z - 820.0) / 190.0, 2.0)) - 60.0 * exp(-pow((z + 820.0) / 160.0, 2.0))


## Distance to the water line, positive on land.
static func shore(p: Vector2) -> float:
	var c := coast_x(p.y)
	var s := (coast_x(p.y + 4.0) - coast_x(p.y - 4.0)) / 8.0
	return (c - p.x) / sqrt(1.0 + s * s)


## Direction out to sea at a given z.
static func seaward(z: float) -> Vector2:
	return Vector2(1.0, -(coast_x(z + 8.0) - coast_x(z - 8.0)) / 16.0).normalized()


static func road_x(z: float) -> float:
	var out := maxf(0.0, absf(z) - 260.0)
	return -246.0 + 19.0 * sin(z * 0.0094 + 0.5) + 7.0 * sin(z * 0.021 + 1.7) - 0.00042 * out * out + 60.0 * sin(out * 0.0052)


static func rail_z(x: float) -> float:
	var side := smoothstep(70.0, 260.0, absf(x + 10.0))
	return -184.0 + 0.055 * x + side * (24.0 * sin(x * 0.0085 + 0.7) - 14.0)


static func rail_end() -> float:
	return coast_x(rail_z(190.0)) - 15.0


static func road_distance(p: Vector2) -> float:
	var s := (road_x(p.y + 2.0) - road_x(p.y - 2.0)) / 4.0
	return absf(p.x - road_x(p.y)) / sqrt(1.0 + s * s)


static func rail_distance(p: Vector2) -> float:
	var s := (rail_z(p.x + 2.0) - rail_z(p.x - 2.0)) / 4.0
	var d := absf(p.y - rail_z(p.x)) / sqrt(1.0 + s * s)
	var past := p.x - rail_end()
	return d if past <= 0.0 else sqrt(d * d + past * past)


static func rail_dir(x: float) -> Vector2:
	return Vector2(4.0, rail_z(x + 2.0) - rail_z(x - 2.0)).normalized()


static func inside(p: Vector2, margin := 0.0) -> bool:
	return absf(p.x) <= HX - margin and absf(p.y) <= HZ - margin


static func is_water(p: Vector2) -> bool:
	return shore(p) < 7.0


# ================================================================= terrain ==
static func noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7
		_noise.frequency = 0.0042
		_noise.fractal_octaves = 4
	return _noise


## Level ground on the building land, dunes at the beach, hills and a mountain range behind.
static func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var s := shore(p)
	var n := noise()
	if s < 9.0:
		var deep := smoothstep(9.0, -22.0, s)
		return -7.0 * deep * deep - 0.25 * smoothstep(9.0, 4.0, s)
	var d := maxf(maxf(-HX - x, 0.0), maxf(absf(z) - HZ, 0.0))
	d = maxf(d, x - HX)
	if d <= 0.0:
		return 0.0
	var near_road := smoothstep(9.0, 90.0, road_distance(p))
	var near_rail := smoothstep(8.0, 80.0, rail_distance(p))
	var flat := minf(near_road, near_rail) * smoothstep(9.0, 130.0, s)
	var h := 3.2 * (n.get_noise_2d(x * 5.0, z * 5.0) * 0.5 + 0.5) * smoothstep(2.0, 50.0, d)
	h += maxf(0.0, n.get_noise_2d(x, z) * 0.6 + 0.4) * 95.0 * smoothstep(60.0, 560.0, d)
	# ridges to the west and north close the view
	var far := smoothstep(420.0, 1250.0, d)
	h += far * (170.0 + 190.0 * (1.0 - absf(n.get_noise_2d(x * 0.45 + 300.0, z * 0.45)) * 1.9))
	return h * lerpf(flat, 1.0, far * 0.4)


# ================================================================= helpers ==
static func length(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


static func length3(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


## Points at equal steps along a polyline.
static func resample(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var total := length(pts)
	var n := maxi(1, roundi(total / step))
	var out := PackedVector2Array()
	var seg := 0
	var acc := 0.0
	for i in n + 1:
		var s := total * i / n
		while seg < pts.size() - 2 and s > acc + pts[seg].distance_to(pts[seg + 1]):
			acc += pts[seg].distance_to(pts[seg + 1])
			seg += 1
		var l := pts[seg].distance_to(pts[seg + 1])
		out.append(pts[seg].lerp(pts[seg + 1], clampf((s - acc) / maxf(l, 0.001), 0.0, 1.0)))
	return out


static func distance_to_line(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])))
	return sqrt(best)


static func closest_on_line(p: Vector2, pts: PackedVector2Array) -> Vector2:
	var best := INF
	var at := p
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		if p.distance_squared_to(q) < best:
			best = p.distance_squared_to(q)
			at = q
	return at


static func bounds(pts: PackedVector2Array, grow := 0.0) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r.grow(grow)


static func area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(a) * 0.5


## A circular arc that leaves a with the direction dir and ends at b. Straight when dir is zero.
static func arc(a: Vector2, dir: Vector2, b: Vector2, step := 3.0) -> PackedVector2Array:
	var d := b - a
	if d.length() < 0.1:
		return PackedVector2Array([a, a + Vector2(0.05, 0)])
	var n := maxi(2, ceili(d.length() / step))
	var out := PackedVector2Array()
	var side := dir.cross(d)
	if dir == Vector2.ZERO or absf(side) < 0.02 * d.length():
		for i in n + 1:
			out.append(a.lerp(b, float(i) / n))
		return out
	var normal := Vector2(-dir.y, dir.x) * signf(side)
	var r := d.length_squared() / (2.0 * absf(side))
	var c := a + normal * r
	var sweep := fposmod((a - c).angle_to(b - c) * signf(side), TAU) * signf(side)
	n = maxi(n, ceili(absf(sweep) * r / step))
	for i in n + 1:
		out.append(c + (a - c).rotated(sweep * i / n))
	out[out.size() - 1] = b
	return out


## Radius of that arc, INF for a straight line.
static func arc_radius(a: Vector2, dir: Vector2, b: Vector2) -> float:
	var side := absf(dir.cross(b - a))
	return INF if dir == Vector2.ZERO or side < 0.02 * (b - a).length() else (b - a).length_squared() / (2.0 * side)
