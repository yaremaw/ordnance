class_name Geo
extends RefCounted
## Shape of the land, in metres: level ground in the endless boreal forest, with one big lake in it, small lakes, rivers
## and open bogs around it. The shore, the road and the bed of the railway are smooth curves shared by the rules, the
## terrain mesh, the shaders and the physics.

const LAND := Rect2(-560, -230, 1600, 880)   ## yours to build on
const WATER := -1.0        ## level of the lake
const LAKE := Vector2(720, 290)
## The lake by hand: how far the shore is from its middle, every 15 degrees from east over south. Long arms and bays.
const SHORES := [332.0, 396.0, 424.0, 368.0, 283.0, 255.0, 304.0, 332.0, 283.0, 233.0, 304.0, 438.0, 467.0, 354.0, 247.0, 233.0, 283.0, 255.0, 177.0, 191.0, 262.0, 233.0, 212.0, 255.0]
const ISLES := [[Vector2(654, 223), 25.5], [Vector2(822, 376), 39.0], [Vector2(575, 336), 18.0], [Vector2(922, 281), 22.5]]
## Wooded ridges on the land, where nothing can be built: from, to, half width, height.
const HILLS := [[Vector2(-590, 300), Vector2(-400, 395), 92.0, 44.0], [Vector2(-400, 395), Vector2(-205, 500), 74.0, 33.0], [Vector2(-560, 590), Vector2(-420, 690), 90.0, 38.0],
	[Vector2(-520, -95), Vector2(-420, -66), 44.0, 16.0], [Vector2(-90, 640), Vector2(60, 690), 74.0, 27.0], [Vector2(590, -95), Vector2(700, -60), 52.0, 21.0],
	[Vector2(960, -100), Vector2(1110, -60), 66.0, 34.0], [Vector2(-20, 345), Vector2(52, 372), 48.0, 17.0]]
const ROAD_W := 3.1        ## half width of a road
const HIGHWAY_W := 3.8     ## of the forest road, with its soft edges
## The forest road comes out of the west and ends here, at the gate of the plant. Along it counts u: the metres to the west of this.
const GATE := Vector2(-227.44, 117.8)
const GLADE := Vector2(-171.5, 88)
## The open land of the old works, along its streets.
static var site := PackedVector2Array([Vector2(-158, 92), Vector2(-120, 88), Vector2(-76, 72), Vector2(-40, 52)])
const RAIL_W := 3.4
const RAIL_END := 5200.0   ## the line runs right through the land and on through the woods
## Small lakes in the woods, most of them outside the land: middle, radius. More of them lie in the bogs, see pools.
const PONDS := [[Vector2(230, 560), 34.0], [Vector2(300, -95), 26.0], [Vector2(-330, -12), 22.0], [Vector2(-800, 360), 50.0], [Vector2(-760, -40), 38.0],
	[Vector2(200, -430), 62.0], [Vector2(-260, -420), 42.0], [Vector2(250, 900), 70.0], [Vector2(1420, 430), 75.0], [Vector2(-300, 830), 40.0],
	[Vector2(1250, 40), 45.0], [Vector2(780, -390), 40.0]]
## Open bogs with pools, sedge and few stunted trees: middle, radius. Nothing is built there.
const BOGS := [[Vector2(540, 1010), 130.0], [Vector2(-960, -110), 100.0], [Vector2(-30, -440), 120.0], [Vector2(-560, 850), 100.0],
	[Vector2(250, 565), 85.0], [Vector2(1300, 680), 110.0], [Vector2(-345, -8), 58.0]]
## Rivers from the source to the mouth: points through which they wind, half width at the source and at the mouth. Both
## ends lie in other water, a pond, a pool of a bog or the lake. They never cross the road or the railway: there are no bridges.
const RIVERS := [
	[[Vector2(540, 1010), Vector2(590, 930), Vector2(560, 830), Vector2(630, 740), Vector2(610, 660), Vector2(690, 600), Vector2(712, 530)], 8.0, 12.5],
	[[Vector2(1050, 400), Vector2(1150, 420), Vector2(1230, 385), Vector2(1310, 445), Vector2(1385, 430)], 13.0, 12.0],
	[[Vector2(-960, -110), Vector2(-905, -62), Vector2(-850, -82), Vector2(-775, -45)], 3.6, 4.6],
	[[Vector2(232, 558), Vector2(262, 500), Vector2(300, 440)], 4.2, 5.0],
]

