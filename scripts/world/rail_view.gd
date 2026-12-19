class_name RailView
extends Node3D
## Tracks, signals and trains. Where everything is says the simulation (Trains, Rails). The tracks are there from the first
## station on, before that only the overgrown bed of the old line.

const NEAR := 700.0          ## metres outside the land up to which the track has sleepers and fine rails
const TIE := 0.6             ## from one sleeper to the next
const DETAIL := 110.0        ## metres up to which sleepers have their clips and bolts
const RAIL := [[-0.075, 0.0], [-0.07, 0.02], [-0.011, 0.045], [-0.011, 0.135], [-0.037, 0.15], [-0.035, 0.178]]   ## one half of it
const BOGIES := {"locomotive": 4.3, "flatcar": 4.86, "boxcar": 5.0, "gondola": 4.325, "tankcar": 3.9}   ## from the middle
const MODEL := {"loco": "locomotive", "flat": "flatcar", "box": "boxcar", "gondola": "gondola", "tankcar": "tankcar"}
const DECK := 1.26           ## flat wagon, above the rail heads
const FLOOR := 1.28          ## covered wagon
const DOOR := 1.95           ## so far its doors slide
## Lenses of a signal: place above the rail foot, colour.
const LAMPS := {"green": [6.13, Color(0.1, 1.0, 0.55)], "yellow": [5.77, Color(1.0, 0.66, 0.08)], "red": [5.41, Color(1.0, 0.09, 0.04)], "yellow2": [4.47, Color(1.0, 0.66, 0.08)]}

var world: World
var sim: Sim
var _made := -1              ## version of the tracks that are drawn
var _track: Node3D
var _at_once := false
var _jobs: Array[Callable] = []   ## what is still to be laid, a piece in every picture
var _cars := {}              ## number of the train * 100 + place in it -> its nodes
var _round := 0
var _pool := {}              ## model -> the same, out of use
var _signals := {}           ## name -> {lamp: node}
var _points := []            ## blades: [node, way they move, track]
var _bed: ShaderMaterial


func attach(w: World) -> void:
	world = w
	sim = w.sim
	_made = -1
	_at_once = sim.count_def("rail_station") > 0


# ===================================================================== tracks ==
## Vertices of strips along a track.
class Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

	## mid: middle of the track at rail foot height, out: to its right side. section: [[offset, height], ...] from left to right.
	func sweep(mid: PackedVector3Array, out: PackedVector3Array, along: PackedFloat32Array, shift: float, section: Array, col: Color, ground := false) -> void:
		for k in section.size() - 1:
			var a: Array = section[k]
			var b: Array = section[k + 1]
			var up := Vector2(a[1] - b[1], b[0] - a[0]).normalized()
			var base := v.size()
			for j in mid.size():
				for e: Array in [a, b]:
					var p: Vector3 = mid[j] + out[j] * (shift + float(e[0]))
					p.y += e[1]
					if ground and (k == 0 and e == a or k == section.size() - 2 and e == b):   # the foot of the bed lies on the ground
						var h: float = mid[j].y - along[mid.size() + j]
						p = mid[j] + out[j] * (shift + signf(e[0]) * (absf(e[0]) + maxf(h, 0.0) * 1.7))
						p.y = along[mid.size() + j] - 0.04
					v.append(p)
					n.append((out[j] * up.x + Vector3(0, up.y, 0)).normalized())
					c.append(col)
					uv.append(Vector2(shift + e[0], along[j]))
				if j > 0:
					var q := base + j * 2
					i.append_array([q - 2, q + 1, q - 1, q - 2, q, q + 1])

	func commit(mat: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty():
			return m
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mat)
		return m


## Point of a track at the height of the rail heads.
func point(k: int, x: float) -> Vector3:
	var z := sim.trains.rails.track_z(k, x)
	return Vector3(x, sim.trains.rails.top(k, x) + world.land.over(Vector2(x, z)), z)


