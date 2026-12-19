class_name TrackView
extends Node3D
## Draws the works railway: ballast, rails and wooden sleepers along every track the player laid, long timbers under
## turnouts, the point machine, buffer stops at dead ends, and the trains. Where a track crosses a road its rails lie
## level with the surface. Where everything is says RailNet.

const TIE := 0.62            ## from one sleeper to the next
const STEP := 1.5            ## metres between points of the drawn line, curves stay round
const LEVEL := 0.155         ## height of the rail heads in a road
const MODEL := {"loco": "locomotive", "box": "boxcar", "flat": "flatcar"}

var world: World
var sim: Sim
var _made := -1
var _track: Node3D
var _bed: ShaderMaterial
var _cars := {}              ## line id -> [car dictionaries]
var _pool := {}              ## model -> unused cars
var _cleared := {}           ## track id -> trees taken away


func attach(w: World) -> void:
	world = w
	sim = w.sim
	_made = -1


## Height of the rail heads at a point: on their ballast, or in the surface of a road they cross.
func head(p: Vector2) -> float:
	var y := world.land.over(p)
	var d := INF
	for r: Dictionary in sim.roads.values():
		if Geo.bounds(r.pts, 8.0).has_point(p):
			d = minf(d, Geo.distance_to_line(p, r.pts))
	return y + lerpf(LEVEL, RailNet.TOP, smoothstep(Geo.ROAD_W + 0.4, Geo.ROAD_W + 5.0, d))


func _point(p: Vector2) -> Vector3:
	return Vector3(p.x, head(p), p.y)


func update(k: float) -> void:
	if sim.rail.version != _made:
		_made = sim.rail.version
		_build()
	_draw_trains(k)


# ================================================================== tracks ==
func _build() -> void:
	if _track:
		_track.queue_free()
	_track = Node3D.new()
	add_child(_track)
	if _bed == null:
		_bed = Models.shader("bed", ["surf_c", "surf_n", "noise"])
	var woods := {}
	var keep := {}
	for t: Dictionary in sim.rail.tracks.values():
		var line := Geo.resample(t.pts, STEP)
		if line.size() < 2:
			continue
		var list := PackedVector3Array()
		for p in line:
			list.append(_point(p))
		var s := RailView.Strip.new()
		world.rail._lay(s, list, 0.0, true, 0.0)
		_show(s)
		_ties(t, woods)
		keep["track %d" % t.id] = _corridor(t.pts, 2.6)
		if not _cleared.has(t.id):
			_cleared[t.id] = true
			world.land.clear_line(t.pts, 14.0)   # a cleared strip on both sides, as along a real line
	_place_ties(woods)
	for n: Dictionary in sim.rail.nodes():
		if n.arms.size() == 3:
			_points(n)
		elif n.arms.size() == 1:
			_buffer(n)
	for k: String in world.land.keep_off.keys():   # no grass, shrubs or stones on the ballast
		if k.begins_with("track "):
			world.land.keep_off.erase(k)
	world.land.keep_off.merge(keep)
	world.ground_changed()


func _show(s: RailView.Strip) -> void:
	if s.v.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit(_bed)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track.add_child(mi)


static func _corridor(pts: PackedVector2Array, half: float) -> PackedVector2Array:
	var a := Way.offset(pts, half)
	var b := Way.offset(pts, -half)
	b.reverse()
	return a + b


## Tracks that meet this one at one of its ends, with that meeting point.
func _neighbours(t: Dictionary) -> Array:
	var out := []
	for o: Dictionary in sim.rail.tracks.values():
		if o.id == t.id:
			continue
		for e in [0, -1]:
			for f in [0, -1]:
				if (t.pts[e] as Vector2).distance_to(o.pts[f]) < RailNet.SAME:
					out.append([o, t.pts[e]])
	return out


## Wooden sleepers. Near a turnout the track with the lower number lies on long timbers that carry the other one too.
func _ties(t: Dictionary, into: Dictionary) -> void:
	var near := _neighbours(t)
	var l := Geo.length(t.pts)
	var s := TIE * 0.5
	while s < l:
		var p := Way.at(t.pts, s)
		var d := Way.dir(t.pts, s)
		var apart := INF
		var side := 0.0
		var skip := false
		for nb: Array in near:
			var o: Dictionary = nb[0]
			var joint: Vector2 = nb[1]
			if p.distance_to(joint) > 45.0:
				continue
			var q := Geo.closest_on_line(p, o.pts)
			if q.distance_to(joint) < 0.4:
				continue   # behind the joint
			var gap := q.distance_to(p)
			if gap < 2.95 and gap < apart:
				apart = gap
				side = signf(d.cross(q - p))
				skip = o.id < t.id
		if not skip:
			var wide := 1.0 if apart == INF else 1.0 + apart / 2.75
			var aside := 0.0 if apart == INF else side * apart * 0.5
			var at := _point(p)
			var dir := Vector3(d.x, 0, d.y)
			var out := Vector3(-d.y, 0, d.x)
			var b := Basis(out * wide, Vector3.UP, -dir)
			(into.get_or_add(Vector2i((p / 60.0).floor()), []) as Array).append(Transform3D(b, at + out * aside - Vector3(0, Rails.FOOT, 0)))
		s += TIE


