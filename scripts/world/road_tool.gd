class_name RoadTool
extends RefCounted
## Drawing roads: three shapes, guides that catch the mouse, a preview of the finished road, undo.
## Tools passes the mouse on; the rules are in SimLand.plan_road.

signal changed                    ## another shape, surface or guides on/off, for the buttons

enum { STRAIGHT, CURVE, FLOW, PAVE }
const SHAPES := [
	["Straight", "road_straight", "Two clicks: start and end"],
	["Curve", "road_curve", "Three clicks: start, bend, end"],
	["Flowing", "road_flow", "Every piece goes on smoothly from the last one"],
	["Replace", "road_pave", "Click a road to give it the chosen surface"],
]
const HELP := [
	"Click the start, then the end. Keep clicking to go on.",
	"Click the start, then where the road bends, then the end.",
	"Click along the way. Each piece carries on smoothly from the last one.",
	"Click a road to lay the chosen surface on it. Half the price of the old one is taken off.",
]
const KEYS := "  C changes the shape, Shift switches the guides off, Ctrl+Z takes back."
const GUIDE := Color(1, 1, 1, 0.5)

static var shape := STRAIGHT
static var kind := "gravel"  ## surface of new roads
static var guides := true

var tools: Tools
var sim: Sim
var start := {}             ## {pos, refs: directions to measure angles from, dir: where the road comes from}
var bend := Vector2.INF     ## curve: the corner
var aim := {}               ## where the next click goes: {pos, join, lines, from, ref, angle}
var plan := {}              ## the piece being drawn, from SimLand
var _undo := []             ## [roads before, price]


func _init(t: Tools) -> void:
	tools = t
	sim = t.sim


static func help() -> String:
	return "%s: %s\n%s%s" % [Defs.ROADS[kind].name, Defs.ROADS[kind].desc, HELP[shape], KEYS]


func set_shape(i: int) -> void:
	shape = i
	bend = Vector2.INF
	if i == PAVE:
		start = {}
	changed.emit()
	tools.redraw()


func set_kind(k: String) -> void:
	kind = k
	changed.emit()
	tools.redraw()


func set_guides(on: bool) -> void:
	guides = on
	changed.emit()
	tools.redraw()


func busy() -> bool:
	return not start.is_empty()


func stop() -> void:
	start = {}
	bend = Vector2.INF


func forget() -> void:
	stop()
	_undo.clear()


## Right click: first the corner of a curve, then the start.
func back() -> void:
	if bend.is_finite():
		bend = Vector2.INF
	else:
		start = {}


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> void:
	if _undo.is_empty():
		return
	var u: Array = _undo.pop_back()
	sim.undo_road(u[0], u[1])
	stop()
	Sfx.play("demolish", 0.4)
	changed.emit()
	tools.redraw()


func press() -> void:
	if not aim.get("ok", false):
		Sfx.play("error", 0.6)
	elif shape == PAVE:
		_pave(aim.road)
	elif start.is_empty():
		start = _begin(aim.pos)
		Sfx.play("click")
	elif shape == CURVE and not bend.is_finite():
		if aim.pos.distance_to(start.pos) < 8.0:
			Sfx.play("error", 0.6)
			return
		bend = aim.pos
		Sfx.play("click", 0.7)
	else:
		_build()


func _before() -> Dictionary:
	var out := {}
	for id: int in sim.roads:
		out[id] = sim.roads[id].duplicate()
	return out


func _pave(id: int) -> void:
	var before := _before()
	var cost := sim.repave_cost(id, kind)
	if not sim.repave(id, kind):
		Sfx.play("error", 0.6)
		return
	_undo.append([before, cost])
	Sfx.play("place", 0.7)
	tools.world.roads.flash(sim.roads[id].pts)
	changed.emit()


func _build() -> void:
	var before := _before()
	var line := plan_line(aim.pos)
	if sim.build_road(line, kind) == 0:
		Sfx.play("error", 0.6)
		return
	_undo.append([before, plan.cost])
	Sfx.play("place", 0.7)
	tools.world.roads.flash(plan.line)
	var end: Vector2 = plan.line[-1]
	bend = Vector2.INF
	start = {} if aim.join else _begin(end)   # done when it meets another road
	changed.emit()