## Lays the stones and rails of one piece. list: points at the height of the rail heads. fine: rails with foot and web.
func _lay(s: Strip, list: PackedVector3Array, from: float, fine: bool, lower: float, bed := true, rails := [-1, 1]) -> void:
	var n := list.size()
	if n < 2:
		return
	var mid := PackedVector3Array()
	var out := PackedVector3Array()
	var along := PackedFloat32Array()
	var l := from
	for j in n:
		if j > 0:
			l += list[j].distance_to(list[j - 1])
		var d := list[mini(j + 1, n - 1)] - list[maxi(j - 1, 0)]
		d.y = 0.0
		d = d.normalized()
		mid.append(list[j] - Vector3(0, Rails.FOOT + lower, 0))
		out.append(Vector3(-d.z, 0, d.x))
		along.append(l)
	for j in n:   # height of the ground there
		along.append(world.land.over(Vector2(list[j].x, list[j].z)) if fine else list[j].y - Rails.TOP)
	if bed:
		var stones := mid.duplicate()
		for j in n:   # a low track beside the buildings lies deeper in its stones, or they would be under the ground
			stones[j].y += 0.05 * clampf((Rails.TOP - list[j].y + along[n + j]) / (Rails.TOP - Rails.LOW), 0.0, 1.0)
		s.sweep(stones, out, along, 0.0, [[-2.15, -0.3], [-1.75, -0.12], [-0.7, -0.1], [0.7, -0.1], [1.75, -0.12], [2.15, -0.3]], Color(0, 0.3 if lower == 0.0 else 0.75, 0), true)
	for r: int in rails:
		var w := r * Rails.GAUGE
		if fine:
			var right := RAIL.duplicate()
			right.reverse()
			right = right.map(func(p: Array) -> Array: return [-p[0], p[1]])
			s.sweep(mid, out, along, w, RAIL, Color(0.5, 0, 0))
			s.sweep(mid, out, along, w, right, Color(0.5, 0, 0))
		else:
			s.sweep(mid, out, along, w, [[-0.06, -0.05], [-0.04, 0.178]], Color(0.5, 0, 0))
			s.sweep(mid, out, along, w, [[0.04, 0.178], [0.06, -0.05]], Color(0.5, 0, 0))
		s.sweep(mid, out, along, w, [[-0.035, 0.178], [0.0, 0.181], [0.035, 0.178]], Color(1, 0, 0))


func _show_strip(s: Strip, to: Node3D) -> void:
	if s.v.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit(_bed)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)


## Lays everything anew. The old tracks stay until the new ones are complete.
func _build() -> void:
	var r := sim.trains.rails
	var old := _track
	_track = Node3D.new()
	_track.visible = false
	add_child(_track)
	if _bed == null:
		_bed = Models.shader("bed", ["surf_c", "surf_n", "noise"])
	_signals = {}
	_points = []
	_jobs = []
	var l := Geo.LAND.position.x - NEAR
	var e := Geo.LAND.end.x + NEAR
	for i in ceili((e - l) / 120.0):
		_jobs.append(_piece.bind(l + i * 120.0, minf(l + (i + 1) * 120.0, e)))
	for side in 2:
		_jobs.append(_far.bind([-Geo.RAIL_END, e][side], [l, Geo.RAIL_END][side]))
	_jobs.append(_spur)
	_jobs.append(func() -> void:
		_turnout(r.west, 1.0, 1)
		_turnout(r.east, -1.0, 1)
		_turnout(r.stable_east(), -1.0, 2)
		_signal("home", 0, r.home, 2.9)
		_signal("far", 0, r.home - 600.0, 2.9)
		_signal("start", 1, r.sx + 92.0, -2.65)
		_signal("main", 0, r.sx + 92.0, -2.65))
	_jobs.append(_beside)
	_jobs.append(_clear)
	_jobs.append(func() -> void:
		_track.visible = true
		if old:
			old.queue_free())
	if old == null and _at_once:   # behind the cover while a game starts
		while not _jobs.is_empty():
			(_jobs.pop_front() as Callable).call()


## The line far away, without sleepers.
func _far(x: float, end: float) -> void:
	while x < end - 1.0:
		var to := minf(x + 1120.0, end)
		var s := Strip.new()
		var list := PackedVector3Array()
		var q := x
		while q < to:
			list.append(point(0, q))
			q += 14.0
		list.append(point(0, to))
		_lay(s, list, x, false, 0.0)
		_show_strip(s, _track)
		x = to