func _place_ties(chunks: Dictionary) -> void:
	var far := BoxMesh.new()
	far.size = Vector3(2.75, 0.18, 0.25)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3a3029")
	m.roughness = 0.95
	far.material = m
	for k: Vector2i in chunks:
		var l: Array = chunks[k]
		var fine := Models.multi("rail_tie_wood", l, _track, false)
		fine.visibility_range_end = RailView.DETAIL
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = far
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, (l[i] as Transform3D).translated_local(Vector3(0, -0.13, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = fine.get_aabb()
		mi.visibility_range_begin = RailView.DETAIL
		mi.visibility_range_end = 700.0
		_track.add_child(mi)


## The point machine of a turnout beside the through track, on the side away from the branch.
func _points(n: Dictionary) -> void:
	var into := []
	for arm: Array in n.arms:
		into.append(-RailNet.outward(sim.rail.tracks[arm[0]].pts, arm[1]))
	var stem := 0
	var worst := INF
	for i in 3:
		var sum: float = into[i].dot(into[(i + 1) % 3]) + into[i].dot(into[(i + 2) % 3])
		if sum < worst:
			worst = sum
			stem = i
	var d: Vector2 = -into[stem]
	var a: Vector2 = into[(stem + 1) % 3]
	var b: Vector2 = into[(stem + 2) % 3]
	var branch := b if a.dot(d) > b.dot(d) else a
	var side := signf(d.cross(branch))
	var p: Vector2 = n.pos + d * 3.5
	var out := Vector3(-d.y, 0, d.x) * -side
	var xf := Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), _point(p) - Vector3(0, Rails.FOOT, 0))
	Models.multi("rail_switch", [xf], _track).visibility_range_end = 400.0


func _buffer(n: Dictionary) -> void:
	var arm: Array = n.arms[0]
	var o := RailNet.outward(sim.rail.tracks[arm[0]].pts, arm[1])
	var p: Vector2 = n.pos - o * 1.2
	var at := _point(p)
	var xf := Transform3D(Basis.looking_at(Vector3(o.x, 0, o.y), Vector3.UP), at)
	Models.multi("rail_buffer", [xf], _track).visibility_range_end = 500.0


# ================================================================== trains ==
func _car(id: String) -> Dictionary:
	var free: Array = _pool.get_or_add(id, [])
	if not free.is_empty():
		var old: Dictionary = free.pop_back()
		old.node.visible = true
		return old
	var n := Models.make(id)
	Models.coarse(n)
	add_child(n)
	return {"id": id, "node": n, "c": RailView.BOGIES[id]}


func _on(path: PackedVector2Array, s: float) -> Vector3:
	return _point(Way.at(path, s))


func _draw_trains(_k: float) -> void:
	for id: int in _cars.keys():
		if not sim.rail.lines.has(id):
			for c: Dictionary in _cars[id]:
				c.node.visible = false
				(_pool.get_or_add(c.id, []) as Array).append(c)
			_cars.erase(id)
	var eye := world.camera.global_position
	for l: Dictionary in sim.rail.lines.values():
		var list: Array = _cars.get_or_add(l.id, [])
		var want: Array = l.cars.map(func(c: String) -> String: return MODEL[c])
		if list.map(func(c: Dictionary) -> String: return c.id) != want:
			for c: Dictionary in list:
				c.node.visible = false
				(_pool.get_or_add(c.id, []) as Array).append(c)
			list.clear()
			for m: String in want:
				list.append(_car(m))
		var path: PackedVector2Array = l.path
		if path.size() < 2:
			continue
		var ahead := minf(float(l.s) + float(l.v) * sim.frac, float(l.goal)) - float(l.s) if l.state == "run" else 0.0
		for i in list.size():
			var c: Dictionary = list[i]
			var m := RailNet.middle(l, i) + ahead
			var a := _on(path, m + float(c.c))
			var b := _on(path, m - float(c.c))
			var node: Node3D = c.node
			node.visible = a.distance_to(eye) < 1400.0
			if node.visible:
				node.transform = Transform3D(Basis.looking_at(a - b), (a + b) * 0.5)
