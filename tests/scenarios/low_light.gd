extends "res://tests/scenarios/flora.gd"
## Does Low look as bright as Medium? Median and quartiles of the brightness, in percent.
func tones(name_: String) -> void:
	await t.wait(1.2)
	var out := ""
	for v: Array in VIEWS.slice(1, 5):
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(1.6)
		var img := t.root.get_texture().get_image()
		img.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		var l: Array[float] = []
		var sum := Color(0, 0, 0)
		for y in 90:
			for x in 160:
				var p := img.get_pixel(x, y)
				sum += p
				l.append(p.get_luminance() * 100.0)
		l.sort()
		out += "  %s %2.0f/%2.0f/%2.0f (%.2f %.2f %.2f)" % [v[0], l[3600], l[7200], l[10800], sum.r / 14400, sum.g / 14400, sum.b / 14400]
	print("TONE %-12s%s" % [name_, out])


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.day_night = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Settings.put("quality", 1)
	await tones("Medium")
	Settings.put("quality", 0)
	await tones("Low")
	await t.shot("low")
	Settings.put("quality", 1)
	await tones("Medium again")
	await t.shot("medium")