# ================================================================== guides ==
## Directions at a point: where the road comes from, or along the road that is there.
func _begin(p: Vector2) -> Dictionary:
	var refs: Array[Vector2] = []
	var dir := Vector2.ZERO
	var side := Vector2.ZERO
	for r: Dictionary in sim.roads.values():
		if r.pts[0].distance_to(p) < RoadNet.SAME:
			refs.append(-Way.dir(r.pts, 0.6))
		if r.pts[-1].distance_to(p) < RoadNet.SAME:
			refs.append(Way.dir(r.pts, Geo.length(r.pts)))
	if refs.size() == 1:
		dir = refs[0]
	var at_highway := Geo.road_distance(p) < RoadNet.SAME
	if refs.is_empty() or at_highway:
		var near := _tangent(p, 70.0)
		if near != Vector2.ZERO:
			refs.append(near)
			if _road_gap(p) < 1.0:
				side = Vector2(-near.y, near.x)
	return {"pos": p, "refs": refs, "dir": Vector2.ZERO if at_highway else dir, "side": side}


## Direction of the closest road or of the highway.
func _tangent(p: Vector2, reach: float) -> Vector2:
	var best := reach
	var out := Vector2.ZERO
	for r: Dictionary in sim.roads.values():
		var q := Geo.closest_on_line(p, r.pts)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			out = Way.dir(r.pts, Way.along(r.pts, q))
	if Geo.road_distance(p) < best:
		out = Geo.road_dir(Geo.road_u(RoadNet.highway_at(p)))
	return out


func _road_gap(p: Vector2) -> float:
	var d := Geo.road_distance(p)
	for r: Dictionary in sim.roads.values():
		d = minf(d, Geo.distance_to_line(p, r.pts))
	return d


## How far the mouse is caught, wider from high up.
func _reach() -> float:
	return clampf(tools.world.camera.dist * 0.03, 3.6, 8.0)


## Turns a direction to the nearest round angle from the reference directions. [direction, reference, degrees] or [].
func _round_angle(d: Vector2, refs: Array, loose := 1.0) -> Array:
	var best := INF
	var out := []
	for r: Vector2 in refs:
		var a := rad_to_deg(r.angle_to(d))
		var k := roundf(a / 15.0) * 15.0
		var off := absf(a - k)
		var limit := (4.0 if int(absf(k)) % 45 == 0 else 1.7) * loose
		if off < limit and off < best:
			best = off
			out = [r.rotated(deg_to_rad(k)), r, absf(k)]
	return out


