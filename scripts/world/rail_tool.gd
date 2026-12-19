class_name RailTool
extends RefCounted
## Laying the works railway. A piece starts anywhere, at the end of a track or on its middle, where a turnout leaves it.
## From a track it goes on in that direction; where it meets another track it bends in smoothly. Curves never get
## tighter than a train can take. The rules are in RailNet.plan.

const HELP := "Click where the track starts, then where it goes. It leaves and joins other tracks smoothly. Keep clicking to go on.  Ctrl+Z takes back."
const RAIL := Color(0.86, 0.86, 0.82, 0.9)

var tools: Tools
var sim: Sim
var start := {}              ## {pos, dir: Vector2.ZERO when free, fixed: the direction may not be turned round}
var aim := {}                ## {pos, spot, ok}
var plan := {}
var _undo := []              ## [tracks before, money back]


func _init(t: Tools) -> void:
	tools = t
	sim = t.sim


func busy() -> bool:
	return not start.is_empty()


func stop() -> void:
	start = {}


func forget() -> void:
	stop()
	_undo.clear()


func back() -> void:
	start = {}


func undo() -> void:
	if _undo.is_empty():
		return
	var u: Array = _undo.pop_back()
	sim.rail.tracks = u[0]
	sim.earn(u[1], "Construction")
	sim.rail._moved()
	stop()
	Sfx.play("demolish", 0.4)
	tools.redraw()


func press() -> void:
	if not aim.get("ok", false):
		Sfx.play("error", 0.6)
		return
	if start.is_empty():
		start = _begin(aim)
		Sfx.play("click")
		return
	var before := sim.rail.tracks.duplicate(true)
	var line := shape(aim.pos)
	var cost: float = plan.get("cost", 0.0)
	if sim.rail.build(line) == 0:
		Sfx.play("error", 0.6)
		return
	_undo.append([before, cost])
	Sfx.play("place", 0.7)
	if not (aim.spot as Dictionary).is_empty():
		start = {}   # it met another track
	else:
		start = {"pos": line[-1], "dir": Way.dir(line, INF), "fixed": true}


## Where a piece begins and which way it has to leave.
func _begin(a: Dictionary) -> Dictionary:
	var s: Dictionary = a.spot
	if s.is_empty():
		return {"pos": a.pos, "dir": Vector2.ZERO, "fixed": false}
	if s.end >= 0:
		return {"pos": s.pos, "dir": RailNet.outward(sim.rail.tracks[s.id].pts, s.end), "fixed": true}
	return {"pos": s.pos, "dir": s.dir, "fixed": false}


## The middle line from the start to a point: straight, an arc out of the start, or an S that also comes in along the
## track it meets.
func shape(p: Vector2) -> PackedVector2Array:
	var a: Vector2 = start.pos
	var d0: Vector2 = start.dir
	if d0 != Vector2.ZERO and not start.fixed and d0.dot(p - a) < 0.0:
		d0 = -d0
	var d1 := Vector2.ZERO
	var s: Dictionary = aim.get("spot", {})
	if not s.is_empty():
		d1 = -RailNet.outward(sim.rail.tracks[s.id].pts, s.end) if s.end >= 0 else s.dir
		if s.end < 0 and d1.dot(p - a) < 0.0:
			d1 = -d1
	var far := a.distance_to(p)
	if d0 != Vector2.ZERO and d1 != Vector2.ZERO:
		var k := far * 0.42
		return _bezier(a, a + d0 * k, p - d1 * k, p)
	if d0 != Vector2.ZERO:
		return _flow(a, d0, p)
	if d1 != Vector2.ZERO:
		var back := _flow(p, -d1, a)
		back.reverse()
		return back
	return PackedVector2Array([a, p])


static func _bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := maxi(8, ceili(a.distance_to(d) / 2.0))
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t)
	return out


