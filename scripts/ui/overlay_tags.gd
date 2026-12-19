class_name OverlayTags
extends Control
## The small plates over the buildings that belong to an overlay of ChainView. One canvas item, drawn only while there are some.

var view: ChainView
var _box: StyleBoxTexture
var _font: Font


func _init(v: ChainView) -> void:
	view = v
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box = UiKit.surface("note", 28, 12, Vector4.ZERO)
	_font = UiKit.font(false, 500)


func _process(_dt: float) -> void:
	var on := not view.tags.is_empty() and view.world.field == null
	if on or visible:
		visible = on
		queue_redraw()


func _draw() -> void:
	var cam := view.world.camera
	var small := cam.dist > 300.0
	var taken: Array[Rect2] = []
	var list := view.tags.map(func(t: Dictionary) -> Array: return [cam.global_position.distance_squared_to(t.at), t])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in list:
		var t: Dictionary = e[1]
		if cam.is_position_behind(t.at):
			continue
		var p := cam.unproject_position(t.at)
		if not Rect2(Vector2(-60, 40), size + Vector2(120, -40)).has_point(p):
			continue
		var fs := 13 if small else 14
		var w := _font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := Rect2((p - Vector2(w * 0.5 + 15.0, 30.0)).round(), Vector2(w + 30.0, 25.0))
		if r.position.x < 0.0 or r.end.x > size.x:   # half a word helps nobody
			continue
		var tries := 0
		while tries < 5 and taken.any(func(q: Rect2) -> bool: return q.intersects(r)):
			r.position.y -= 27.0
			tries += 1
		if tries == 5:
			continue
		taken.append(r)
		draw_line(Vector2(p.x, r.end.y), p, Color(0.08, 0.1, 0.09, 0.8), 2.0)
		draw_style_box(_box, r)
		draw_rect(Rect2(r.position + Vector2(8, 8.5), Vector2(8, 8)), t.col)
		draw_string(_font, r.position + Vector2(21, 12.5 + fs * 0.36), t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.CREAM)
