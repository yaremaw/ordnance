extends Node
## Takes the pictures of all trees for far away: assets/textures/flora_far.png, ten kinds in a row and for each of them
## four rows, from the side, from 30 and from 57 degrees above, and straight from above. After a change of FloraMesh or FloraRules:
##   godot --path . -s tests/shots.gd -- --windowed-test OUT flora_bake
##   python tools/textures/make_flora.py far, then godot --headless --path . --import
const TILE := 512   ## twice the size it gets in the end
const UP: Array[float] = [0.08, 0.54, 1.0, PI * 0.5]
const ROWS := 4

func run(t: SceneTree) -> void:
	Models.setup()
	var vp := SubViewport.new()
	vp.size = Vector2i(10, 2 * ROWS) * TILE
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	t.root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	we.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = 2.0 * ROWS
	cam.position = Vector3(5, -ROWS, 100)
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	var mat := Models.shader("tree", ["flora", "noise"])
	mat.set_shader_parameter("bake", 1.0)
	mat.set_shader_parameter("wind", 0.0)
	for i in FloraRules.KINDS.size():
		var k: Dictionary = FloraRules.KINDS[i]
		var f := FloraField.frame(k)
		for row in ROWS:
			var at := Vector3(i % 10 + 0.5, -(i / 10 * ROWS + row + 0.5), 0)
			var look := Transform3D(Basis(Vector3.RIGHT, UP[row]).scaled(Vector3.ONE * 0.5 / f.x), at) * Transform3D(Basis(), Vector3(0, -f.y, 0))
			var parts := [[i, Transform3D()]]
			if k.form == "stand":
				parts = []
				var r := RandomNumberGenerator.new()
				r.seed = k.seed
				for j in k.of.size():
					var a: float = TAU * j / 6.0 + r.randf_range(-0.3, 0.3)
					var p := Vector3.ZERO if j == 6 else Vector3(cos(a), 0, sin(a)) * float(k.crown) * r.randf_range(0.5, 0.68)
					parts.append([k.of[j], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.78, 0.95)), p)])
			for e: Array in parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = FloraMesh.mesh(e[0])
				mm.instance_count = 1
				mm.set_instance_transform(0, look * e[1])
				mm.set_instance_color(0, Color(FloraRules.KINDS[e[0]].tint, 0.5))
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = mat
				vp.add_child(mi)
	for i in 6: await t.process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png("res://assets/textures/flora_far.png")
	print("BAKED ", img.get_size())
	vp.queue_free()