## A piece near the plant, so short that the camera can leave it out.
func _piece(a: float, b: float) -> void:
	var r := sim.trains.rails
	var s := Strip.new()
	var ties := {}
	var woods := {}
	var fine := b > r.west - 160.0 and a < r.east + 160.0
	for k in 3:
		var reach := r.reach(k)
		var from := maxf(a, reach.x)
		var to := minf(b, reach.y)
		if from < to:
			_lay(s, _line(k, from, to, 3.0 if fine else 5.0), from, fine, 0.0 if k == 0 else 0.013)
			_ties(k, from, to, ties, woods)
	_show_strip(s, _track)
	_place_ties("rail_tie", ties, Color("67635a"), Vector3(2.7, 0.18, 0.24))
	_place_ties("rail_tie_wood", woods, Color("3a3029"), Vector3(2.75, 0.18, 0.25))


## Into the engine shed.
func _spur() -> void:
	var spur := sim.trains.rails.spur()
	if spur.is_empty():
		return
	var woods := {}
	var list := PackedVector3Array()
	for p: Array in spur:
		list.append(Vector3(p[0], p[2], p[1]))
	var s := Strip.new()
	_lay(s, list.slice(5), list[0].x, true, 0.02, false)
	_lay(s, list.slice(5, 28), list[0].x, true, 0.02, true, [])
	_show_strip(s, _track)
	for j in range(8, 27):
		for h in 3:
			_tie(woods, list[j].lerp(list[j + 1], h / 3.0), list[j + 1] - list[j], 1.0, 0.0)
	_place_ties("rail_tie_wood", woods, Color("3a3029"), Vector3(2.75, 0.18, 0.25))


func _line(k: int, from: float, to: float, step := 3.0) -> PackedVector3Array:
	var list := PackedVector3Array()
	var x := from
	while x < to - 0.5:
		list.append(point(k, x))
		x += step
	list.append(point(k, to))
	return list


func _tie(into: Dictionary, p: Vector3, dir: Vector3, wide: float, aside: float) -> void:
	dir.y = 0.0
	dir = dir.normalized()
	var out := Vector3(-dir.z, 0, dir.x)
	var b := Basis(out * wide, Vector3.UP, -dir)
	(into.get_or_add(int(floorf(p.x / 60.0)), []) as Array).append(Transform3D(b, p + out * aside - Vector3(0, Rails.FOOT, 0)))


## Sleepers. Where two tracks come together long timbers lie under both.
func _ties(k: int, from: float, end: float, ties: Dictionary, woods: Dictionary) -> void:
	var r := sim.trains.rails
	var x := from
	while x < end:
		var p := point(k, x)
		var dir := point(k, x + 1.0) - p
		var apart := 100.0
		var first := true   ## of the tracks that come together here it has the lowest number: its timbers carry the others
		for o in 3:
			var w := r.reach(o)
			if o != k and x >= w.x and x <= w.y:
				var d := r.track_z(o, x) - p.z
				if absf(d) < 2.95 and o < k:
					first = false
				if absf(d) < absf(apart):
					apart = d
		if absf(apart) < 2.95:
			if first:   # one long timber under both, never two sleepers on top of each other
				_tie(woods, p, dir, 1.0 + absf(apart) / 2.75, apart * 0.5)
		elif k == 0:
			_tie(ties, p, dir, 1.0, 0.0)
		else:
			_tie(woods, p, dir, 1.0, 0.0)
		x += TIE * dir.normalized().x


