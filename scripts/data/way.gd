class_name Way
extends RefCounted
## Work with lines on the ground measured in metres from their start: points, directions, cuts, crossings, bends.


static func at(l: PackedVector2Array, s: float) -> Vector2:
	if s <= 0.0:
		return l[0]
	for i in l.size() - 1:
		var d := l[i].distance_to(l[i + 1])
		if s <= d:
			return l[i].lerp(l[i + 1], s / maxf(d, 0.0001))
		s -= d
	return l[-1]


## Direction of travel at a distance from the start.
static func dir(l: PackedVector2Array, s: float) -> Vector2:
	var e := Geo.length(l)
	return (at(l, minf(s + 0.6, e)) - at(l, maxf(minf(s, e) - 0.6, 0.0))).normalized()


## Distance from the start to the point of the line closest to p.
static func along(l: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	var out := 0.0
	var s := 0.0
	for i in l.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1])
		var d := q.distance_squared_to(p)
		if d < best:
			best = d
			out = s + q.distance_to(l[i])
		s += l[i].distance_to(l[i + 1])
	return out


## The part between two distances.
static func cut(l: PackedVector2Array, a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	a = maxf(a, 0.0)
	if b - a < 0.02:
		return out
	out.append(at(l, a))
	var s := 0.0
	for i in l.size() - 1:
		s += l[i].distance_to(l[i + 1])
		if s >= b - 0.02:
			break
		if s > a + 0.02:
			out.append(l[i + 1])
	out.append(at(l, b))
	return out


static func flip(l: PackedVector2Array) -> PackedVector2Array:
	var out := l.duplicate()
	out.reverse()
	return out


## Direction to the right hand at every point of a line.
static func sides(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := line.size()
	for i in n:
		var d := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		out.append(Vector2(-d.y, d.x))
	return out


## The same line moved sideways, positive to the right of the direction of travel.
static func offset(l: PackedVector2Array, d: float) -> PackedVector2Array:
	var side := sides(l)
	var out := PackedVector2Array()
	for i in l.size():
		out.append(l[i] + side[i] * d)
	return out


## Places where two lines cross: [distance on a, distance on b, point], in order along a.
static func hits(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	var out := []
	var sa := 0.0
	var box := Geo.bounds(b, 0.1)
	for i in a.size() - 1:
		var la := a[i].distance_to(a[i + 1])
		if box.intersects(Rect2(a[i], Vector2.ZERO).expand(a[i + 1]).grow(0.01)):
			var sb := 0.0
			for k in b.size() - 1:
				var h: Variant = Geometry2D.segment_intersects_segment(a[i], a[i + 1], b[k], b[k + 1])
				if h != null:
					var s := sa + a[i].distance_to(h)
					if out.is_empty() or s - out[-1][0] > 0.05:
						out.append([s, sb + b[k].distance_to(h), h])
				sb += b[k].distance_to(b[k + 1])
		sa += la
	return out


## A curve from a to b that leaves towards c and arrives from c. Equal legs give a circular arc.
static func bend(a: Vector2, c: Vector2, b: Vector2, step := 1.5) -> PackedVector2Array:
	var u := c - a
	var v := b - c
	var phi := absf(u.angle_to(v)) if u.length() > 0.01 and v.length() > 0.01 else 0.0
	if phi < 0.01:
		return Geo.resample(PackedVector2Array([a, b]), step)
	var f := 4.0 / 3.0 * tan(phi * 0.25) / tan(minf(phi, 3.1) * 0.5)
	var p := a + u * f
	var q := b - v * f
	var n := maxi(4, ceili((u.length() + v.length()) / step))
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(a.bezier_interpolate(p, q, b, float(i) / n))
	return out


## Radius of the tightest place, INF for a straight line.
static func tightest(l: PackedVector2Array) -> float:
	var p := Geo.resample(l, 2.0)
	var best := INF
	for i in range(1, p.size() - 1):
		var u := p[i] - p[i - 1]
		var v := p[i + 1] - p[i]
		var t := absf(u.angle_to(v))
		if t > 0.004:
			best = minf(best, (u.length() + v.length()) * 0.25 / tan(t * 0.5))
	return best


## Replaces kinks by curves that start up to reach metres before the corner.
static func rounded(l: PackedVector2Array, reach: float, kink := 0.42) -> PackedVector2Array:
	var out := l
	if not is_finite(Geo.length(l)):   # this would never come to an end
		push_error("A way without an end")
		return out
	var i := 1
	while i < out.size() - 1:
		var t := absf((out[i] - out[i - 1]).angle_to(out[i + 1] - out[i]))
		if t < kink or t > 3.0:
			i += 1
			continue
		var s := Geo.length(out.slice(0, i + 1))
		var r := minf(reach, minf(s, Geo.length(out) - s) * 0.95)
		var a := cut(out, 0.0, s - r)
		var b := cut(out, s + r, Geo.length(out))
		if r < 0.5 or a.is_empty() or b.is_empty():
			i += 1
			continue
		var c := bend(a[-1], out[i], b[0])
		i = a.size() + c.size() - 1
		a.append_array(c.slice(1, -1))
		a.append_array(b)
		out = a
	return out
