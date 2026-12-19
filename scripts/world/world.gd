class_name World
extends Node3D
## Shows a Sim in 3D. Reads the simulation, never changes it.

const STATUS := {
	"no_power": ["power", Color("c8392b")], "no_workers": ["workers", Color("c8392b")], "no_input": ["box", Color("c98a12")],
	"no_road": ["road", Color("c8392b")], "no_money": ["money", Color("c8392b")], "paused": ["pause", Color("6c7680")],
	"broken": ["wrench", Color("c8392b")], "no_modules": ["production", Color("c8392b")], "no_plant": ["production", Color("c98a12")],
}
const WALKERS := 48

var sim: Sim
var land: Landscape
var camera: OrbitCamera
var fleet: FleetView     ## vehicles inside the plant
var yard: YardView       ## loading bays and section signs
var _yard_time := 0.0
var _hall_time := 0.0
var _round := 0
var show_status := true
var cutaway := 0         ## roofs: 0 open when the camera is near, 1 always open, 2 always closed
var field: FieldMode      ## somebody plays on the ground
var quiet := false        ## home screen: no sounds, no money labels
var selected := 0
var _views := {}       ## building id -> {b, node, aabb, smoke, spin, badge, status, since}
var roads: RoadView
var _cables: Node3D
var _fence: Node3D
var rail: RailView
var tracks: TrackView   ## the works railway of the player
var _floor_time := 0.0
var heavy: HeavyView
var _people: MultiMesh
var _walkers := []
var _pads := {}            ## building id -> grounds of its loading bays
var _marker: MeshInstance3D
var _wear_dirty := true
var _roads_dirty := true
var _lamps_dirty := false
var _cables_dirty := true
var _pipes_dirty := true
var pipes := PipeView.new()
var _show: RangeShow
static var _dot: Texture2D


func _init() -> void:
	land = Landscape.new()
	add_child(land)
	camera = OrbitCamera.new()
	add_child(camera)
	roads = RoadView.new()
	add_child(roads)
	fleet = FleetView.new()
	add_child(fleet)
	yard = YardView.new()
	rail = RailView.new()
	add_child(rail)
	tracks = TrackView.new()
	add_child(tracks)
	heavy = HeavyView.new()
	add_child(heavy)
	add_child(yard)
	add_child(pipes)


func attach(s: Sim) -> void:
	sim = s
	s.building_added.connect(_add_view.bind(true))
	s.building_removed.connect(_on_building_removed)
	s.power_changed.connect(func() -> void:
		_cables_dirty = true
		_lamps_dirty = true)
	s.roads_changed.connect(func(_lines: Array, _added: bool) -> void:
		_roads_dirty = true
		_wear_dirty = true)
	s.pipes_changed.connect(func() -> void: _pipes_dirty = true)
	s.building_changed.connect(func(b: Building) -> void:
		if _views.has(b.id):
			dress(_views[b.id].node, b))
	s.zone_changed.connect(func(_i: int) -> void: _build_fence())
	s.transport.bays_changed.connect(func() -> void:
		_roads_dirty = true
		_wear_dirty = true
		_pads = {})
	s.exploded.connect(_on_exploded)
	s.sold.connect(_on_sold)
	s.test_started.connect(_start_show)
	s.test_finished.connect(func(_r: Dictionary) -> void: _end_show())
	fleet.attach(self)
	yard.attach(self, fleet)
	heavy.attach(self, fleet)
	rail.attach(self)
	tracks.attach(self)
	s.rail.changed.connect(func() -> void: _wear_dirty = true)
	for b: Building in s.buildings.values():
		_add_view(b, false)
	s.building_added.connect(func(b: Building) -> void:
		if b.role == "rail_station":
			land.show_railway())
	if s.count_def("rail_station"):
		land.show_railway()
	_build_fence()
	_build_people()
	if not s.test.is_empty():
		_start_show()


func _on_exploded(p: Vector3, power: float) -> void:
	Fx.boom(self, p, power * 1.6)
	if not quiet:
		Sfx.play("boom")
		camera.shake(power, p)


