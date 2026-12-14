extends "res://tests/scenarios/late.gd"
## Finds slow frames over ten seconds in a few views.


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	for v: Array in [[Vector2(-30, -20), 34], [Vector2(-40, -50), 150], [Vector2(-20, 10), 400], [Vector2(-30, -20), 34]]:
		cam(v[0], v[1], 0.4, 0.65)
		var times := []
		var last := Time.get_ticks_usec()
		var t0 := last
		while last - t0 < 5000000:
			await t.process_frame
			var now := Time.get_ticks_usec()
			times.append([roundi((now - last) / 1000.0), roundi((now - t0) / 1000.0)])
			last = now
		var n := times.size()
		times.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("dist %d: %.1f fps, median %d ms, slowest [ms, at] %s" % [v[1], n / 5.0, times[n / 2][0], times.slice(0, 7)])