func _find(p: Vector2, free: bool) -> Dictionary:
	var out := {"pos": p, "join": false, "lines": [], "from": Vector2.INF, "ref": Vector2.ZERO, "angle": -1.0, "ok": true}
	var r := _reach()
	var first := start.is_empty()
	var from: Vector2 = bend if bend.is_finite() else (p if first else start.pos)
	var refs: Array = [] if first else start.refs
	if bend.is_finite():
		refs = [(bend - start.pos as Vector2).normalized()]
	var spot := sim.road_spot(p, maxf(r, Geo.ROAD_W + 0.8))
	if not spot.is_empty() and not first and spot.pos.distance_to(start.pos) < 6.0:
		spot = {}   # still at the start
	var turned := _round_angle(p - from, refs, 2.0) if not first else []
	if not spot.is_empty() and not (shape == CURVE and not first and not bend.is_finite()):
		out.join = true
		out.pos = spot.pos
		if spot.kind != "end" and not first and not free:
			# at a right angle to the road there, or where the round direction meets it
			var l := PackedVector2Array()
			if spot.kind == "road":
				l = sim.roads[spot.id].pts
			else:
				for i in range(-30, 31):
					l.append(RoadNet.highway_on(spot.pos, i * 3.0))
			var marks := [Geo.closest_on_line(from, l)]
			if not turned.is_empty():
				for h: Array in Way.hits(PackedVector2Array([from, from + turned[0] * 500.0]), l):
					marks.append(h[2])
			var best := r * 1.5
			for q: Vector2 in marks:
				if q.distance_to(p) < best:
					best = q.distance_to(p)
					out.pos = q
					var t := _tangent(q, 5.0)
					out.lines = [[from, q]]
					out.from = q
					out.ref = t
					out.angle = roundf(rad_to_deg(absf(t.angle_to(from - q))))
					if out.angle > 90.0:
						out.ref = -t
						out.angle = 180.0 - out.angle
		return out
	if free:
		return out
	# lines that go on from the ends of other roads, and square to them
	var guide := []
	var near := r * 0.55
	for o: Dictionary in sim.roads.values():
		for e: int in [0, -1]:
			var q: Vector2 = o.pts[e]
			if q.distance_to(p) > 130.0 or q.distance_to(from) < 2.0 and not first or _arms(q) > 1:
				continue
			var d := -Way.dir(o.pts, 0.6) if e == 0 else Way.dir(o.pts, INF)
			for g: Vector2 in [d, Vector2(-d.y, d.x), Vector2(d.y, -d.x)]:
				var t := (p - q).dot(g)
				var off := absf((p - q).cross(g))
				if t > 6.0 and off < near:
					near = off
					guide = [q, g]
	var ray := _round_angle(p - from, refs) if not first else []
	if not ray.is_empty():
		var t := maxf((p - from).dot(ray[0]), 0.0)
		if bend.is_finite():   # equal legs make an even curve
			var leg: float = bend.distance_to(start.pos)
			if absf(t - leg) < r:
				t = leg
		out.pos = from + ray[0] * t
		out.from = from
		out.ref = ray[1]
		out.angle = ray[2]
		out.lines.append([from, out.pos + ray[0] * 26.0])
	if not guide.is_empty():
		var q: Vector2 = guide[0]
		var g: Vector2 = guide[1]
		var on := q + g * (p - q).dot(g)
		if not ray.is_empty():
			var x: Variant = Geometry2D.line_intersects_line(q, g, from, ray[0])
			if x != null and x.distance_to(p) < r * 1.4:
				out.pos = x
				out.lines.append([q, x])
			return out
		out.pos = on
		out.lines.append([q, on + g * 14.0])
	return out


func _arms(p: Vector2) -> int:
	var n := 0
	for r: Dictionary in sim.roads.values():
		n += int(r.pts[0].distance_to(p) < RoadNet.SAME) + int(r.pts[-1].distance_to(p) < RoadNet.SAME)
	return n


## The middle line from the start to a point, in the chosen shape.
func plan_line(p: Vector2) -> PackedVector2Array:
	var a: Vector2 = start.pos
	if shape == CURVE and bend.is_finite():
		# an even arc as wide as the shorter side allows, the rest of the longer one stays straight
		var t := minf(a.distance_to(bend), p.distance_to(bend))
		var from := bend + (a - bend).normalized() * t
		var to := bend + (p - bend).normalized() * t
		var out := Way.bend(from, bend, to)
		if from.distance_to(a) > 0.5:
			out.insert(0, a)
		if to.distance_to(p) > 0.5:
			out.append(p)
		return out
	if shape == FLOW:
		var d: Vector2 = start.dir
		if d == Vector2.ZERO and start.side != Vector2.ZERO:   # out of the side of a road
			d = start.side * (1.0 if start.side.dot(p - a) > 0.0 else -1.0)
		return _flow(a, d, p)
	return PackedVector2Array([a, p])


## Goes on from a direction: an even arc, or where that would be tighter than a road can be, the tightest turn and
## then straight on.
static func _flow(a: Vector2, d: Vector2, p: Vector2) -> PackedVector2Array:
	var r := SimLand.ROAD_BEND + 1.0
	var l := Geo.arc(a, d, p, 1.5)
	var far := a.distance_to(p)
	if Geo.arc_radius(a, d, p) >= r and Geo.length(l) < far * 1.7:
		return l
	var n := Vector2(-d.y, d.x) * signf(d.cross(p - a))
	var c := a + n * r
	var away := c.distance_to(p)
	if away < r + 0.5:
		return l   # inside of the turn, there is no such road
	var side := signf(d.cross(n))
	var goal := (p - c).angle() - side * acos(r / away)   # where the line to p leaves the circle
	var from := (a - c).angle()
	var sweep := fposmod((goal - from) * side, TAU)
	var out := PackedVector2Array()
	var steps := maxi(2, ceili(sweep * r / 1.5))
	for i in steps + 1:
		out.append(c + Vector2.from_angle(from + side * sweep * i / steps) * r)
	out.append(p)
	return out