# =============================================================== buildings ==
func _add_view(b: Building, animate: bool) -> void:
	var n := Models.make(b.def_id)
	n.position = b.center()
	n.rotation.y = b.yaw
	n.scale = Vector3.ONE * scale_of(b.def_id)
	add_child(n)
	var v := {"b": b, "node": n, "aabb": Models.aabb(n), "smoke": [], "spin": n.find_child("dish"), "badge": null,
		"status": "", "since": 0.0, "plant": null, "parked": []}
	if HallFloor.halls().has(b.def_id):
		v.plant = PlantView.new()
		v.plant.setup(b, n)
	else:
		Models.simple_shadow(n, b.def_id)
	Models.coarse(n)
	land.flora.garden(n, HallFloor.halls().get(b.def_id, []).filter(func(e: Dictionary) -> bool: return e.k == "plant"))
	dress(n, b)
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):   # the models say where their chimneys are
		if e.k == "smoke":
			var col := Color(0.9, 0.91, 0.92) if e.has("steam") else Color(0.5, 0.49, 0.48) if b.role == "foundry" else Color(0.74, 0.74, 0.75)
			v.smoke.append(Fx.chimney(n, Vector3(e.p[0], e.p[1], e.p[2]), col, float(e.r) * 1.7))
	if b.def.cat != "range" and b.role != "hq":
		v.badge = _badge(n, v.aabb.end.y + 3.5)
	_views[b.id] = v
	land.clear_building(b)
	_wear_dirty = true
	_roads_dirty = true
	_cables_dirty = true
	if animate:
		var full := n.scale
		n.scale = full * Vector3(1, 0.05, 1)
		var tw := n.create_tween()
		tw.tween_property(n, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.dust(self, b.center(), maxf(b.half.x, b.half.y) * 1.1)


## Shows what has been added to a building: its modernisations instead of the lawns they stand on, and the marks of its level.
static func dress(n: Node3D, b: Building) -> void:
	var parts := n.get_children()
	for p: Node in n.get_children():   # the parts of a model are one level further down than what the game adds
		if not p is PlantView:
			parts.append_array(p.get_children())
	for p: Node in parts:
		if not p is Node3D:
			continue
		var k := String(p.name)
		if k.begins_with("refit_"):
			p.visible = k.substr(6) in b.refits
		elif p.has_meta("bare"):
			p.visible = not p.get_meta("bare") in b.refits
		elif k == "lv2" or k == "lv3":
			p.visible = b.level >= int(k[2]) and not p.get_meta("lifted", false)


static func dot_texture() -> Texture2D:
	if _dot == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(30.5 - Vector2(x - 31.5, y - 31.5).length(), 0, 1)))
		img.generate_mipmaps()
		_dot = ImageTexture.create_from_image(img)
	return _dot