func _place_ties(id: String, chunks: Dictionary, col: Color, size: Vector3) -> void:
	var far := BoxMesh.new()
	far.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	far.material = m
	for k: int in chunks:
		var l: Array = chunks[k]
		var fine := Models.multi(id, l, _track, false)
		fine.visibility_range_end = DETAIL
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = far
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, (l[i] as Transform3D).translated_local(Vector3(0, -0.04 - size.y * 0.5, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = fine.get_aabb()   # both change places at the same moment
		mi.visibility_range_begin = DETAIL
		mi.visibility_range_end = 620.0
		_track.add_child(mi)


## Blades that move over, check rails beside the frog and the machine. way: 1 the tracks part towards the east, -1 towards the west.
func _turnout(x: float, way: float, k: int) -> void:
	var node := Node3D.new()
	_track.add_child(node)
	var s := Strip.new()
	var list := PackedVector3Array()
	for i in 6:
		list.append(point(k, x + way * (3.0 + i * 2.0)) + Vector3(0, 0.004, 0))
	if way < 0.0:
		list.reverse()
	_lay(s, list, list[0].x, true, 0.0, false)
	_show_strip(s, node)
	var side := signf(point(k, x + way * 30.0).z - point(0, x + way * 30.0).z)
	_points.append([node, side, x, k])
	var g := Strip.new()   # check rails, opposite of the frog on both tracks
	for t: int in [0, k]:
		var l := _line(t, x + way * 25.0 - 2.5, x + way * 25.0 + 2.5)
		var outer := side if t != 0 else -side
		var mid := PackedVector3Array()
		for p in l:
			mid.append(p - Vector3(0, 0, -outer * (Rails.GAUGE - 0.1)))
		_lay(g, mid, l[0].x, true, 0.0, false, [0])
	_show_strip(g, _track)
	var p := point(0, x + way * 3.5)
	var d := (point(0, x + way * 4.5) - p) * way
	var out := Vector3(-d.z, 0, d.x).normalized() * -side
	var xf := Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), p - Vector3(0, Rails.FOOT, 0))
	Models.multi("rail_switch", [xf], _track).visibility_range_end = 400.0


func _signal(name_: String, k: int, x: float, aside: float) -> void:
	var p := point(k, x)
	var d := (point(k, x + 1.0) - p).normalized()
	var n := Models.make("rail_signal")
	n.position = p + Vector3(-d.z, 0, d.x) * aside - Vector3(0, sim.trains.rails.top(k, x), 0)
	n.rotation.y = -Vector2(d.x, d.z).angle() - PI / 2
	_track.add_child(n)
	var lamps := {}
	for id: String in LAMPS:
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.1
		m.height = 0.12
		m.radial_segments = 12
		m.rings = 5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = LAMPS[id][1]
		mat.emission_enabled = true
		mat.emission = LAMPS[id][1]
		mat.emission_energy_multiplier = 3.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material = mat
		mi.mesh = m
		mi.position = Vector3(0, LAMPS[id][0], 0.26)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		n.add_child(mi)
		lamps[id] = mi
	_signals[name_] = lamps


## Telegraph line, kilometre posts, buffer stop, wagons that wait on the stabling road, the engine in its shed.
func _beside() -> void:
	var r := sim.trains.rails
	var x := Geo.LAND.position.x - NEAR + 100.0
	var poles := []
	var tops := []
	while x < Geo.LAND.end.x + NEAR - 100.0:
		var p := point(0, x)
		var d := (point(0, x + 1.0) - p).normalized()
		var out := Vector3(d.z, 0, -d.x)
		var aside := 8.0 + Rails.GAP * smoothstep(r.stable_west() - 120.0, r.stable_west() - 20.0, x) * (1.0 - smoothstep(r.stable_east(), r.stable_east() + 100.0, x))
		var xf := Transform3D(Basis(out, Vector3.UP, -d), p + out * aside - Vector3(0, Rails.TOP, 0))
		poles.append(xf)
		tops.append(xf)
		x += 48.0
	for i in ceili(poles.size() / 8.0):
		Models.multi("rail_pole", poles.slice(i * 8, i * 8 + 8), _track).visibility_range_end = 900.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_LINES)
		for j in range(i * 8, mini(i * 8 + 8, poles.size() - 1)):
			for q: Vector2 in [Vector2(-0.95, 7.46), Vector2(-0.4, 7.46), Vector2(0.4, 7.46), Vector2(0.95, 7.46), Vector2(-0.95, 6.76), Vector2(0.95, 6.76)]:
				var a: Vector3 = poles[j] * Vector3(q.x, q.y, -0.1)
				var b: Vector3 = poles[j + 1] * Vector3(q.x, q.y, -0.1)
				for h in 6:
					for u: float in [h / 6.0, (h + 1) / 6.0]:
						st.add_vertex(a.lerp(b, u) - Vector3(0, 2.6 * u * (1.0 - u), 0))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("3b3a36")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		st.set_material(m)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 260.0
		_track.add_child(mi)
	var posts := []
	for km: float in [-960.0, 40.0, 1040.0]:
		if absf(km - r.sx) < 75.0:
			km = r.sx + 110.0
		var p := point(0, km)
		posts.append(Transform3D(Basis(Vector3.UP, -Geo.rail_dir(km).angle()), p + Vector3(0, -Rails.TOP, -2.65)))
	Models.multi("rail_km", posts, _track).visibility_range_end = 300.0
	var w := r.stable_west()
	var p := point(2, w + 1.0)
	var d := (point(2, w + 2.0) - p).normalized()
	Models.multi("rail_buffer", [Transform3D(Basis(Vector3(d.z, 0, -d.x), Vector3.UP, d), p)], _track)
	var at := w + 3.0
	for id: String in ["gondola", "boxcar", "tankcar", "gondola"]:
		var half: float = Rails.LENGTH[{"boxcar": "box"}.get(id, id)] * 0.5
		at += half
		var c := _car(id)
		_stand(c, point(2, at + c.c), point(2, at - c.c), 0.0)
		at += half + 0.05
		remove_child(c.node)
		_track.add_child(c.node)
	if not r.shed.is_empty():
		var l := r.spur()
		var c := _car("locomotive")
		var of := func(i: int) -> Vector3: return Vector3(l[i][0], l[i][2], l[i][1])
		_stand(c, of.call(37), (of.call(33) as Vector3).lerp(of.call(32), 0.3), 0.0)
		remove_child(c.node)
		_track.add_child(c.node)