## An even arc out of a direction, or where that would be too tight, the tightest one and then straight on.
static func _flow(a: Vector2, d: Vector2, p: Vector2) -> PackedVector2Array:
	var r := RailNet.RADIUS + 2.0
	var l := Geo.arc(a, d, p, 2.0)
	if Geo.arc_radius(a, d, p) >= r and Geo.length(l) < a.distance_to(p) * 1.7:
		return l
	var n := Vector2(-d.y, d.x) * signf(d.cross(p - a))
	var c := a + n * r
	var away := c.distance_to(p)
	if away < r + 0.5:
		return l
	var side := signf(d.cross(n))
	var goal := (p - c).angle() - side * acos(r / away)
	var from := (a - c).angle()
	var sweep := fposmod((goal - from) * side, TAU)
	var out := PackedVector2Array()
	var steps := maxi(2, ceili(sweep * r / 2.0))
	for i in steps + 1:
		out.append(c + Vector2.from_angle(from + side * sweep * i / steps) * r)
	out.append(p)
	return out


func _reach() -> float:
	return clampf(tools.world.camera.dist * 0.03, RailNet.JOIN, 8.0)


func preview(sk: Sketch, p: Vector2) -> void:
	var s := sim.rail.spot(p, _reach())
	if not s.is_empty() and not start.is_empty() and s.pos.distance_to(start.pos) < 6.0:
		s = {}
	aim = {"pos": s.pos if not s.is_empty() else p, "spot": s, "ok": true}
	_show_ends(sk, p)
	if start.is_empty():
		aim.ok = Geo.inside(aim.pos, 2.0) and not Geo.is_rough(aim.pos, 1.0) and sim.building_at(aim.pos, RailNet.CLEAR) == null
		sk.disc(aim.pos, 1.6, Tools.OK_COL if aim.ok else Tools.BAD_COL)
		if not s.is_empty():
			sk.ring(aim.pos, 3.0, 0.45, Color(1, 1, 1, 0.9))
		var what := "Start the track here"
		if not s.is_empty():
			what = "Go on from the end of the track" if s.end >= 0 else "A turnout leaves the track here"
		tools.hint.emit(what if aim.ok else "No room here", aim.ok)
		return
	var line := shape(aim.pos)
	plan = sim.rail.plan(line)
	aim.ok = plan.error == ""
	_show_track(sk, line, Tools.OK_COL if aim.ok else Tools.BAD_COL)
	if not s.is_empty():
		sk.ring(aim.pos, 3.0, 0.45, Color(1, 1, 1, 0.9))
	if plan.blocker:
		tools._mark(sk, plan.blocker, Tools.BAD_COL)
	if not aim.ok:
		tools.hint.emit(plan.error, false)
		return
	var text := "%s, %d m of track" % [Defs.money(plan.cost), roundi(Geo.length(line))]
	var tight := Way.tightest(line)
	if tight < 400.0:
		text += ", curve of %d m" % roundi(tight)
	if not s.is_empty():
		text += "\nJoins the track"
	tools.hint.emit(text, true)


func _show_track(sk: Sketch, line: PackedVector2Array, col: Color) -> void:
	sk.line(line, 4.2, Color(col, col.a * 0.8), 0.3)
	for side: float in [-1.0, 1.0]:
		sk.line(Way.offset(line, side * Rails.GAUGE), 0.14, RAIL, 0.36)
	var total := Geo.length(line)
	var at := 0.0
	while at < total:
		var q := Way.at(line, at)
		var d := Way.dir(line, at)
		var n := Vector2(-d.y, d.x)
		sk.line(PackedVector2Array([q - n * 1.35, q + n * 1.35]), 0.22, Color(1, 1, 1, 0.35), 0.33)
		at += 2.4


## Ends of tracks near the mouse, so one sees what can be continued.
func _show_ends(sk: Sketch, p: Vector2) -> void:
	for n: Dictionary in sim.rail.nodes():
		var q: Vector2 = n.pos
		if n.arms.size() == 1 and q.distance_to(p) < 120.0:
			sk.ring(q, 2.2, 0.4, Color(1, 1, 1, 0.55 * (1.0 - q.distance_to(p) / 140.0)))