static func _sprite(px: float, priority: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.fixed_size = true
	s.pixel_size = px
	s.render_priority = priority
	return s


func _badge(parent: Node3D, h: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, h, 0)
	n.visible = false
	var bg := _sprite(0.00058, 10)
	bg.texture = dot_texture()
	bg.name = "disc"
	n.add_child(bg)
	var ic := _sprite(0.00019, 11)
	ic.name = "icon"
	n.add_child(ic)
	parent.add_child(n)
	return n


func _on_building_removed(b: Building) -> void:
	if _views.has(b.id):
		var n: Node3D = _views[b.id].node
		_views.erase(b.id)
		Fx.dust(self, b.center(), maxf(b.half.x, b.half.y))
		var tw := n.create_tween()
		tw.tween_property(n, "scale", n.scale * Vector3(1, 0.02, 1), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(n.queue_free)
	if selected == b.id:
		select(0)
	_wear_dirty = true
	_roads_dirty = true
	_cables_dirty = true


func _update_views(dt: float, k: float) -> void:
	for id: int in _views:
		var v: Dictionary = _views[id]
		var b: Building = v.b
		var st := "broken" if b.condition < 35.0 else b.status
		if st != v.status:
			v.status = st
			v.since = 0.0
		v.since += dt
		if v.badge:
			var on: bool = show_status and field == null and STATUS.has(st) and v.since > (30.0 if st == "no_input" else 1.5)
			if on and not v.badge.visible:
				v.badge.get_node("disc").modulate = STATUS[st][1]
				v.badge.get_node("icon").texture = Defs.icon(STATUS[st][0])
			v.badge.visible = on
		var busy: bool = b.status in ["ok", "low_power"]
		# the plume runs on and is only hidden: a freshly started emitter shows black puffs
		for p: CPUParticles3D in v.smoke:
			p.visible = busy or (p.visible and v.since < 4.0)
		if v.plant:
			var far := b.distance(Geo.v2(field._pos if field else camera.target))
			v.plant.want = far < 1.5 if field else cutaway == 1 or selected == id or (cutaway == 0 and camera.dist < (64.0 if v.plant.want else 55.0) and far < camera.dist * 0.6 + (10.0 if v.plant.want else 4.0))   # only close up (user, 2026-12-17)
			v.plant.update(dt, k, camera.dist < 240.0 and far < 220.0)
		if v.spin and busy:
			v.spin.rotate_y(dt * 0.8)


func select(id: int) -> void:
	selected = id
	if _marker:
		_marker.queue_free()
		_marker = null
	if id and sim.buildings.has(id):
		_marker = outline(sim.buildings[id].poly(1.2), Color(0.85, 0.9, 1.0, 0.75))
		add_child(_marker)


static func outline(p: PackedVector2Array, col: Color, w := 0.35) -> MeshInstance3D:
	var sk := Sketch.new()
	sk.line(p, w, col, 0.22, true)
	var mi := MeshInstance3D.new()
	mi.mesh = sk.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Every model has its real size now.
static func scale_of(_def_id: String) -> float:
	return 1.0


## Building under the mouse: tests real heights, so roofs can be clicked.
func building_under(screen: Vector2) -> Building:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	var best: Building = null
	var best_t := INF
	for id: int in _views:
		var v: Dictionary = _views[id]
		var b: Building = v.b
		var xf := Transform3D(Basis(Vector3.UP, b.yaw), b.center()).affine_inverse()
		var h: float = maxf(1.0, v.aabb.end.y * 0.82) if v.plant == null or v.plant.open < 0.5 else 2.0
		var hit: Variant = AABB(Vector3(-b.half.x, 0, -b.half.y), Vector3(b.half.x * 2, h, b.half.y * 2)).intersects_ray(xf * o, xf.basis * d)
		if hit != null and (xf * o).distance_squared_to(hit) < best_t:
			best_t = (xf * o).distance_squared_to(hit)
			best = b
	return best


# =========================================================== infrastructure ==
const PYLON_H := 11.6


## Height at which wires meet a building.
func _hook(id: int, p: Vector2) -> Vector3:
	if sim.pylons.has(id):
		return Geo.v3(sim.pylons[id].pos, PYLON_H)
	return Geo.v3(p, clampf(_views[id].aabb.end.y * scale_of(sim.buildings[id].def_id) * 0.72, 4.0, 9.5) if _views.has(id) else 5.0)


func _build_cables() -> void:
	if _cables:
		_cables.queue_free()
	_cables = Node3D.new()
	add_child(_cables)
	var dirs := {}
	for c: Dictionary in sim.cables.values():
		var d := (sim.node_pos(c.b) - sim.node_pos(c.a)).normalized()
		for e: int in [c.a, c.b]:
			if not dirs.has(e):
				dirs[e] = Vector2.ZERO
			dirs[e] += d if dirs[e].dot(d) >= 0.0 else -d
	var cross := {}  ## node -> direction of its cross arms
	var xfs := []
	for id: int in sim.pylons:
		var d: Vector2 = dirs.get(id, Vector2.RIGHT)
		d = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
		cross[id] = Vector3(-d.y, 0, d.x)
		xfs.append(Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Geo.v3(sim.pylons[id].pos)))
		land.clear_line(PackedVector2Array([sim.pylons[id].pos, sim.pylons[id].pos + Vector2(0.1, 0)]), 4.0)
	if not xfs.is_empty():
		Models.multi("pylon", xfs, _cables)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var fit := Beams.new()
	for c: Dictionary in sim.cables.values():
		var e := sim.cable_ends(c)
		land.clear_line(e, 2.5)
		var a := _hook(c.a, e[0])
		var b := _hook(c.b, e[1])
		var d := (e[1] - e[0]).normalized()
		var side := Vector3(-d.y, 0, d.x)
		var ra: Vector3 = cross.get(c.a, side)
		var rb: Vector3 = cross.get(c.b, side)
		if ra.dot(side) < 0.0:
			ra = -ra
		if rb.dot(side) < 0.0:
			rb = -rb
		for end: Array in [[c.a, a, ra], [c.b, b, rb]]:
			if sim.buildings.has(end[0]):  # bracket with insulators on the wall
				fit.beam(Vector3(end[1].x, 0.0, end[1].z), end[1] + Vector3(0, 0.5, 0), 0.26, 0.26, Beams.GALV, Beams.METAL)
				fit.beam(end[1] - end[2] * 1.3 + Vector3(0, -0.25, 0), end[1] + end[2] * 1.3 + Vector3(0, -0.25, 0), 0.16, 0.16, Beams.STEEL, Beams.METAL, Vector3.UP, true)
				for k: float in [-1.1, 0.0, 1.1]:
					fit.beam(end[1] + end[2] * k + Vector3(0, -0.2, 0), end[1] + end[2] * k + Vector3(0, 0.12, 0), 0.14, 0.14, Color("7a4534"), Beams.PLAIN, Vector3.UP, true)
		for k: float in [-1.0, 0.0, 1.0]:
			var p0 := a + ra * k * (2.0 if sim.pylons.has(c.a) else 1.1) + Vector3(0, 0.1, 0)
			var p1 := b + rb * k * (2.0 if sim.pylons.has(c.b) else 1.1) + Vector3(0, 0.1, 0)
			var sag := p0.distance_to(p1) * 0.03
			for j in 10:
				for t: float in [j / 10.0, (j + 1) / 10.0]:
					st.add_vertex(p0.lerp(p1, t) - Vector3(0, 4.0 * t * (1.0 - t) * sag, 0))
	if sim.cables.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.07, 0.075, 0.08, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cables.add_child(mi)
	if not fit.empty():
		var f := MeshInstance3D.new()
		f.mesh = fit.commit()
		_cables.add_child(f)


func _build_fence() -> void:
	_wear_dirty = true
	if _fence:
		_fence.queue_free()
		_fence = null
	if sim.zones.is_empty():
		return
	_fence = Node3D.new()
	add_child(_fence)
	var z: PackedVector2Array = sim.zones.values()[0]
	var hq := sim.first_role("hq")
	var home := hq.pos if hq else Geo.GLADE
	# the gate goes into the side that faces the plant
	var gate := Vector2.ZERO
	var best := INF
	for i in z.size():
		var m := (z[i] + z[(i + 1) % z.size()]) * 0.5
		if z[i].distance_to(z[(i + 1) % z.size()]) > 14.0 and Geo.shore(m) > 12.0 and Geo.hill(m) > 6.0 and m.distance_to(home) < best:
			best = m.distance_to(home)
			gate = m
	var xfs := []
	for i in z.size():
		var a := z[i]
		var b := z[(i + 1) % z.size()]
		var d := (b - a).normalized()
		var n := maxi(1, roundi(a.distance_to(b) / 4.0))
		var l := a.distance_to(b) / n
		for k in n:
			var p := a + d * l * (k + 0.5)
			if Geo.is_rough(p, 1.0) or p.distance_to(gate) < 3.2:
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, -d.angle()) * Basis().scaled(Vector3(l / 4.0, 1, 1)), Geo.v3(p)))
	Models.multi("fence", xfs, _fence, false)
	land.clear_poly(z)
	if best < INF:
		var c := Vector2.ZERO
		for p in z:
			c += p / z.size()
		var out := (gate - c).normalized()
		var g := Models.make("range_gate")
		g.position = Geo.v3(gate + out * 3.0 + Vector2(-out.y, out.x) * 6.5)
		g.rotation.y = atan2(out.x, out.y)
		if sim.building_at(gate + out * 3.0) == null:
			_fence.add_child(g)


