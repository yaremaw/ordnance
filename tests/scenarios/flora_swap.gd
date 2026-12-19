extends "res://tests/scenarios/grass_swap.gd"
## The same for trees: exchange every mesh for the finest one, which must not show, and take one view twice, with the
## trees as models and as pictures.
func mean(i: Image) -> Color:
	i.convert(Image.FORMAT_RGB8)
	var d := i.get_data()
	var c := [0.0, 0.0, 0.0]
	for k in range(0, d.size(), 3):
		for q in 3: c[q] += d[k + q]
	return Color(c[0], c[1], c[2]) * (3.0 / d.size())


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = 2
	Settings.v.resolution = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	var g: FloraField = w.land.flora
	var c: OrbitCamera = w.camera
	g.near_mat.set_shader_parameter("wind", 0.0)
	w.land.grass.mat.set_shader_parameter("wind", 0.0)
	c.yaw = 0.3
	for v: Array in [[30.0, 0.25], [80.0, 0.5], [110.0, 0.6]]:
		c.focus(Vector3(-28, 0, -230), v[0])
		c.pitch = v[1]
		await t.wait(3.0)
		w.process_mode = Node.PROCESS_MODE_DISABLED   # the world stands still, but the view goes on drawing
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		Engine.time_scale = 0.0
		print("SWAP nothing changed: ", diff(await grab(), await grab()))
		var b := await grab()
		var n := 0
		for s: FloraField.Square in g._squares.values():
			for k: int in s.nodes:
				if s.nodes[k].multimesh.mesh != FloraMesh.mesh(k, 0):
					s.nodes[k].multimesh.mesh = FloraMesh.mesh(k, 0)
					n += 1
		var d := await grab()
		print("SWAP dist %d: %d meshes to the finest: %s" % [v[0], n, diff(b, d)])
		g.near_mat.set_shader_parameter("reach", Vector4(16, 60, 400, 500))
		g.far_mat.set_shader_parameter("reach", Vector4(16, 60, 400, 500))
		var m := await grab()
		m.save_png(t.out + "/as_models%d.png" % v[0])
		g.near_mat.set_shader_parameter("reach", Vector4(0, 1, 2, 11))
		g.far_mat.set_shader_parameter("reach", Vector4(0, 1, 2, 11))
		for mi in g._far: mi.visible = true
		var p := await grab()
		p.save_png(t.out + "/as_pictures%d.png" % v[0])
		print("SWAP as models %s, as pictures %s" % [mean(m), mean(p)])
		g._q = {}
		Engine.time_scale = 1.0
		w.process_mode = Node.PROCESS_MODE_INHERIT
		g.apply_quality()
