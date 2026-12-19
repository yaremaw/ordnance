extends "res://tests/scenarios/look.gd"
## Which objects the triangles of a picture belong to: in view and in the shadow pass.

func info(vp: RID, kind: int) -> String:
	return "%d draws %dk" % [RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000]

func where(n: Node) -> String:
	var p := str(w.get_path_to(n)).split("/")
	var s_ := []
	for x in p:
		s_.append("*" if x.begins_with("@") else x)
	var par := n.get_parent()
	for q in w._views.values():
		if q.node.is_ancestor_of(n):
			return q.b.def_id + " " + str(n.name)
	return "/".join(s_)

func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
	var vp := sc._vp.get_viewport_rid()
	var seen := {}
	for v: Array in [["far", Vector2(-20, 0), 330.0, 0.5, 0.75], ["mid", Vector2(-60, -10), 150.0, 0.5, 0.7], ["near", Vector2(-40, 10), 70.0, 0.9, 0.6]]:
		var c: Node = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]; c.pitch = v[4]
		await t.wait(3.0)
		print("== ", v[0], "  view ", info(vp, 0), "   shadow ", info(vp, 1))
		var cam: Camera3D = sc._cam
		var pl := cam.get_frustum()
		var sum := {}
		var draws := {}
		var verts := {}
		var n := {}
		for g: GeometryInstance3D in w.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree(): continue
			var far_off := cam.global_position.distance_to(g.global_transform * g.get_aabb().get_center())
			if (g.visibility_range_begin > 0 and far_off < g.visibility_range_begin) or (g.visibility_range_end > 0 and far_off > g.visibility_range_end): continue
			var box := g.global_transform * g.get_aabb()
			var inside := true
			for p: Plane in pl:
				var far_ := box.position + Vector3(0.0 if p.normal.x > 0 else box.size.x, 0.0 if p.normal.y > 0 else box.size.y, 0.0 if p.normal.z > 0 else box.size.z)
				if p.is_point_over(far_): inside = false
			if not inside: continue
			var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D else null)
			if m == null: continue
			var k: int = 1
			if g is MultiMeshInstance3D:
				k = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
			var id := m.get_instance_id()
			if not seen.has(id):
				var tri := 0
				var ver := 0
				for i in m.get_surface_count():
					var a := m.surface_get_arrays(i)
					ver += a[0].size()
					tri += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[0].size()) / 3
				seen[id] = [tri, ver, m.get_surface_count()]
			var key: String = ["", "shadow+view ", "", "shadow only "][g.cast_shadow] + where(g)
			if g is MultiMeshInstance3D:
				key = key.split(" ")[0] + " MULTI " + m.resource_path.get_file().left(40) + " " + m.resource_name + " in " + str(g.get_parent().get_script().resource_path.get_file() if g.get_parent().get_script() else g.get_parent().name) + " tris " + str(seen[id][0])
			sum[key] = sum.get(key, 0) + seen[id][0] * k
			verts[key] = verts.get(key, 0) + seen[id][1] * k
			draws[key] = draws.get(key, 0) + seen[id][2]
			n[key] = n.get(key, 0) + k
		var keys := sum.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return draws[a] > draws[b])
		for k: String in keys.slice(0, 34):
			print("%5dk tri %5dk vert %3d draws %5d x  %s" % [sum[k] / 1000, verts[k] / 1000, draws[k], n[k], k])
