extends "res://tests/scenarios/field.gd"
## Frame rate on foot and in the tank, standing, running and turning. No pictures while it counts.
func pace(name_: String, each := Callable()) -> void:
	await secs(2.0, each)
	var l: Array[float] = []
	var a := Time.get_ticks_usec()
	var last := a
	while last - a < 5000000:
		if each.is_valid():
			each.call()
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
	l.sort()
	var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
	print("FOOT %-16s %4.1f fps, median %.1f ms, slowest of 20: %.1f, worst %.0f, %d k triangles  %s" % [name_, l.size() / 5.0, l[l.size() / 2], l[int(l.size() * 0.95)], l[-1], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, sc._fast.size if sc.is_fast() else sc._vp.size])


func run(tree: SceneTree) -> void:
	load_demo()
	await enter(tree)
	w.land.clock = 0.4
	for who: String in ["soldier", "tank"]:
		go(who, "range", ["tank"])
		await secs(3.0)
		await pace(who + " standing")
		await pace(who + " moving", func() -> void: f.walk(1, 0.3, true))
		f.walk(0, 0)
		await t.shot("foot_" + who)
		f.quit()
		await t.wait(2.0)
