extends "res://tests/scenarios/logistics.gd"
## Writes everything that stands in a hall to a folder, for tools/blender/look.py. OUT=<folder> VIEWS=va,rs,sy WARM=<ticks>

var _ids := {}


func run(tree: SceneTree) -> void:
	Models.keep = true
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	s._refresh_topology()
	for x: Building in s.buildings.values():
		x.net = 0
	s.make_sandbox()
	s.set_recipe(b.va, "tank")
	b.va.retool = 0.0
	for i in int(OS.get_environment("WARM")):
		if i % 50 == 0:
			s.fill_stocks()
		s._tick(Sim.TICK)
	Game.speed = 1
	for k: String in OS.get_environment("VIEWS").split(",", false):
		var x: Building = b[k]
		w.camera.focus(x.center(), 70)
		w.cutaway = 1
		for i in 300:
			if i % 50 == 0:
				s.fill_stocks()
			await t.process_frame
		var al: AssemblyView = w._views[x.id].plant._line
		if al and OS.has_environment("TELL"):
			print(x.line, " p ", x.progress, " working ", x.working, " ", x.status)
			for c: Variant in al.cars:
				print("  ", c.key if c else "-", " ", c.node.position if c else "", " ", c.node.is_visible_in_tree() if c else "", " ", c.node.find_children("*", "MeshInstance3D", true, false).map(func(n: Node3D) -> String: return "%s %s %s" % [n.name, n.visible, n.mesh]) if c else "")
		_dump(x, k)
		if al:   # the moments of the cranes and of the carriages
			for p: float in [0.53, 0.62]:
				al.update(p)
				_dump(x, "%s%d" % [k, p * 100.0])


func _dump(x: Building, k: String) -> void:
	var out := OS.get_environment("OUT") + "/"
	var f := FileAccess.open(out + k + ".txt", FileAccess.WRITE)
	f.store_line("%f %f %f %f" % [x.center().x, x.center().y, x.center().z, x.yaw])
	for n: Node in w.find_children("*", "GeometryInstance3D", true, false):
		if not (n as Node3D).is_visible_in_tree() or w.land.is_ancestor_of(n):   # plants need the shaders of the game
			continue
		if n is MeshInstance3D and n.mesh:
			_row(f, out, n.mesh, n.global_transform, x)
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			if n.has_meta("xfs"):
				for xf: Transform3D in n.get_meta("xfs"):
					_row(f, out, n.multimesh.mesh, n.global_transform * xf, x)
	for id: String in w.fleet._kit:
		for part: String in w.fleet._kit[id]:
			var p: Dictionary = w.fleet._kit[id][part]
			for i in int(p.shown):
				_row(f, out, p.mm.mesh, p.xfs[i], x)


func _row(f: FileAccess, out: String, m: Mesh, xf: Transform3D, x: Building) -> void:
	if Geo.v2(xf.origin).distance_to(x.pos) > x.half.length() + 14.0 or not m is ArrayMesh or xf.basis.determinant() == 0.0 or m.get_aabb().size.x > 130.0:
		return
	if not _ids.has(m):
		_ids[m] = _ids.size()
		var g := FileAccess.open(out + "m%d.bin" % _ids[m], FileAccess.WRITE)
		g.store_32(m.get_surface_count())
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var d: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			g.store_32(v.size())
			g.store_32(c.size())
			g.store_32(d.size())
			g.store_buffer(v.to_byte_array())
			g.store_buffer(c.to_byte_array())
			g.store_buffer(d.to_byte_array())
	var q := xf.basis
	f.store_line("%d %f %f %f %f %f %f %f %f %f %f %f %f" % [_ids[m], q.x.x, q.y.x, q.z.x, xf.origin.x, q.x.y, q.y.y, q.z.y, xf.origin.y, q.x.z, q.y.z, q.z.z, xf.origin.z])