## Forklifts at work in the houses near the camera. They come out to the bays, so they work under a closed roof too.
func _update_floors(k: float) -> void:
	FloorMap.sweep()
	_floor_time += k
	_round += 1
	var fresh := false   # the map of a floor takes some milliseconds, so one hall in each picture
	var target := Geo.v2(field._pos if field else camera.target)
	for id: int in _views:
		var v: Dictionary = _views[id]
		var b: Building = v.b
		if v.plant == null or not HallFloor.useful(b.def_id):
			continue
		var on: bool = b.distance(target) < 90.0 and (field != null or camera.dist < 150.0)
		if not on:
			if yard.floors.has(id):
				yard.floors[id].clear()
				yard.floors.erase(id)
			continue
		if not yard.floors.has(id) or yard.floors[id].is_old():
			if fresh:
				continue
			fresh = true
		if not yard.floors.has(id):
			yard.floors[id] = FloorView.new(b, fleet, yard)
		var f: FloorView = yard.floors[id]
		f.rest += k
		if f.rest < 0.3 and not fleet.sees(Geo.v2(b.center()), b.half.length() + 8.0):   # nobody sees it: now and then is enough
			continue
		if camera.dist > 115.0 and field == null and (_round + id) % 2 and f.is_settled():   # from afar every second time
			f.draw()
			continue
		f.update(f.rest, _floor_time)
		f.rest = 0.0