static var _noise: FastNoiseLite
static var _rim: PackedFloat32Array = _make_rim()   ## distance of the shore from the middle of the lake, by the angle
## The small lakes and the pools of the bogs: middle, radius.
static var pools: Array = _make_pools()
## The rivers as fine lines: {pts, w (half widths), box, parts (boxes of PART pieces each)}.
static var streams: Array = _make_streams()
const NEAR_WET := 100.0   ## small_shore() is right up to this, beyond it only more than this
const CELL := 50.0
static var _grid_box: Rect2
static var _nx := 0
## For every square of CELL metres: the pools and the pieces of rivers (Vector2i(river, piece)) nearer than NEAR_WET.
static var _grid: Array = _make_grid()


static func v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# ==================================================================== land ==
## Metres outside the land, below 0 inside it.
static func outside(p: Vector2) -> float:
	return maxf(maxf(LAND.position.x - p.x, p.x - LAND.end.x), maxf(LAND.position.y - p.y, p.y - LAND.end.y))


static func inside(p: Vector2, margin := 0.0) -> bool:
	return outside(p) <= -margin


# ==================================================================== lake ==
const RIM := 1440
static var _far_shore: float = Array(_rim).max()


static func _make_rim() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := SHORES.size()
	for i in RIM + 1:
		var a := TAU * i / RIM
		var x := float(i) / RIM * n
		var k := int(x)
		var r := cubic_interpolate(SHORES[k % n], SHORES[(k + 1) % n], SHORES[(k + n - 1) % n], SHORES[(k + 2) % n], x - k)
		out.append(r * (1.0 + 0.022 * sin(a * 13.0 + 2.0) + 0.014 * sin(a * 23.0 + 0.7) + 0.008 * sin(a * 41.0) + 0.005 * sin(a * 67.0 + 1.0)))
	return out


## The arms of the lake are bent: the further out, the more a direction turns.
static func swirl(l: float) -> float:
	return 0.3 * sin(l * 0.0158)


static func lake_r(a: float) -> float:
	var x := fposmod(a, TAU) / TAU * RIM
	var i := mini(int(x), RIM - 1)
	return lerpf(_rim[i], _rim[i + 1], x - i)


## How much quicker than the real distance the radius grows when one goes away from the shore.
static func _steep(a: float, r: float) -> float:
	var s := (lake_r(a + 0.02) - lake_r(a - 0.02)) / 0.04
	var along := 1.0 - s * 0.3 * 0.0158 * cos(r * 0.0158)
	return clampf(sqrt(along * along + s * s / (r * r)), 0.75, 4.0)


## The shore of the lake, off metres further out, a once around from 0 to TAU.
static func lake_point(a: float, off := 0.0) -> Vector2:
	var r := lake_r(a)
	r = maxf(r + off * _steep(a, r), 0.02)
	return LAKE + Vector2.from_angle(a - swirl(r)) * r


## The same as a share of the way from the middle to the shore.
static func lake_part(a: float, part: float) -> Vector2:
	var r := maxf(lake_r(a) * part, 0.02)
	return LAKE + Vector2.from_angle(a - swirl(r)) * r


static func lake_bounds(grow := 0.0) -> Rect2:
	var box := Rect2(LAKE, Vector2.ZERO)
	for i in 180:
		box = box.expand(lake_point(TAU * i / 180.0))
	return box.grow(grow)


static func isle_r(k: Array, a: float) -> float:
	return k[1] * (1.0 + 0.17 * sin(a * 2.0 + k[0].x) + 0.1 * sin(a * 3.0 + k[0].y) + 0.04 * sin(a * 7.0))