## Trees and grass make room.
func _clear() -> void:
	var r := sim.trains.rails
	var x := r.west - Rails.SWING
	var end := r.east + Rails.SWING
	var north := PackedVector2Array()
	var south := PackedVector2Array()
	while x < end + 20.0:
		var z := r.main_z(x)
		var two := r.track_z(2, x) if x > r.stable_west() - 6.0 and x < r.stable_east() else z
		north.append(Vector2(x, minf(z, two)))
		south.append(Vector2(x, maxf(z, r.track_z(1, x))))
		world.land.clear_line(PackedVector2Array([north[-1], south[-1]]), 12.5)
		x += 10.0
	var box := PackedVector2Array()
	for p in north:
		box.append(p + Vector2(0, -2.7))
	for i in range(south.size() - 1, -1, -1):
		box.append(south[i] + Vector2(0, 2.7))
	world.land.keep_off["railway"] = box
	world.ground_changed()


# ===================================================================== trains ==
func _car(id: String) -> Dictionary:
	var free: Array = _pool.get_or_add(id, [])
	if not free.is_empty():
		var old: Dictionary = free.pop_back()
		old.node.visible = true
		return old
	var n := Models.make(id)
	Models.coarse(n)
	add_child(n)
	var c := {"id": id, "node": n, "c": BOGIES[id], "bogies": [], "roll": [], "sprung": [], "doors": [], "open": 0.0, "load": "", "cargo": null, "odo": [0, 0], "sway": 0.0, "s": INF, "road": 1, "far": false}
	for m: Node3D in n.find_children("*", "MeshInstance3D", true, false):
		var name_ := String(m.name)
		if name_.begins_with("bogie_"):
			c.bogies.append([m, m.position, 1.0 if name_ == "bogie_a" else -1.0])
			c.roll.append_array(Models.rolling(m.get_parent() if m.get_parent() != n and String(m.get_parent().name).begins_with("bogie_") else m))
			(m as MeshInstance3D).visibility_range_end = 900.0
		elif name_.begins_with("door_"):
			c.doors.append([m, m.position, 1.0 if name_ == "door_a" else -1.0])
		elif m.get_parent() == n or name_ in ["body", "load"]:
			c.sprung.append([m, m.position])
	return c


## Puts a wagon on two points of the track, the front one first. roll: metres that its wheels have turned.
func _stand(c: Dictionary, front: Vector3, back: Vector3, roll: float, bend := [Vector3.ZERO, Vector3.ZERO]) -> void:
	var n: Node3D = c.node
	var b := Basis.looking_at(front - back)
	n.transform = Transform3D(b, (front + back) * 0.5)
	var lean := Basis(Vector3(0, 0, 1), c.sway)
	for m: Array in c.sprung:
		m[0].transform = Transform3D(lean, lean * m[1])
	for m: Array in c.doors:
		m[0].transform = Transform3D(lean, lean * (m[1] + Vector3(0, 0, -m[2] * DOOR * smoothstep(0.0, 1.0, c.open))))
	if c.cargo:
		c.cargo.transform = Transform3D(lean * c.cargo.get_meta("turn", Basis.IDENTITY), lean * Vector3(0, DECK, 0))
	for m: Array in c.bogies:
		var d: Vector3 = bend[0 if m[2] > 0.0 else 1]
		m[0].rotation.y = 0.0 if d == Vector3.ZERO else (b.inverse() * d).signed_angle_to(Vector3(0, 0, -1), Vector3.DOWN)
	if roll == INF:
		return
	for mi: MeshInstance3D in c.roll:
		mi.set_instance_shader_parameter("roll", roll)