# ================================================================= preview ==
func preview(sk: Sketch, p: Vector2) -> void:
	var free := not guides or Input.is_key_pressed(KEY_SHIFT)
	plan = {}
	if shape == PAVE:
		_preview_pave(sk, p)
		return
	aim = _find(p, free)
	var to: Vector2 = aim.pos
	_show_ends(sk, p)
	for l: Array in aim.lines:
		sk.dashes(l[0], l[1], 0.35, GUIDE)
	if start.is_empty():
		aim.ok = Geo.inside(to) and not Geo.is_rough(to, 1.0) and sim.building_at(to, 1.0) == null
		sk.disc(to, Geo.ROAD_W, Tools.OK_COL if aim.ok else Tools.BAD_COL)
		if aim.join:
			sk.ring(to, Geo.ROAD_W + 1.2, 0.45, Color(1, 1, 1, 0.9))
		tools.hint.emit(("Join here" if aim.join else "Start the road here") if aim.ok else "No room here", aim.ok)
		return
	if aim.angle >= 0.0 and aim.from != Vector2.INF:
		_show_angle(sk)
	if shape == CURVE and not bend.is_finite():
		sk.line(PackedVector2Array([start.pos, to]), Geo.ROAD_W * 2.0, Color(Tools.OK_COL, 0.16), 0.3)
		sk.dashes(start.pos, to, 0.45, Color(1, 1, 1, 0.8))
		sk.disc(start.pos, 1.3, Color(1, 1, 1, 0.8))
		sk.disc(to, 1.3, Color(1, 1, 1, 0.8))
		tools.hint.emit("Set the bend%s" % _angle_text(), true)
		return
	var line := plan_line(to)
	if shape == FLOW and Geo.length(line) > start.pos.distance_to(to) * 2.6 + 10.0:
		plan = {"error": "Too close for a turn like this, go further away", "line": line, "cost": 0.0, "blocker": null}
	else:
		plan = sim.plan_road(line, false, kind)
	var ok: bool = plan.error == ""
	aim.ok = ok
	var col := Tools.OK_COL if ok else Tools.BAD_COL
	if bend.is_finite():
		sk.dashes(start.pos, bend, 0.35, GUIDE)
		sk.dashes(bend, to, 0.35, GUIDE)
		sk.disc(bend, 1.2, Color(1, 1, 1, 0.8))
	_show_road(sk, plan.line, col)
	if aim.join:
		sk.ring(to, Geo.ROAD_W + 1.2, 0.45, Color(1, 1, 1, 0.9))
	if plan.blocker:
		tools._mark(sk, plan.blocker, Tools.BAD_COL)
	if not ok:
		tools.hint.emit(plan.error, false)
		return
	var text := "%s, %d m of %s%s" % [Defs.money(plan.cost), roundi(Geo.length(plan.line)), Defs.ROADS[kind].name.to_lower(), _angle_text()]
	var tight := Way.tightest(plan.line)
	if tight < 60.0:
		text += ", bend of %d m" % roundi(tight)
	var links := _links(sk)
	if links != "":
		text += "\nConnects %s" % links
	tools.hint.emit(text, true)


