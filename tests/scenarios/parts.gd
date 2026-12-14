extends Node
func run(t: SceneTree) -> void:
	for id in Defs.BUILDINGS:
		var n: Node3D = Models.make(id)
		var o: String = id + ": "
		for m: Node3D in n.find_children("*","MeshInstance3D",true,false):
			var c := 0
			for i in m.mesh.get_surface_count(): c += m.mesh.surface_get_array_index_len(i) / 3
			o += "%s %d, " % [m.name, c]
		n.free()
		print(o)
	var t0 := Time.get_ticks_usec()
	var f: PackedVector3Array = Models.mesh("hq").get_faces()
	var t1 := Time.get_ticks_usec()
	var s := ConcavePolygonShape3D.new()
	s.set_faces(f)
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = s; b.add_child(c); t.root.add_child(b)
	print(f.size() / 3, " faces ", t1 - t0, " us, shape ", Time.get_ticks_usec() - t1)
	await t.process_frame