## Distance to the water line, positive on land. Right near the shore, only roughly far away from it.
static func shore(p: Vector2) -> float:
	var out := lake_shore(p)
	return minf(out, small_shore(p, out))


## The same for the big lake alone.
static func lake_shore(p: Vector2) -> float:
	var d := p - LAKE
	var l := d.length()
	if l > _far_shore + 160.0:
		return l - _far_shore
	var a := d.angle() + swirl(l)
	var out := l - lake_r(a)
	out /= lerpf(_steep(a, maxf(l, 60.0)), 1.0, smoothstep(90.0, 260.0, absf(out)))
	if out < 0.0:
		for k: Array in ISLES:
			var e: Vector2 = p - k[0]
			var w: float = k[1] * 1.35 + 40.0
			if absf(e.x) < w and absf(e.y) < w:
				out = maxf(out, isle_r(k, e.angle()) - e.length())
	return out


static func is_water(p: Vector2) -> bool:
	return shore(p) < 7.0


# ============================================================ small waters ==
const PART := 8   ## pieces of a river in one box

static func _make_pools() -> Array:
	var out := PONDS.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = 23
	for b: Array in BOGS:
		var c: Vector2 = b[0]
		var big: float = b[1]
		var mine := []
		if out.all(func(o: Array) -> bool: return c.distance_to(o[0]) > o[1] * 1.3 + big * 0.2):
			mine.append([c, big * 0.13])   # in the middle, where a river may begin, unless a pond is there already
		for i in int(big / 9.0):
			var p := c + Vector2.from_angle(r.randf() * TAU) * big * 0.62 * sqrt(r.randf())
			var k := [p, r.randf_range(4.0, 11.0) * (0.7 + big / 330.0)]
			if mine.all(func(o: Array) -> bool: return p.distance_to(o[0]) > o[1] + k[1] + 7.0) and out.all(func(o: Array) -> bool: return p.distance_to(o[0]) > o[1] * 1.3 + k[1] * 1.3 + 6.0):
				mine.append(k)
		out.append_array(mine)
	return out


## Radius of a pool at an angle: no lake is round.
static func pool_r(k: Array, a: float) -> float:
	var c: Vector2 = k[0]
	return k[1] * (1.0 + 0.15 * sin(a * 2.0 + c.y * 0.07) + 0.09 * sin(a * 3.0 + c.x * 0.05) + 0.04 * sin(a * 5.0 + c.x * 0.03 + 1.3))


static func _make_streams() -> Array:
	var out := []
	for k: Array in RIVERS:
		var ctrl := PackedVector2Array(k[0])
		var n := ctrl.size()
		var fine := PackedVector2Array()
		for i in n - 1:   # Catmull-Rom through the points, the ends stretched straight on
			var a := ctrl[maxi(i - 1, 0)] if i > 0 else ctrl[0] * 2.0 - ctrl[1]
			var d := ctrl[i + 2] if i + 2 < n else ctrl[n - 1] * 2.0 - ctrl[n - 2]
			var steps := ceili(ctrl[i].distance_to(ctrl[i + 1]) / 2.0)
			for j in steps:
				fine.append(ctrl[i].cubic_interpolate(ctrl[i + 1], a, d, float(j) / steps))
		fine.append(ctrl[n - 1])
		var pts := resample(fine, 4.0)
		var total := length(pts)
		var w := PackedFloat32Array()
		var run := 0.0
		for i in pts.size():
			run += pts[i].distance_to(pts[maxi(i - 1, 0)])
			w.append(lerpf(k[1], k[2], run / total) * (1.0 + 0.12 * noise().get_noise_2d(run * 3.0, k[1] * 40.0)))
		var parts := []
		var box := Rect2(pts[0], Vector2.ZERO)
		for i in range(0, pts.size() - 1, PART):
			var part := Rect2(pts[i], Vector2.ZERO)
			for j in range(i, mini(i + PART, pts.size() - 1) + 1):
				part = part.expand(pts[j])
			parts.append(part.grow(maxf(k[1], k[2]) * 1.15))
			box = box.merge(parts[-1])
		out.append({"pts": pts, "w": w, "box": box, "parts": parts})
	return out


