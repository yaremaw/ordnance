extends SceneTree
## Runs a list of steps in the real game and saves screenshots. Usage:
## godot --path . -s tests/shots.gd -- --windowed-test OUT_DIR SCENARIO
## With --headless nothing is drawn and no window opens; pictures are skipped then.
## Set the environment variable BEST=1 for the highest graphics settings.

var out := ""
var game: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	_run.call_deferred(a[2] if a.size() > 2 else "menu")


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await process_frame
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("%s  fps %d  draw calls %d  prims %d" % [name, Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _run(scenario: String) -> void:
	game = root.get_node("/root/Game")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1600, 900)   # otherwise 64 x 64, and every click misses
	if OS.get_environment("BEST") != "":
		root.get_node("/root/Settings").v.merge({"quality": 2, "resolution": 3, "antialiasing": 2}, true)
	var sc: GDScript = load("res://tests/scenarios/%s.gd" % scenario)
	var n: Node = sc.new()
	n.name = "Scenario"
	root.add_child(n)
	await n.run(self)
	quit()