func _on_sold(pos: Vector3, amount: float) -> void:
	if quiet:
		return
	Sfx.play("cash", 0.5)
	var l := Label3D.new()
	l.text = "+" + Defs.money(amount)
	l.font = UiKit.font(true)
	l.font_size = 48
	l.outline_size = 14
	l.modulate = Color("d8f5c8")
	l.outline_modulate = Color("17361d")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0006
	l.position = Geo.v3(Geo.v2(pos).clamp(Geo.LAND.position + Vector2.ONE * 10.0, Geo.LAND.end - Vector2.ONE * 10.0), 8)
	add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", 18.0, 2.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(1.4)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.8).set_delay(1.4)
	tw.chain().tween_callback(l.queue_free)


# ================================================================== people ==
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0))


func _build_people() -> void:
	var xfs := []
	for i in WALKERS:
		xfs.append(HIDDEN)
		_walkers.append({"s": randf() * 50, "v": randf_range(1.1, 1.8) * (1 if i % 2 else -1), "off": randf_range(0.9, 2.2), "wait": randf() * 4})
	_people = Models.crowd(xfs, self)


## Nobody walks through a loading bay.
func _in_bay(b: Building, p: Vector3) -> bool:
	if not _pads.has(b.id):
		_pads[b.id] = sim.transport.all_bays().filter(func(y: Dictionary) -> bool: return y.b == b.id) \
			.map(func(y: Dictionary) -> PackedVector2Array: return sim.transport.pad(y))
	return _pads[b.id].any(func(q: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(Geo.v2(p), q))


## Workers stroll around the buildings that employ them.
func _update_people(step: float) -> void:
	var homes := []
	for b: Building in sim.buildings.values():
		if b.staffed > 0:
			homes.append(b)
	var n := mini(WALKERS, sim.busy_workers / 2)
	var turns := 2 if camera.dist > 60.0 and field == null else 1   # from a little farther away half of them in each picture
	for i in WALKERS:
		var w: Dictionary = _walkers[i]
		w.rest = w.get("rest", 0.0) + step
		if turns == 2 and (Engine.get_process_frames() + i) % 2:
			continue
		var dt: float = w.rest
		w.rest = 0.0
		if i >= n or homes.is_empty():
			_people.set_instance_transform(i, HIDDEN)
			continue
		var b: Building = homes[(i * 7) % homes.size()]
		var sx: float = b.half.x * 2.0 + w.off * 2
		var sz: float = b.half.y * 2.0 + w.off * 2
		var per := 2 * (sx + sz)
		if w.wait > 0.0:
			w.wait -= dt
		else:
			w.s = fposmod(w.s + w.v * dt, per)
			if randf() < dt * 0.06:
				w.wait = randf_range(1, 5)
		var s: float = fposmod(w.s, per)
		var p := Vector3.ZERO
		var d := Vector3.RIGHT
		if s < sx:
			p = Vector3(s, 0, 0)
		elif s < sx + sz:
			p = Vector3(sx, 0, s - sx)
			d = Vector3.BACK
		elif s < 2 * sx + sz:
			p = Vector3(sx - (s - sx - sz), 0, sz)
			d = Vector3.LEFT
		else:
			p = Vector3(0, 0, sz - (s - 2 * sx - sz))
			d = Vector3.FORWARD
		p = b.at(p.x - sx / 2, p.z - sz / 2, 0.05)
		d = d.rotated(Vector3.UP, b.yaw)
		if w.v < 0:
			d = -d
		if _in_bay(b, p):
			if w.get("free", 0) == b.id and w.wait <= 0.0:   # turns back at the line
				w.v = -w.v
				w.s = fposmod(s + w.v * 0.3, per)
				w.wait = 1.0
			else:
				w.free = 0
				w.s = s + 2.0
				_people.set_instance_transform(i, HIDDEN)
				continue
		else:
			w.free = b.id
		_people.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), p))
		_people.set_instance_custom_data(i, Color(w.off, 1.0 if w.wait <= 0.0 and dt > 0.0 else 0.0, 0.0, 1.0))


# =========================================================== proving ground ==
func _start_show() -> void:
	_end_show()
	_show = RangeShow.new()
	add_child(_show)
	_show.start(sim, self)