static func _make_grid() -> Array:
	_grid_box = small_bounds(NEAR_WET + CELL)
	_nx = ceili(_grid_box.size.x / CELL)
	var ny := ceili(_grid_box.size.y / CELL)
	var out := []
	for i in _nx * ny:
		out.append([PackedInt32Array(), []])
	var mark := func(box: Rect2, slot: int, what: Variant) -> void:
		var lo := Vector2i(((box.position - _grid_box.position - Vector2.ONE * NEAR_WET) / CELL).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((box.end - _grid_box.position + Vector2.ONE * NEAR_WET) / CELL).floor()).min(Vector2i(_nx - 1, ny - 1))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				out[y * _nx + x][slot].append(what)
	for i in pools.size():
		mark.call(Rect2(pools[i][0], Vector2.ZERO).grow(pools[i][1] * 1.3), 0, i)
	for r in streams.size():
		for c in streams[r].parts.size():
			mark.call(streams[r].parts[c], 1, Vector2i(r, c))
	return out


## Metres outside a box, below 0 inside it. Never more than the real distance.
static func _off_box(r: Rect2, p: Vector2) -> float:
	return maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))


## Distance to the water of the pools and rivers, positive on land; what is further than best is not looked at.
static func small_shore(p: Vector2, best := INF) -> float:
	var c := Vector2i(((p - _grid_box.position) / CELL).floor())
	if c.x < 0 or c.y < 0 or c.x >= _nx or c.y * _nx + c.x >= _grid.size():
		return best
	var here: Array = _grid[c.y * _nx + c.x]
	for i: int in here[0]:
		var k: Array = pools[i]
		var e: Vector2 = p - k[0]
		best = minf(best, e.length() - pool_r(k, e.angle()))
	for q: Vector2i in here[1]:
		best = minf(best, _river_part(streams[q.x], q.y, p, best))
	return best


## Distance to the water that covers its own banks before the pool with this index does: the rivers and the pools
## before it. pools.size() for the big lake, which comes last.
static func shore_before(p: Vector2, pool: int) -> float:
	var c := Vector2i(((p - _grid_box.position) / CELL).floor())
	if c.x < 0 or c.y < 0 or c.x >= _nx or c.y * _nx + c.x >= _grid.size():
		return INF
	var here: Array = _grid[c.y * _nx + c.x]
	var best := INF
	for i: int in here[0]:
		if i < pool:
			var k: Array = pools[i]
			var e: Vector2 = p - k[0]
			best = minf(best, e.length() - pool_r(k, e.angle()))
	for q: Vector2i in here[1]:
		best = minf(best, _river_part(streams[q.x], q.y, p, best, false))
	return best


## Distance to the water of the pools, and with lake true to the big lake too: where the rivers begin and end.
static func still_shore(p: Vector2, best := INF, lake := true) -> float:
	if lake:
		best = minf(best, lake_shore(p))
	for k: Array in pools:
		var e: Vector2 = p - k[0]
		var l := e.length()
		if l - k[1] * 1.3 < best:
			best = minf(best, l - pool_r(k, e.angle()))
	return best


## ends false: what lies before the source or beyond the mouth does not count; that is in the pond or the lake.
static func _river_part(s: Dictionary, c: int, p: Vector2, best: float, ends := true) -> float:
	if _off_box(s.parts[c], p) >= best:
		return best
	var pts: PackedVector2Array = s.pts
	var w: PackedFloat32Array = s.w
	for i in range(c * PART, mini(c * PART + PART, pts.size() - 1)):
		var a := pts[i]
		var d := pts[i + 1] - a
		var t := (p - a).dot(d) / maxf(d.length_squared(), 0.0001)
		if not ends and (t < 0.0 and i == 0 or t > 1.0 and i == pts.size() - 2):
			continue
		t = clampf(t, 0.0, 1.0)
		best = minf(best, p.distance_to(a + d * t) - lerpf(w[i], w[i + 1], t))
	return best


