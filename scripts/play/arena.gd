class_name Arena
extends Node3D
## The solid world for soldiers, vehicles and shells. It exists only while somebody plays or drives a test.
## Layers: 1 world, 2 vehicles, 4 soldiers, 8 targets, 16 limits.

const NEAR := 95.0
const REACH := 45.0     ## metres around the land where one can still walk and drive, between the last real trees
const LIMITS := 16      ## layer of the walls that nobody sees

static var _solids := {}
static var _ground: ConcavePolygonShape3D
static var _course: ConcavePolygonShape3D
static var _hulls := {}     ## building -> shapes that are not boxes
static var _boxes := {}     ## size -> BoxShape3D

var world: World
var _built := {}            ## building id -> StaticBody3D
var _trunks: StaticBody3D
var _tree_of := {}          ## shape index -> [list entry, square]
var _scan := 0.0


static func solids() -> Dictionary:
	if _solids.is_empty():
		_solids = JSON.parse_string(FileAccess.get_file_as_string("res://assets/solids.json"))
	return _solids


func setup(w: World) -> void:
	world = w
	name = "Arena"
	# level building land is a plane of its own; hills and beach come from the terrain
	var land := StaticBody3D.new()
	land.collision_layer = 1
	land.collision_mask = 0
	land.set_meta("ground", true)
	if _ground == null:
		_ground = ConcavePolygonShape3D.new()
		_ground.set_faces(w.land.faces(Geo.LAND.grow(REACH + 24.0)))
	_add(land, _ground, Transform3D.IDENTITY)
	var beds := ConcavePolygonShape3D.new()   # the roads lie higher than the land
	var faces := w.roads.faces()
	if not faces.is_empty():
		beds.set_faces(faces)
		_add(land, beds, Transform3D.IDENTITY)
	add_child(land)
	add_child(_limits())
	_trunks = StaticBody3D.new()
	_trunks.collision_layer = 1
	_trunks.collision_mask = 0
	_trunks.set_meta("wood", true)
	add_child(_trunks)
	w.sim.building_removed.connect(_on_removed)


func _on_removed(b: Building) -> void:
	if _built.has(b.id):
		_built[b.id].queue_free()
		_built.erase(b.id)