func _put(c: Dictionary, key: String) -> void:
	if c.load == key:
		return
	c.load = key
	if c.cargo:
		c.cargo.queue_free()
		c.cargo = null
	if key != "":
		c.cargo = Models.make(Defs.model_of(key), Defs.paint_of(key))
		if Fleet.is_gun(key):   # travels with the barrel over the trails
			(c.cargo.find_child("body") as Node3D).rotation.y = PI
		c.node.add_child(c.cargo)
	c.s = INF


## Where wagon i of the train at the station stands: its middle at the height of the rail heads, looking ahead.
func wagon(i: int) -> Transform3D:
	var t: Dictionary = sim.train
	var m := Trains.middle(t, i + 1) + float(t.v[i + 1]) * sim.frac
	var c: float = BOGIES[MODEL[t.cars[i]]]
	var a := _on(t, m + c)
	var b := _on(t, m - c)
	return Transform3D(Basis.looking_at(a - b), (a + b) * 0.5)


func _on(t: Dictionary, s: float) -> Vector3:
	var p := sim.trains.rails.at(int(t.road), s)
	if absf(p.x - 240.0) > 830.0:   # the land itself is level
		p.y += world.land.over(Vector2(p.x, p.z))
	return p


func update(k: float) -> void:
	var tr := sim.trains
	_round += 1
	if _round % 12 == 1:
		tr.prepare()
	if not tr.rails.open:
		return
	if _made != tr.version:
		_made = tr.version
		_build()
	if not _jobs.is_empty():
		(_jobs.pop_front() as Callable).call()
	var eye := world.camera.global_position
	var view := get_viewport().get_camera_3d()
	if view:
		eye = view.global_position
	var used := {}
	var loco := [INF, 0.0, 0.0]   # the closest engine: distance, speed, notch
	for t: Dictionary in tr.all():
		var front: float = t.s
		for i in t.v.size():
			var id: String = "locomotive" if i == 0 else MODEL[t.cars[i - 1]]
			var key: int = int(t.get("no", 0)) * 100 + i
			if _cars.has(key) and _cars[key].id != id:
				_store(key)
			if not _cars.has(key):
				_cars[key] = _car(id)
			used[key] = true
			var long := Trains.length_of(t, i)
			_draw(_cars[key], t, i, front - long * 0.5, eye, k)
			front -= long + (float(t.g[i]) if i < t.g.size() else 0.0)
		var d := eye.distance_to(_cars[int(t.get("no", 0)) * 100].node.position)
		if d < loco[0]:
			loco = [d, absf(t.v[0]), float(t.notch)]
	if _cars.size() > used.size():
		for key: int in _cars.keys():
			if not used.has(key):
				_store(key)
	_update_signals(k)
	_listen(eye, loco)


## Out of use, until a wagon of this kind is needed again.
func _store(key: int) -> void:
	var c: Dictionary = _cars[key]
	_cars.erase(key)
	c.node.visible = false
	c.s = INF
	c.open = 0.0
	_put(c, "")
	_pool[c.id].append(c)


