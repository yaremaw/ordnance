extends "res://tests/scenarios/flora.gd"
## Where the time of a picture goes: at four heights every part of the world is hidden in turn, at a fixed resolution.
## Then how long the work after building something takes, and how many nodes there are.
const HEIGHTS := [["out", Vector2(-60, -20), 420.0, 0.5, 0.9], ["normal", Vector2(-165, 5), 150.0, 0.6, 0.75], ["plant", Vector2(-60, -60), 80.0, 0.6, 0.6], ["in", Vector2(-40, -205), 22.0, 0.3, 0.35]]


func parts() -> Dictionary:
	var l: Landscape = w.land
	var out := {"grass": [l.grass], "trees": [l.flora], "clutter": [l.clutter]}
	for n in l.get_children():
		if n is VisualInstance3D and not n is Light3D:
			var k := "land: other"
			if n.material_override == l.ground_mat: k = "ground"
			elif n.material_override == l.water_mat: k = "water"
			elif n is MultiMeshInstance3D: k = "land: %s" % ("fence" if n.multimesh.mesh == Models.mesh("works_fence") else "rocks" if n.multimesh.mesh == Models.mesh("rock") else "sleepers")
			out.get_or_add(k, []).append(n)
	for n in w.get_children():
		if n is Node3D and n != l and not n is Camera3D and n != w.camera:
			out.get_or_add("world: " + (n.get_script().get_global_name() if n.get_script() else n.get_class()), []).append(n)
	return out


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = int(OS.get_environment("Q")) if OS.has_environment("Q") else 2
	Settings.v.resolution = 1
	Settings.v.antialiasing = 4
	var start := Time.get_ticks_msec()
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	print("AUDIT loaded in %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var groups := parts()
	for v: Array in HEIGHTS:
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(3.5)
		print("AUDIT == %s: %d m away, script %.1f ms of a picture" % [v[0], c.dist, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		w.process_mode = Node.PROCESS_MODE_DISABLED
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		await ms(0.5)
		var all := await ms(1.5)
		var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("AUDIT    everything %.1f ms, %d draws, %d k triangles" % [all, draws, prims / 1000])
		w.land.sun.shadow_enabled = false
		var x := await ms(0.8)
		print("AUDIT    %-24s %5.1f ms  %4d draws  %5d k" % ["shadows", all - x, draws - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), (prims - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
		w.land.sun.shadow_enabled = true
		for n: Node3D in w.land.flora._shades: n.visible = false
		x = await ms(0.8)
		print("AUDIT    %-24s %5.1f ms  %4d draws  %5d k" % ["shadows of trees", all - x, draws - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), (prims - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
		for n: Node3D in w.land.flora._shades: n.visible = true
		for k: String in groups:
			var seen: Array = groups[k].filter(func(n: Node3D) -> bool: return n.visible)
			if seen.is_empty(): continue
			for n: Node3D in seen: n.visible = false
			x = await ms(0.8)
			var d := draws - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var p := prims - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			for n: Node3D in seen: n.visible = true
			if d > 0 or absf(all - x) > 0.6:
				print("AUDIT    %-24s %5.1f ms  %4d draws  %5d k" % [k, all - x, d, p / 1000])
		w.process_mode = Node.PROCESS_MODE_INHERIT
	w.process_mode = Node.PROCESS_MODE_DISABLED
	await t.wait(1.0)
	var eye: Vector3 = w.camera.global_position
	var step := func(what: Callable) -> void: for i in 6: what.call(eye + Vector3(5.0 * i, 0, 0))
	for k: Array in [["all of it at rest", func() -> void: w.land.set_focus(eye)], ["update_wear", func() -> void: w.land.update_wear(s)], ["clutter.arrange", func() -> void: w.land.clutter.arrange(s)],
			["trees at rest", func() -> void: w.land.flora.follow(eye)], ["clutter at rest", func() -> void: w.land.clutter.follow(eye)], ["grass at rest", func() -> void: w.land.grass.follow(eye)], ["grass, one look", func() -> void: w.land.grass._look()],
			["grass.set_mask", func() -> void: w.land.grass.set_mask(w.land._wear)],
			["grass, six steps of 5 m", step.bind(w.land.grass.follow)], ["grass, one look again", func() -> void: w.land.grass._look()], ["trees, six steps of 5 m", step.bind(w.land.flora.follow)], ["clutter, six steps of 5 m", step.bind(w.land.clutter.follow)],
			["trees, far jump", func() -> void: w.land.flora.follow(Vector3(100, 30, 100))], ["trees, back", func() -> void: w.land.flora.follow(eye)]]:
		var a := Time.get_ticks_usec()
		k[1].call()
		print("AUDIT %s: %.2f ms" % [k[0], (Time.get_ticks_usec() - a) / 1000.0])
	w.process_mode = Node.PROCESS_MODE_INHERIT
	print("AUDIT nodes %d, physics bodies %d, objects %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), tree.root.find_children("*", "CollisionObject3D", true, false).size(), Performance.get_monitor(Performance.OBJECT_COUNT)])
	print("AUDIT video memory %.0f MB (textures %.0f, buffers %.0f), memory %.0f MB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
