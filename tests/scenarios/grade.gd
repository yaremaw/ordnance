extends Node
## Writes assets/textures/grade.res: what the tone curve of the engine makes of every colour. Needs a real window:
## godot --path . -s tests/shots.gd -- --windowed-test OUT grade      (again after a change of Landscape.tone)
const N := 32

func run(t: SceneTree) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(N * N, N)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	t.root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.make_current()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	Landscape.tone(env, false)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var q := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(2, 2)
	q.mesh = m
	q.extra_cull_margin = 10000.0
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, fog_disabled;
void vertex() { POSITION = vec4(VERTEX.xy, 0.5, 1.0); }
void fragment() {
	vec2 p = floor(vec2(SCREEN_UV.x * %d.0, SCREEN_UV.y * %d.0));
	vec3 v = vec3(mod(p.x, %d.0), p.y, floor(p.x / %d.0)) / %d.0;
	vec3 l = mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(0.04045, v));
	l /= %f;
	ALBEDO = mix(l * 12.92, 1.055 * pow(l, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, l)); // this renderer reads unlit colours as sRGB
}""" % [N * N, N, N, N, N - 1, Landscape.EXPOSURE * Landscape.ROOM]
	var mat := ShaderMaterial.new()
	mat.shader = sh
	q.material_override = mat
	q.position.z = -2
	vp.add_child(q)
	for later: bool in [true, false]:   # the plain picture must give back the numbers that went in
		Landscape.tone(env, later)
		for i in 4: await t.process_frame
		await RenderingServer.frame_post_draw
		var line := vp.get_texture().get_image()
		print("GRADE ", "plain " if later else "curve ", range(0, N, 5).map(func(i: int) -> String: return "%.3f>%.3f" % [float(i) / (N - 1), line.get_pixel(i * N + i, i).r]))
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	# The renderer lays the curve over every light on its own and adds them up, which comes out brighter in the sun than
	# one curve over the sum. This brings the light parts back: pairs of [from the table, as it looked before].
	const LIKE := [[0.0, 0.0], [0.22, 0.25], [0.28, 0.305], [0.32, 0.345], [0.42, 0.43], [0.51, 0.53], [0.58, 0.62], [0.63, 0.71], [0.67, 0.78], [0.75, 0.94], [0.85, 1.0], [1.0, 1.0]]
	var like := func(x: float) -> float:
		x = x * 0.97 + 0.014   # the last step of screen.gdshader
		for i in LIKE.size() - 1:
			if x <= LIKE[i + 1][0]:
				x = remap(x, LIKE[i][0], LIKE[i + 1][0], LIKE[i][1], LIKE[i + 1][1])
				break
		return clampf((x - 0.014) / 0.97, 0.0, 1.0)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(like.call(c.r), like.call(c.g), like.call(c.b)))
	img.convert(Image.FORMAT_RGB8)
	var out: Array[Image] = []
	for b in N:
		var slice := Image.create(N, N, false, Image.FORMAT_RGB8)
		for y in N:
			slice.blit_rect(img, Rect2i(b * N, y, N, 1), Vector2i(0, y))
		out.append(slice)
	print("GRADE corners ", out[0].get_pixel(0, 0), out[N - 1].get_pixel(N - 1, N - 1), " red ", out[0].get_pixel(N - 1, 0), " green(y) ", out[0].get_pixel(0, N - 1), " mid ", out[16].get_pixel(16, 16))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, N, N, N, false, out)
	print("GRADE saved ", ResourceSaver.save(tex, "res://assets/textures/grade.res"))
