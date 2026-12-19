extends "res://tests/scenarios/field.gd"
## One picture each of driving, walking and the settings page, and the window minimised once.
func rate(name_: String) -> void:
	var a := Time.get_ticks_usec()
	for i in 120: await t.process_frame
	print("MODE %s %.1f fps" % [name_, 120e6 / (Time.get_ticks_usec() - a)])

func run(tree: SceneTree) -> void:
	tree.process_frame
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	await secs(2.0)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	await secs(2.0)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await secs(2.0)
	await t.shot("m_back")
	for v: String in ["tank", "soldier"]:
		go(v)
		await secs(2.0)
		if f.seat:
			f.seat.throttle = 1.0
			await secs(2.0)
		await rate(v)
		await t.shot("m_" + v)
		f.press(KEY_ESCAPE)
		await secs(1.0)
	Dialog.settings(hud)
	await secs(1.0)
	await t.shot("m_settings")
	print("MODE saved settings untouched, aa %d res %d goal %d" % [Settings.v.antialiasing, Settings.v.resolution, Settings.v.goal])
