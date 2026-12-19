extends "res://tests/scenarios/player.gd"
## The small lakes, rivers and bogs (2026-12-18): how long the land takes to build, and pictures of each kind from
## inside the land, where the camera may go. ONLY=<view names>.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	var t0 := Time.get_ticks_msec()
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	print("WATERS world ready after %.1f s, %d pools, %d rivers" % [(Time.get_ticks_msec() - t0) / 1000.0, Geo.pools.size(), Geo.streams.size()])
	for c in hud.get_children():
		if c is Dialog: c.close()
	hud.visible = false
	Pace.set_process(false)
	await t.wait(4.0)
	for v: Array in [["mouth", Vector2(670, 610), 170.0, 0.4, 0.7], ["brook", Vector2(250, 520), 150.0, 0.8, 0.7], ["east", Vector2(1040, 430), 300.0, 4.7, 0.6],
			["hollow", Vector2(-330, -10), 120.0, 1.3, 0.75], ["north", Vector2(0, -230), 330.0, 3.1, 0.55], ["overview", Vector2(350, 300), 480.0, 0.4, 0.95],
			["above", Vector2(-160, -120), 120.0, 0.4, 1.5], ["above_far", Vector2(-160, -120), 300.0, 0.4, 1.5]]:   # trees straight from above
		if OS.has_environment("ONLY") and not v[0] in OS.get_environment("ONLY").split(","):
			continue
		var p: Vector2 = v[1]
		w.camera.focus(Vector3(p.x, 0.0, p.y), v[2]); w.camera.yaw = v[3]; w.camera.pitch = v[4]
		await t.wait(3.0)
		var n0 := Engine.get_frames_drawn()
		var u0 := Time.get_ticks_usec()
		await t.wait(1.5)
		print("WATERS %s %.1f fps" % [v[0], (Engine.get_frames_drawn() - n0) * 1e6 / (Time.get_ticks_usec() - u0)])
		await t.shot(v[0])