## Where there is any water, the big lake left out.
static func small_bounds(grow := 0.0) -> Rect2:
	var box := Rect2(pools[0][0], Vector2.ZERO)
	for k: Array in pools:
		box = box.merge(Rect2(k[0], Vector2.ZERO).grow(k[1] * 1.3))
	for s: Dictionary in streams:
		box = box.merge(s.box)
	for b: Array in BOGS:
		box = box.merge(Rect2(b[0], Vector2.ZERO).grow(b[1] * 1.3))
	return box.grow(grow)


## How much of a bog a place is: 1 in it, 0 on firm ground.
static func bog(p: Vector2) -> float:
	var out := 0.0
	for b: Array in BOGS:
		var l: float = p.distance_to(b[0]) / b[1]
		if l < 1.3:
			out = maxf(out, 1.0 - smoothstep(0.62, 1.0, l + 0.28 * noise().get_noise_2d(p.x * 3.1, p.y * 3.1 + 200.0)))
	return out


# =================================================================== hills ==
## Metres to the foot of the next hill on the land, below 0 on it. Not more than 150.
static func hill(p: Vector2) -> float:
	var out := 150.0
	for k: Array in HILLS:
		out = minf(out, _foot(k, p, 150.0))
	return out


static func _foot(k: Array, p: Vector2, far: float) -> float:
	var l: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, k[0], k[1])) - k[2]
	if l > far + k[2] * 0.5:
		return far
	return l - k[2] * 0.75 * noise().get_noise_2d(p.x * 1.9 + k[0].x, p.y * 1.9)


static func _hills(p: Vector2) -> float:
	var h := 0.0
	for k: Array in HILLS:
		var f: float = -_foot(k, p, 0.0) / k[2]
		if f > 0.0:
			h = maxf(h, k[3] * smoothstep(0.0, 1.05, f) * (1.0 + 0.4 * noise().get_noise_2d(p.x * 1.7, p.y * 1.7))) + 0.25 * minf(h, k[3] * f)
	return h


## Where nothing can be built: hills, water and bogs.
static func is_rough(p: Vector2, margin := 0.0) -> bool:
	return hill(p) < margin or shore(p) < 7.0 + margin or bog(p) > 0.3


# ==================================================================== road ==
static func road_z(x: float) -> float:
	var u := GATE.x - x
	var wind := smoothstep(45.0, 210.0, u)
	return GATE.y + wind * (34.0 * sin(u * 0.0135 + 0.4) + 11.0 * sin(u * 0.031 + 1.0)) + smoothstep(300.0, 900.0, u) * 90.0 * sin(u * 0.0042)


static func road_point(u: float) -> Vector2:
	return Vector2(GATE.x - u, road_z(GATE.x - u))


static func road_u(p: Vector2) -> float:
	return GATE.x - p.x


## Direction of the road out of the plant.
static func road_dir(u: float) -> Vector2:
	return (road_point(u + 2.0) - road_point(u - 2.0)).normalized()


static func road_distance(p: Vector2) -> float:
	if p.x > GATE.x:
		return p.distance_to(GATE)
	var s := (road_z(p.x + 2.0) - road_z(p.x - 2.0)) / 4.0
	return absf(p.y - road_z(p.x)) / sqrt(1.0 + s * s)


## Until version 5 of the saves a highway ran through the land from south to north. This is where it was.
static func old_highway_x(z: float) -> float:
	var out := maxf(0.0, absf(z) - 260.0)
	return -246.0 + 19.0 * sin(z * 0.0094 + 0.5) + 7.0 * sin(z * 0.021 + 1.7) - 0.00042 * out * out + 60.0 * sin(out * 0.0052)