static func _add(body: CollisionObject3D, shape: Shape3D, xf: Transform3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	body.add_child(c)
	return c


## Walls that only soldiers and vehicles feel: around the country, and in the lake where it gets deep.
static func _limits() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LIMITS
	body.collision_mask = 0
	var all := Geo.LAND.grow(REACH)
	for w: Array in [[Vector3.RIGHT, all.position.x], [Vector3.LEFT, -all.end.x], [Vector3.BACK, all.position.y], [Vector3.FORWARD, -all.end.y]]:
		var s := WorldBoundaryShape3D.new()
		s.plane = Plane(w[0], w[1])
		_add(body, s, Transform3D.IDENTITY)
	var deep := PackedVector3Array()
	for i in 480:
		var p := Geo.lake_point(TAU * i / 480.0, -7.5)
		var q := Geo.lake_point(TAU * (i + 1) / 480.0, -7.5)
		deep.append_array([Geo.v3(p, -8), Geo.v3(q, -8), Geo.v3(q, 4), Geo.v3(p, -8), Geo.v3(q, 4), Geo.v3(p, 4)])
	var lake := ConcavePolygonShape3D.new()
	lake.backface_collision = true
	lake.set_faces(deep)
	_add(body, lake, Transform3D.IDENTITY)
	return body


## Faces of a model without water and windows.
static func course_shape() -> ConcavePolygonShape3D:
	if _course == null:
		var f := PackedVector3Array()
		var m := Models.mesh("obstacle_course")
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if mat == Models.glass:
				continue
			var a := m.surface_get_arrays(i)
			for k: int in a[Mesh.ARRAY_INDEX]:
				f.append(a[Mesh.ARRAY_VERTEX][k])
		# the thin marker posts and stones beside the track give way
		var keep := PackedVector3Array()
		for k in range(0, f.size(), 3):
			if minf(absf(f[k].z), minf(absf(f[k + 1].z), absf(f[k + 2].z))) < 4.75 or (f[k + 1] - f[k]).cross(f[k + 2] - f[k]).length() > 1.2:
				keep.append_array([f[k], f[k + 1], f[k + 2]])
		f = keep
		_course = ConcavePolygonShape3D.new()
		_course.backface_collision = true
		_course.set_faces(f)
	return _course


static func building_body(def_id: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	if def_id == "obstacle_course":
		_add(body, course_shape(), Transform3D.IDENTITY)
		body.set_meta("ground", true)
		return body
	if not _hulls.has(def_id):
		_hulls[def_id] = []
		for e: Dictionary in solids().get(def_id, []):
			if e.has("h"):
				var s := ConvexPolygonShape3D.new()
				var pts := PackedVector3Array()
				for i in range(0, e.h.size(), 3):
					pts.append(Vector3(e.h[i], e.h[i + 1], e.h[i + 2]))
				s.points = pts
				_hulls[def_id].append([s, Transform3D.IDENTITY])
			else:
				var size := Vector3(maxf(0.1, e.b[3]), maxf(0.06, e.b[4]), maxf(0.1, e.b[5]))
				if not _boxes.has(size):
					var s := BoxShape3D.new()
					s.size = size
					_boxes[size] = s
				_hulls[def_id].append([_boxes[size], Transform3D(Basis(Vector3.UP, e.b[6]), Vector3(e.b[0], e.b[1], e.b[2]))])
	for x: Array in _hulls[def_id]:
		_add(body, x[0], x[1])
	if def_id in ["target_row", "blast_pit"]:
		body.set_meta("ground", true)
	return body


## Keeps everything around the player solid. At most one building per call, unless all is set.
func update(at: Vector3, all := false) -> void:
	for b: Building in world.sim.buildings.values():
		if _built.has(b.id) or b.distance(Geo.v2(at)) > NEAR:
			continue
		var body := building_body(b.def_id)
		var k := World.scale_of(b.def_id)
		body.transform = Transform3D(Basis(Vector3.UP, b.yaw), b.center())
		if k != 1.0:   # bodies cannot be scaled, their shapes can
			for c: CollisionShape3D in body.get_children():
				c.position *= k
				var s: Shape3D = c.shape.duplicate()
				if s is BoxShape3D:
					s.size *= k
				elif s is ConvexPolygonShape3D:
					var pts: PackedVector3Array = s.points
					for i in pts.size():
						pts[i] *= k
					s.points = pts
				c.shape = s
		body.set_meta("building", b.id)
		add_child(body)
		_built[b.id] = body
		if not all:
			break
	if at.distance_to(_tree_at) > 25.0:
		_tree_at = at
		_plant(at)


var _tree_at := Vector3.INF
var _trunk := CylinderShape3D.new()


## Trunks of the trees around the player.
func _plant(at: Vector3) -> void:
	for c in _trunks.get_children():
		_trunks.remove_child(c)
		c.queue_free()
	_trunk.radius = 0.28
	_trunk.height = 5.0
	var c0 := Vector2i((Geo.v2(at) / 10.0).floor())
	for y in range(c0.y - 6, c0.y + 7):
		for x in range(c0.x - 6, c0.x + 7):
			for t: FloraField.Plant in world.land.flora.plants.get(Vector2i(x, y), []):
				if not FloraRules.KINDS[t.kind].has("stem"):   # a bush
					continue
				_add(_trunks, _trunk, Transform3D(Basis.IDENTITY, Vector3(t.p.x, Geo.surface(t.p) + 2.4, t.p.y))).set_meta("tree", t)


## A heavy vehicle pushes over the trees in its way. Returns where one fell.
func fell(r: Rover) -> Array:
	var out := []
	if absf(r.speed) < 1.0:
		return out
	var ahead := r.global_transform * Vector3(0, 0, -(float(r.t.hull[3]) + 0.5) * signf(r.speed))
	for c: CollisionShape3D in _trunks.get_children():
		var p := c.position
		if Vector2(p.x - ahead.x, p.z - ahead.z).length() > 2.1:
			continue
		var t: FloraField.Plant = c.get_meta("tree")
		var xf := world.land.flora.transform_of(t)
		var mi := world.land.flora.single(t)
		world.land.flora.take(t)
		_trunks.remove_child(c)
		c.queue_free()
		mi.transform = xf
		add_child(mi)
		var dir := (-r.global_basis.z * signf(r.speed) + r.global_basis.x * randf_range(-0.4, 0.4)).normalized()
		var axis := Vector3.UP.cross(dir).normalized()
		var tw := mi.create_tween()
		tw.tween_method(func(a: float) -> void: mi.basis = Basis(axis, a) * xf.basis, 0.0, 1.5, 1.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_method(func(a: float) -> void: mi.basis = Basis(axis, a) * xf.basis, 1.5, 1.42, 0.18)
		tw.tween_property(mi, "position:y", -2.5, 6.0).set_delay(20.0)
		tw.tween_callback(mi.queue_free)
		r.apply_central_impulse(-r.linear_velocity * minf(r.mass * 0.12, 3500.0))
		out.append(Vector3(t.p.x, Geo.surface(t.p) + 0.5, t.p.y))
	return out