## The road under the mouse, what its traffic costs now and what it would cost on the chosen surface.
func _preview_pave(sk: Sketch, p: Vector2) -> void:
	aim = {"ok": false}
	var near := Geo.ROAD_W + 1.5
	for r: Dictionary in sim.roads.values():
		if Geo.bounds(r.pts, near).has_point(p) and Geo.distance_to_line(p, r.pts) < near:
			near = Geo.distance_to_line(p, r.pts)
			aim = {"ok": true, "road": r.id}
	if not aim.ok:
		tools.hint.emit("Point at a road", true)
		return
	var r: Dictionary = sim.roads[aim.road]
	var why := sim.check_repave(r.id, kind)
	aim.ok = why == ""
	sk.line(r.pts, Geo.ROAD_W * 2.0, Color(Tools.OK_COL if aim.ok or r.kind == kind else Tools.BAD_COL, 0.45), 0.3)
	var now := sim.road_upkeep(r, r.kind)
	var text := "%s, %d m, repairs %s a day" % [Defs.ROADS[r.kind].name, roundi(Geo.length(r.pts)), Defs.money(now)]
	if r.kind != kind:
		var cost := sim.repave_cost(r.id, kind)
		text += "\n%s: %s, then repairs %s a day" % [Defs.ROADS[kind].name, Defs.money(cost) if cost >= 0.0 else "%s back" % Defs.money(-cost), Defs.money(sim.road_upkeep(r, kind))]
		if why != "":
			text += "\n" + why
	tools.hint.emit(text, why == "" or r.kind == kind)


func _angle_text() -> String:
	if aim.angle < 0.0:
		return ""
	return ", straight on" if aim.angle < 0.5 else ", %d°" % roundi(aim.angle)


func _show_road(sk: Sketch, line: PackedVector2Array, col: Color) -> void:
	sk.line(line, Geo.ROAD_W * 2.0, Color(col, col.a * 0.85), 0.3)
	var s := 1.5
	var total := Geo.length(line)
	while s < total:
		var d := Way.cut(line, s, minf(s + 2.4, total))
		if d.size() > 1:
			sk.line(d, 0.3, Color(1, 1, 1, 0.75), 0.36)
		s += 6.0
	for side: float in [-1.0, 1.0]:
		sk.line(Way.offset(line, side * Geo.ROAD_W), 0.32, Color(1, 1, 1, 0.8), 0.36)


## Small rings where roads end, so one sees what can be continued.
func _show_ends(sk: Sketch, p: Vector2) -> void:
	for r: Dictionary in sim.roads.values():
		for e: int in [0, -1]:
			var q: Vector2 = r.pts[e]
			if q.distance_to(p) < 110.0 and Geo.road_distance(q) > 1.0 and _arms(q) == 1:
				sk.ring(q, 1.7, 0.4, Color(1, 1, 1, 0.55 * (1.0 - q.distance_to(p) / 130.0)))


func _show_angle(sk: Sketch) -> void:
	var a: Vector2 = aim.from
	var u: Vector2 = aim.ref
	var v: Vector2 = (aim.pos if a.distance_to(aim.pos) > 0.5 else aim.lines[0][0]) - a
	if v.length() < 10.0 or aim.angle < 0.5:
		return
	v = v.normalized()
	var turn := u.angle_to(v)
	sk.dashes(a, a + u * 15.0, 0.3, GUIDE)
	if absf(aim.angle - 90.0) < 0.5:
		sk.line(PackedVector2Array([a + u * 5.5, a + (u + v) * 5.5, a + v * 5.5]), 0.35, Color(1, 1, 1, 0.8))
		return
	var arc := PackedVector2Array()
	for i in 17:
		arc.append(a + u.rotated(turn * i / 16.0) * 8.5)
	sk.line(arc, 0.35, Color(1, 1, 1, 0.8))


## Marks buildings that get their first road access from this piece.
func _links(sk: Sketch) -> String:
	var names := []
	var box := Geo.bounds(plan.line, 60.0)
	for b: Building in sim.buildings.values():
		if b.road_link or b.def.cat == "range" or not box.has_point(b.pos):
			continue
		for p in Geo.resample(plan.line, 4.0):
			if b.distance(p) <= Defs.ROAD_REACH:
				names.append(b.def.name)
				sk.line(b.poly(1.0), 0.5, Color(0.55, 0.95, 0.65, 0.85), 0.36, true)
				break
	return ", ".join(names.slice(0, 2)) + (" and %d more" % (names.size() - 2) if names.size() > 2 else "")
