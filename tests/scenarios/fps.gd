extends "res://tests/scenarios/late.gd"
## Frame rate of the finished factory with the settings a player gets.
func measure(name: String) -> void:
	await t.wait(2.0)
	var a := Time.get_ticks_usec()
	for i in 120: await t.process_frame
	print("%-22s %5.1f fps" % [name, 120e6 / (Time.get_ticks_usec() - a)])

func run(tree: SceneTree) -> void:
	load_demo()
	await enter(tree)
	cam(Vector2(-40, 0), 300)
	print("quality ", Settings.v.quality, ", 3D resolution ", "auto" if Settings.v.resolution == Screen3D.AUTO else Settings.RESOLUTIONS[Settings.v.resolution], ", smooth edges ", Settings.v.antialiasing)
	Engine.max_fps = 0
	for mode in [DisplayServer.WINDOW_MODE_WINDOWED]:   # full screen would disturb whoever uses the computer
		DisplayServer.window_set_mode(mode)
		for q in 3:
			Settings.v.quality = q
			w.land._apply_quality()
			Settings.changed.emit()
			await measure("%s, quality %d" % [t.root.size, q])