func _end_show() -> void:
	if _show:
		_show.finish()
		_show = null


var _follow := Vector3.INF   ## the camera rides along with a tested vehicle until the player moves it


func watch_test() -> void:
	if _show:
		if Game.speed > 1:   # soldiers and vehicles move in real time
			Game.set_speed(1)
		# stand behind the shooter and a little to the side, so both ends of the range are in view
		var d := _show.from - _show.to
		if d.length() < 4.0:
			d = _show.actors[0].position - _show.from
		camera.focus(_show.from.lerp(_show.to, 0.3), _show.reach * 1.15)
		camera.yaw = camera._yaw + angle_difference(camera._yaw, atan2(d.x, d.z) + 0.45)
		camera.pitch = 0.46
		if _show.base in ["rifle", "ammo", "shell", "howitzer", "spg"]:   # over the shoulder, the target ahead
			camera.focus(_show.from + (_show.to - _show.from).limit_length(9.0), 30.0 if _show.base in ["rifle", "ammo"] else 44.0)
			camera.pitch = 0.36
			if _show.base in ["rifle", "ammo"]:   # the shed must not hide the soldiers
				camera.yaw += 0.6
				camera.pitch = 0.42
		if _show._rover:
			camera.dist = 62.0
			camera.pitch = 0.5
			_follow = camera.target


# ==================================================================== frame ==
## For whoever changes what the ground looks like, for instance Landscape.keep_off.
func ground_changed() -> void:
	_wear_dirty = true


## Brings the picture up to date after building, one job per picture so that it does not stutter.
func _catch_up() -> void:
	if _roads_dirty:
		if sim._topology_dirty:
			sim._refresh_topology()
			return
		_roads_dirty = false
		_lamps_dirty = true
		_pipes_dirty = true
		roads.build(self)
	elif _cables_dirty:
		_cables_dirty = false
		_build_cables()
		_pipes_dirty = true
	elif _pipes_dirty:   # they climb over roads and bays, so these come first
		_pipes_dirty = false
		pipes.build(self)
	elif _wear_dirty:
		_wear_dirty = false
		land.update_wear(sim)
	elif _lamps_dirty:   # posts make room for loading bays and pylons
		_lamps_dirty = false
		roads.place_lamps()
	else:
		sim.transport.prepare(1200)


func _process(dt: float) -> void:
	if sim == null:
		return
	var k := dt * (Game.time_scale() if Game.sim == sim else 1.0)
	_catch_up()
	_update_views(dt, k)
	rail.update(k)
	tracks.update(k)
	_yard_time += k
	_hall_time += k
	if fleet.due():
		var turn := fleet.turn()
		fleet.begin()
		yard.refresh()
		fleet.update()
		if not fleet.mark(0):
			turn = FleetView.EVERYTHING
		if turn == FleetView.BAYS:
			fleet.jump(1)
		else:
			_update_floors(_hall_time)   # what they put down or take away is drawn by the bays in the same picture
			_hall_time = 0.0
			if not fleet.mark(1):
				turn = FleetView.EVERYTHING
		if turn != FleetView.HALLS:
			heavy.update(_yard_time)   # the crane lifts a gun off its platform before the platforms are drawn
			yard.update(_yard_time)
			fleet.mark(2)
			fleet.finish()
			_yard_time = 0.0
	_update_people(k)
	if _follow.is_finite():
		if _show == null or _show._rover == null or camera.target.distance_to(_follow) > 0.01:
			_follow = Vector3.INF
		else:
			var r := _show._rover
			var goal := r.global_position + (_show.to - r.global_position).limit_length(14.0 if _show._leg[0] < _show._route.size() - 1 else 34.0)
			camera.target = camera.target.lerp(Vector3(goal.x, 0, goal.z), 1.0 - exp(-dt * 2.0))
			_follow = camera.target
	if field:   # fixed, or shadows and grass would crawl whenever the view zooms for aiming
		land.set_shadow_reach(62.0 if field.seat else 38.0, 75.0)
	else:
		land.set_shadow_reach(camera.dist)
	land.set_focus(camera.global_position)
	Sfx.loop_level("ambient", clampf(camera.dist / 260.0, 0.25, 0.8))
	Sfx.loop_level("factory", clampf(1.1 - camera.dist / 130.0, 0.0, 0.7) if sim.busy_workers > 0 and k > 0.0 else 0.0)


func _exit_tree() -> void:
	FloorMap.finish_all()
