extends "res://tests/scenarios/look.gd"
## What each part of the picture costs: always one thing is switched off, measured against the full picture around it.

var base := 0.0


func ms(sec := 1.2) -> float:
	for i in 12: await t.process_frame
	var l: Array[float] = []
	var a := Time.get_ticks_usec()
	var last := a
	while last - a < sec * 1000000:
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
	l.sort()
	return l[l.size() / 2]


func off(what: String, change: Callable, back: Callable) -> void:
	change.call()
	var x: float = await ms()
	back.call()
	var y: float = await ms()
	print("  %-28s saves %5.1f   (%.1f -> %.1f)" % [what, (base + y) / 2 - x, (base + y) / 2, x])
	base = y


func swap(m: ShaderMaterial, pairs: Array) -> Array:
	var old := m.shader.code
	var c := old
	for p: Array in pairs:
		if not c.contains(p[0]): print("NOT FOUND ", p[0].left(40))
		c = c.replace(p[0], p[1])
	return [func() -> void: m.shader.code = c, func() -> void: m.shader.code = old]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	Settings.v.resolution = 1
	Settings.v.goal = 30
	sc._resize()
	print("3D ", sc._vp.size, " window ", t.root.size)
	for v: Array in [["far", Vector2(-20, 0), 330.0, 0.5, 0.75], ["mid", Vector2(-60, -10), 150.0, 0.5, 0.7], ["near", Vector2(-40, 10), 70.0, 0.9, 0.6]]:
		var c: Node = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]; c.pitch = v[4]
		await t.wait(3.0)
		base = await ms()
		print(v[0], "  %.1f ms" % base, " fast ", sc.is_fast(), " count ", sc._count)
		w.process_mode = Node.PROCESS_MODE_DISABLED
		sc.process_mode = Node.PROCESS_MODE_ALWAYS
		base = await ms()
		print("  nothing updated  %.1f ms" % base, " count ", sc._count)
		var full := sc._vp.size
		await off("3D size 1/16", func() -> void: sc._vp.size = full / 4, func() -> void: sc._vp.size = full)
		await off("gathering", func() -> void: sc._smart = false, func() -> void: sc._smart = true)
		await off("shadows", func() -> void: w.land.sun.shadow_enabled = false, func() -> void: w.land.sun.shadow_enabled = true)
		var trees: Array = w.land.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D and n.visible)
		await off("trees and grass", func() -> void: for n: Node3D in trees: n.visible = false, func() -> void: for n: Node3D in trees: n.visible = true)
		await off("buildings", func() -> void: for q in w._views.values(): q.node.visible = false, func() -> void: for q in w._views.values(): q.node.visible = true)
		await off("vehicles, bays", func() -> void: w.yard.visible = false; w.fleet.visible = false, func() -> void: w.yard.visible = true; w.fleet.visible = true)
		await off("roads", func() -> void: w.roads.visible = false, func() -> void: w.roads.visible = true)
		await off("fog", func() -> void: w.land.env.fog_enabled = false, func() -> void: w.land.env.fog_enabled = true)
		await off("sky light", func() -> void: w.land.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, func() -> void: w.land.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY)
		await off("sky reflections", func() -> void: w.land.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED, func() -> void: w.land.env.reflected_light_source = Environment.REFLECTION_SOURCE_BG)
		await off("tonemap agx", func() -> void: w.land.env.tonemap_mode = 0, func() -> void: w.land.env.tonemap_mode = Environment.TONE_MAPPER_AGX)
		var s1 := swap(Models.body, [["	vec4 n4 = texture(surf_n, uv);", "	vec4 n4 = vec4(0.5, 0.5, 1.0, 0.5);"], ["	NORMAL_MAP = vec3(n4.rg, 1.0);\n	NORMAL_MAP_DEPTH = 1.0;", ""]])
		await off("walls without relief", s1[0], s1[1])
		await off("all 3D", func() -> void: w.visible = false, func() -> void: w.visible = true)
		w.process_mode = Node.PROCESS_MODE_INHERIT