# ================================================================= railway ==
static func rail_z(x: float) -> float:
	var side := smoothstep(70.0, 260.0, absf(x + 10.0))
	return -184.0 + 0.055 * minf(x, 300.0) + side * (24.0 * sin(x * 0.0085 + 0.7) - 14.0) + smoothstep(1100.0, 2600.0, absf(x)) * 170.0 * sin(x * 0.0019)


static func rail_distance(p: Vector2) -> float:
	var s := (rail_z(p.x + 2.0) - rail_z(p.x - 2.0)) / 4.0
	var d := absf(p.y - rail_z(p.x)) / sqrt(1.0 + s * s)
	var past := p.x - RAIL_END
	return d if past <= 0.0 else sqrt(d * d + past * past)


static func rail_dir(x: float) -> Vector2:
	return Vector2(4.0, rail_z(x + 2.0) - rail_z(x - 2.0)).normalized()


## The strip behind the railway: no road leads over the tracks.
static func is_cut_off(p: Vector2, margin := 0.0) -> bool:
	return p.y < -100.0 and p.x < RAIL_END + 20.0 and rail_z(p.x) - p.y > 4.0 - margin


# ================================================================= terrain ==
static func noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7
		_noise.frequency = 0.0042
		_noise.fractal_octaves = 4
	return _noise


## The building land is level, with wooded hills in it and around it. Far away the ridges get higher.
static func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := outside(p)
	var s := shore(p)
	if s < 9.0:
		var deep := smoothstep(9.0, -22.0, s)
		return -7.0 * deep * deep - 0.25 * smoothstep(9.0, 4.0, s)
	if s < 60.0:
		for k: Array in ISLES:
			if p.distance_squared_to(k[0]) < pow(k[1] * 1.4, 2.0):
				return minf(s - 9.0, 30.0) * 0.2 * (1.0 + noise().get_noise_2d(x * 6.0, z * 6.0))
	var flat := smoothstep(9.0, 75.0, s)   # water lies in a hollow, and bogs are level
	var h := _hills(p)
	if d <= 0.0:
		return h * flat * (1.0 - bog(p)) if h > 0.0 else 0.0
	flat *= 1.0 - bog(p)
	var n := noise()
	var near := 1.6 * (n.get_noise_2d(x * 5.0, z * 5.0) + 0.5) * smoothstep(2.0, 60.0, d)
	near += 26.0 * maxf(n.get_noise_2d(x * 0.6, z * 0.6) + 0.16, -0.1) * smoothstep(4.0, 240.0, d) * (1.0 - 0.8 * smoothstep(1300.0, 2400.0, d))   # the triangles get too wide for it
	near += 74.0 * maxf(n.get_noise_2d(x * 0.27 - 700.0, z * 0.27) + 0.22, -0.02) * smoothstep(30.0, 900.0, d)
	near = (h + near) * lerpf(minf(smoothstep(7.0, 110.0, road_distance(p)), smoothstep(8.0, 110.0, rail_distance(p))), 1.0, smoothstep(500.0, 1100.0, d))
	return (near + 120.0 * maxf(n.get_noise_2d(x * 0.13 + 300.0, z * 0.13) + 0.2, 0.0) * smoothstep(900.0, 3600.0, d)) * flat


## The painted ground as the landscape has made it, see Landscape.ground_at(). Without one (tests of the rules) the sums above.
static var relief: Callable
static func surface(p: Vector2) -> float:
	return relief.call(p).x if relief.is_valid() else height(p.x, p.y)


## Is the ground at height 0 in the whole circle around p?
static func is_level(p: Vector2, around := 0.0) -> bool:
	return outside(p) < -around and shore(p) > 10.0 + around * 1.3 and hill(p) > around


## The clearing at the end of the road, where the old works stand: 1 in its middle, 0 in the woods.
static func glade(p: Vector2) -> float:
	if p.distance_squared_to(Vector2(-98, 74)) > 24000.0:
		return 0.0
	var d := distance_to_line(p, site)
	return 1.0 - smoothstep(28.0, 50.0, d + noise().get_noise_2d(p.x * 6.0, p.y * 6.0) * 34.0)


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
