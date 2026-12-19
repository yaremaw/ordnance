class_name TestBuilder
extends RefCounted
## Builds a factory the way a player would, for the campaign bot, the screenshots and the demo on the home screen.

var s: Sim
var errors: Array[String] = []


func _init(sim: Sim) -> void:
	s = sim


func fail(t: String) -> void:
	errors.append(t)
	print("!! FAIL d%.1f: %s" % [s.day, t])


func put(id: String, x: float, z: float, yaw := 0.0) -> Building:
	var p := Sim.snap(id, Vector2(x, z), yaw)
	if not s.unlock(id):
		fail(id + " is locked")
	var e := s.check_place(id, p[0], p[1])
	# a little to the side when the spot itself is taken
	for i in 90:
		if e == "" or e.begins_with("Not enough") or e.begins_with("You can"):
			break
		var q := Sim.snap(id, Vector2(x, z) + Vector2.from_angle(i * 2.4) * (3.0 + i * 0.75), yaw)
		if s.check_place(id, q[0], q[1]) == "":
			p = q
			e = ""
	if e != "":
		fail("%s at %s: %s" % [id, p[0], e])
		return null
	return s.build(id, p[0], p[1])


## Places a building beside the road closest to a point, as the Build tool does it.
func put_by(id: String, x: float, z: float) -> Building:
	var p := s.beside_road(id, Vector2(x, z))
	if p.is_empty():
		fail("%s: no road near %d, %d" % [id, x, z])
		return put(id, x, z)
	return put(id, p[0].x, p[0].y, p[1])


## Connects two buildings. A road is laid when one is missing, as the Connect tool does it.
func link(a: Building, b: Building, count := 1, type := "") -> void:
	if a == null or b == null:
		return
	var p := s.transport.plan(a, b, type)
	if p.error != "":
		fail("connect %s->%s: %s" % [a.def_id, b.def_id, p.error])
		return
	var r := s.transport.join(a, b, type)
	if r.is_empty():
		fail("connect %s->%s did not work" % [a.def_id, b.def_id])
		return
	for i in count - 1:
		if not s.transport.buy(r.id):
			fail("vehicle for %s->%s: %s" % [a.def_id, b.def_id, s.transport.check_buy(r.id)])


func road(pts: Array) -> void:
	var line := PackedVector2Array([pts[0]])
	var dir := Vector2.ZERO
	for i in range(1, pts.size()):
		line.append_array(Geo.arc(line[-1], dir, pts[i]).slice(1))
		dir = (line[-1] - line[-2]).normalized()
	var e := s.check_road(line)
	if e != "":
		fail("road %s: %s" % [pts, e])
	else:
		s.build_road(line, OS.get_environment("ROAD") if OS.has_environment("ROAD") else "gravel")


## Sets pylons along a free way, starting at whatever powered thing is closest.
func wire(a: Building, b: Building) -> void:
	if a == null or b == null:
		return
	s._refresh_topology()
	if b.net >= 0 and b.net == a.net:
		return
	var from := a.id
	var best := a.pos.distance_to(b.pos)
	for id: int in _joined(a.id):
		var d := s.node_pos(id).distance_to(b.pos)
		if d < best:
			best = d
			from = id
	if s.build_cable(from, b.id):
		return
	var line := PackedVector2Array()
	for p: Vector2 in _around(from, b.pos):
		for q: Vector2 in _around(b.id, s.node_pos(from)):
			if line.is_empty():
				line = s.nav.route(p, q, Nav.LINE)
	if line.is_empty():
		fail("no way for a power line to %s" % b.def_id)
		return
	line = Geo.resample(line, 2.0)
	var at := 0
	for guard in 30:
		if s.build_cable(from, b.id):
			return
		var ok := false
		for i in range(line.size() - 1, at, -1):
			for side: float in [0.0, 2.5, -2.5, 5.0, -5.0]:
				var p := line[i]
				var d := (line[i] - line[i - 1]).normalized()
				p += Vector2(-d.y, d.x) * side
				if s.check_pylon(p) == "" and s.check_span(from, p) == "":
					var id := s.build_pylon(p, from)
					if id:
						from = id
						at = i
						ok = true
				if ok:
					break
			if ok:
				break
		if not ok:
			break
	fail("power line to %s is stuck" % b.def_id)


## Free places beside a building or a pylon, the closest to a point first.
func _around(id: int, toward: Vector2) -> Array:
	var out := []
	if s.buildings.has(id):
		var b: Building = s.buildings[id]
		var rim := b.poly(4.6)
		rim.append(rim[0])
		out.append_array(Array(Geo.resample(rim, 4.0)))
	else:
		out.append(s.node_pos(id) + (toward - s.node_pos(id)).normalized() * 3.0)
	out = out.filter(func(p: Vector2) -> bool: return s.nav.is_free(p))
	out.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_to(toward) < q.distance_to(toward))
	return out.slice(0, 6)


func _joined(id: int) -> Array:
	var seen := {id: true}
	var q := [id]
	while not q.is_empty():
		var x: int = q.pop_back()
		for c: Dictionary in s.cables.values():
			for e: Array in [[c.a, c.b], [c.b, c.a]]:
				if e[0] == x and not seen.has(e[1]):
					seen[e[1]] = true
					q.append(e[1])
	return seen.keys()
