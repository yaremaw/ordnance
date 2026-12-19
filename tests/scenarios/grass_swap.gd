extends "res://tests/scenarios/look.gd"
## Does the change of a mesh show? The camera stands still and all meshes are exchanged for the next finer one: every
## blade has to stay where it is. Prints how much of the picture changes, beside two pictures without any exchange.
func grab() -> Image:
	for i in 4: await t.process_frame
	await RenderingServer.frame_post_draw
	return t.root.get_texture().get_image()


func diff(a: Image, b: Image) -> String:
	a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8)
	var x := a.get_data(); var y := b.get_data()
	var n := 0; var sum := 0
	for i in range(0, x.size(), 3):
		var e := absi(x[i + 1] - y[i + 1])
		sum += e
		if e > 25: n += 1
	return "mean %.3f of 255, strongly changed %.3f %%" % [sum * 3.0 / x.size(), n * 300.0 / x.size()]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = 2
	Settings.v.resolution = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	var g: GrassField = w.land.grass
	var c: OrbitCamera = w.camera
	g.mat.set_shader_parameter("wind", 0.0)
	c.yaw = 0.3
	for v: Array in [[16.0, 0.35], [45.0, 0.5], [80.0, 0.6]]:
		c.focus(Vector3(-28, 0, -208), v[0])
		c.pitch = v[1]
		await t.wait(3.0)
		w.process_mode = Node.PROCESS_MODE_DISABLED   # the world stands still, but the view goes on drawing
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		Engine.time_scale = 0.0
		var a := await grab()
		var b := await grab()
		var n := [0, 0]
		for s: GrassField.Square in g._squares.values():
			if s.node == null: continue
			for l in 2:
				if s.node.multimesh.mesh == GrassMesh.clump(l + 1):
					s.node.multimesh.mesh = GrassMesh.clump(l)
					n[l] += 1
					break
		var d := await grab()
		print("SWAP dist %d: nothing changed: %s | %d + %d squares to a finer mesh: %s" % [v[0], diff(a, b), n[0], n[1], diff(b, d)])
		g.mat.set_shader_parameter("near", 5.0)
		print("SWAP control, a change that must show: ", diff(d, await grab()))
		g.mat.set_shader_parameter("near", g._q.near)
		Engine.time_scale = 1.0
		w.process_mode = Node.PROCESS_MODE_INHERIT
