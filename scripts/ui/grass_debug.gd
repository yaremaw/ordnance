class_name GrassDebug
extends CanvasLayer
## F3 in a development build: what the picture, the plants and the things on the ground cost right now.

const NAMES := ["Off", "Low", "Medium", "High"]

var world: World
var _text := Label.new()
var _wait := 0.0
var _ms := 0.0


func _init(w: World) -> void:
	world = w
	layer = 80
	visible = false


func _ready() -> void:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.8)
	style.set_content_margin_all(12)
	style.set_corner_radius_all(6)
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.position.x -= 16
	_text.add_theme_font_size_override("font_size", 14)
	_text.add_theme_color_override("font_color", Color("dfe6ea"))
	box.add_child(_text)
	add_child(box)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not visible:
		return
	_ms = lerpf(_ms, dt * 1000.0, 0.1)
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.25
	_text.text = text()


func text() -> String:
	var g := world.land.grass.count(world.camera)
	var f := world.land.flora.count(world.camera)
	var c := world.land.clutter.count()
	return "\n".join([
		"%d fps   %.1f ms" % [Engine.get_frames_per_second(), _ms],
		"Draw calls  %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"Objects  %d" % Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"Triangles  %d k" % (Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000),
		"Video memory  %d MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576),
		"",
		"Quality  %s, plants  %s" % [NAMES[Settings.v.quality + 1], NAMES[Settings.v.grass]],
		"Squares in the picture  %d" % (g.squares + f.squares),
		"Clumps of grass  %d of %d" % [g.drawn, g.kept],
		"Trees and bushes  %d models, %d pictures" % [f.models, f.pictures],
		"All plants  %d" % (g.drawn + f.models + f.pictures),
		"Things lying around  %d in %d squares" % [c.y, c.x],
		"MultiMesh nodes at work  %d" % (g.nodes + f.nodes)])
