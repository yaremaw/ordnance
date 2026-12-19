extends "res://tests/scenarios/flora.gd"
## The same pictures again and again, to compare colours: from afar down to the trees, the sea, halls, and their saturation.
const LOOKS := [["c_out", Vector2(-60, -20), 420.0, 0.5, 0.9], ["c_normal", Vector2(-60, -10), 150.0, 0.5, 0.7], ["c_wall", Vector2(-40, -45), 95.0, 0.2, 0.5], ["c_yard", Vector2(-40, 10), 60.0, 0.9, 0.5],
	["c_wood", Vector2(-20, -212), 30.0, 0.2, 0.25], ["c_edge", Vector2(-60, -200), 110.0, 0.3, 0.45], ["c_sea", Vector2(190, 60), 130.0, -1.2, 0.35], ["c_low", Vector2(60, 205), 45.0, 3.3, 0.2]]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.quality = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1
	Settings.v.grass = Settings.v.quality + 1
	Settings.changed.emit()
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	for v: Array in LOOKS:
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(2.5)
		await t.shot(v[0])
		var img := t.root.get_texture().get_image()
		img.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		var sat := 0.0
		var lum := 0.0
		var dark := 0
		var light := 0
		for y in 90:
			for x in 160:
				var p := img.get_pixel(x, y)
				sat += maxf(p.r, maxf(p.g, p.b)) - minf(p.r, minf(p.g, p.b))
				lum += p.get_luminance()
				dark += int(p.get_luminance() < 0.08)
				light += int(p.get_luminance() > 0.92)
		print("COLOUR %-9s colourfulness %.3f, brightness %.3f, nearly black %.1f %%, nearly white %.1f %%" % [v[0], sat / 14400, lum / 14400, dark / 144.0, light / 144.0])