## mid: its middle in metres along the route.
func _draw(c: Dictionary, t: Dictionary, i: int, mid: float, eye: Vector3, k: float) -> void:
	var v: float = t.v[i]
	var s := mid + v * sim.frac
	if i > 0:
		var w := i - 1
		var busy: bool = not t.job.is_empty() and int(t.job.w) == w
		_put(c, t.put[w] if t.cars[w] == "flat" and not busy else "")
		if t.cars[w] == "box":
			var wide: bool = t.state == "load" and t.put[w] != ""
			if wide or c.open > 0.0:
				c.open = move_toward(c.open, 1.0 if wide else 0.0, k * 0.55)
				c.s = INF
	if absf(s - c.s) < 0.001 and c.road == t.road:
		return
	if c.far and c.s != INF and (_round + i) % 3:   # a step of less than two points on the screen
		return
	c.s = s
	c.road = t.road
	var f := _on(t, s + c.c)
	var b := _on(t, s - c.c)
	var off := eye.distance_to(f)
	var near := off < 320.0
	c.far = off > 1100.0
	var bend := [Vector3.ZERO, Vector3.ZERO]
	if off < 160.0:
		bend = [_on(t, s + c.c + 1.0) - _on(t, s + c.c - 1.0), _on(t, s - c.c + 1.0) - _on(t, s - c.c - 1.0)]
	if near:
		for e in 2:   # over the joints, every 25 m
			var n := floori((s + (c.c if e == 0 else -c.c)) / 25.0)
			if n != c.odo[e]:
				if absf(v) > 0.8 and not world.quiet and absi(n - c.odo[e]) == 1:
					var d := eye.distance_to(f if e == 0 else b)
					Sfx.play("joint", clampf(14.0 / (d + 14.0), 0.0, 1.0) * clampf(absf(v) / 12.0, 0.15, 0.8), 0.08)
				c.odo[e] = n
		var rock := minf(absf(v) / 14.0, 1.0) * (0.006 if i == 0 else 0.009)
		c.sway = (sin(s * 0.21 + i * 1.7) * 0.7 + sin(s * 0.53 + i) * 0.3) * rock
	_stand(c, f, b, s if near else INF, bend)


## Crates beside the open doors of the covered wagons, half hidden by the wall. Called while the goods of the plants are drawn.
func goods() -> void:
	var t: Dictionary = sim.train
	if not t.has("s") or t.state != "load" and t.state != "out":
		return
	for i in t.cars.size():
		var c: Dictionary = _cars.get(int(t.get("no", 0)) * 100 + i + 1, {})
		if t.cars[i] != "box" or t.put[i] == "" or c.is_empty() or c.open < 0.02:
			continue
		var n := 2
		if not t.job.is_empty() and int(t.job.w) == i:
			n = int(2.0 * float(t.job.t) / float(t.job.time))
		for j in n:
			world.fleet.goods(t.put[i], c.node.transform * Transform3D(Basis.IDENTITY, Vector3(0.1, FLOOR, [-2.4, 2.4][j])))


func _update_signals(k: float) -> void:
	var on := sim.trains.lights()
	for id: String in _signals:
		var l: Dictionary = _signals[id]
		var show_: String = on.get(id, "red")
		l.green.visible = show_ == "green"
		l.yellow.visible = show_ in ["yellow", "two_yellow"]
		l.yellow2.visible = show_ == "two_yellow"
		l.red.visible = show_ == "red"
	for p: Array in _points:   # the blades lie against the rail of the track that is set
		var set_: bool = p[3] == 1 and sim.train.get("state", "away") in ["in", "load", "out"]
		p[0].position.z = move_toward(p[0].position.z, 0.0 if set_ else p[1] * 0.11, k * 0.06)


func _listen(eye: Vector3, loco: Array) -> void:
	var l: Array = sim.trains.events
	sim.trains.events = []
	if world.quiet:
		return
	var near := clampf(45.0 / (loco[0] + 45.0) - 0.08, 0.0, 1.0)
	Sfx.machine("diesel", near * (0.45 + 0.4 * loco[2]), 0.72 + 0.4 * loco[2] + minf(loco[1], 15.0) * 0.006)
	for e: Array in l:
		var c: Dictionary = _cars.get(int(e[1].get("no", 0)) * 100 + int(e[2]), {})
		if c.is_empty():
			continue
		var d := eye.distance_to(c.node.position)
		match e[0]:
			"knock":
				Sfx.play("coupler", clampf(30.0 / (d + 30.0), 0.0, 1.0) * clampf(0.25 + e[3] * 1.2, 0.0, 0.9), 0.1)
			"horn":
				Sfx.play("horn", clampf(260.0 / (d + 260.0), 0.0, 1.0) * 0.6 * e[3], 0.0)
			"air":
				Sfx.play("brake_air", clampf(28.0 / (d + 28.0), 0.0, 1.0) * 0.6, 0.06)
