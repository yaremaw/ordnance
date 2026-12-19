extends Node
## All kinds of trees and bushes side by side under the light of the game, near, with fewer cards, and with the fewest.
func run(t: SceneTree) -> void:
	Models.setup()
	var land := Node3D.new()
	t.root.add_child(land)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.5, 0.58, 0.66)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.74, 0.8, 0.9)
	we.environment.ambient_light_energy = 0.9
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment.tonemap_exposure = 1.45
	we.environment.tonemap_agx_contrast = 1.2
	land.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.9, 0)
	sun.light_energy = 2.4
	sun.light_color = Color(1, 0.95, 0.87)
	land.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(GrassRules.LUSH, 1).linear_to_srgb()
	ground.material_override = gm
	land.add_child(ground)
	var mat := Models.shader("tree", ["flora", "noise"])
	mat.set_shader_parameter("wind", 0.0)
	var cam := Camera3D.new()
	cam.fov = 40
	land.add_child(cam)
	cam.current = true
	var rows := Node3D.new()
	land.add_child(rows)
	for level in 3:
		for c in rows.get_children():
			c.queue_free()
		var x := 0.0
		for i in FloraRules.KINDS.size():
			var k: Dictionary = FloraRules.KINDS[i]
			if k.form == "stand": continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = FloraMesh.mesh(i, level)
			mm.instance_count = 1
			x += float(k.crown) + 0.5
			mm.set_instance_transform(0, Transform3D(Basis(), Vector3(x, 0, 0)))
			x += float(k.crown) + 0.5
			mm.set_instance_color(0, Color(k.tint, 0.5 + (1.0 if k.get("near", false) else 0.0)))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			rows.add_child(mi)
			if level == 0: print("%-14s triangles %d / %d / %d" % [k.id, FloraMesh.mesh(i, 0).surface_get_array_index_len(0) / 3, FloraMesh.mesh(i, 1).surface_get_array_index_len(0) / 3, FloraMesh.mesh(i, 2).surface_get_array_index_len(0) / 3])
		# the shader goes by the distance: pretend that it is the one of this level
		mat.set_shader_parameter("reach", [Vector4(500, 600, 700, 800), Vector4(1, 38, 700, 800), Vector4(1, 2, 30, 900)][level])
		mat.set_shader_parameter("small", 500.0)
		for half in 2:
			cam.position = Vector3(x * (0.25 + 0.5 * half), 15, 34)
			cam.look_at(Vector3(x * (0.25 + 0.5 * half), 6.0, 0))
			await t.wait(0.3)
			await t.shot("show%d%d" % [level, half])
	land.queue_free()
