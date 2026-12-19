class_name SidePanel
extends PanelContainer
## Base for the panels on the right. Subclasses fill `body` in _build().
## `live` holds small functions that refresh numbers a few times per second.

const WIDTH := 388.0

var hud: Hud
var sim: Sim
var title := ""
var body: VBoxContainer
var foot: VBoxContainer       ## stays in view below the part that scrolls, for the one button that matters
var live: Array[Callable] = []
var _title_label: Label
var _scroll: ScrollContainer
var _queued := false


func setup(h: Hud) -> SidePanel:
	hud = h
	sim = h.sim
	custom_minimum_size.x = WIDTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = "Frame"
	body = UiKit.col([], 12)
	_title_label = UiKit.caps(title, 17, UiKit.CREAM)
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UiKit.row([UiKit.spacer(6, 1), _title_label, UiKit.button("", h.close_panel, "Dark", "close", "Close (Esc)")], 4)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(body)
	_scroll = UiKit.scroll(pad)
	var sheet := UiKit.panel(_scroll, "Sheet")
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	foot = UiKit.col([], 6)
	foot.visible = false
	add_child(UiKit.col([head, sheet, foot], 3))
	rebuild()
	UiKit.pop_in(self)
	return self


## Safe to call from inside a button of this panel, and cheap to call twice.
func rebuild() -> void:
	if _queued:
		return
	_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_queued = false
	if not is_inside_tree():
		return
	var y := _scroll.scroll_vertical
	live.clear()
	UiKit.clear(body)
	UiKit.clear(foot)
	_build()
	foot.visible = foot.get_child_count() > 0
	_title_label.text = title
	tick()
	_scroll.set_deferred("scroll_vertical", y)


func tick() -> void:
	for c in live:
		c.call()
	# only as tall as it needs to be
	var low := hud.panel_floor(get_parent_control().get_global_rect().end.x - WIDTH - 14.0)
	var room := get_viewport_rect().size.y - 76.0 - low
	var want := body.get_combined_minimum_size().y + _scroll.global_position.y - global_position.y + 20.0 + (foot.get_combined_minimum_size().y + 3.0 if foot.visible else 0.0)
	offset_bottom = -low - maxf(0.0, room - want)


func _build() -> void:
	pass


# ---------------------------------------------------------------- parts ------
func section(text: String, note := "") -> void:
	var h := UiKit.row([UiKit.caps(text, 14, UiKit.INK)])
	if note != "":
		h.add_child(UiKit.spacer())
		h.add_child(UiKit.label(note, 13, UiKit.INK2))
	if body.get_child_count() > 0:
		body.add_child(HSeparator.new())
	body.add_child(h)


func add(c: Control) -> Control:
	body.add_child(c)
	return c


## Text row whose value is refreshed by `getter`, which returns text or [text, colour].
func stat(name_: String, getter: Callable, ic := "", into: Control = null) -> void:
	var r := UiKit.stat_row(name_, "", UiKit.INK, ic)
	(into if into else body).add_child(r)
	var l: Label = r.get_child(-1)
	live.append(func() -> void:
		var v: Variant = getter.call()
		l.text = v[0] if v is Array else str(v)
		l.add_theme_color_override("font_color", v[1] if v is Array else UiKit.INK))


## Button that shows why it is unavailable. `check` returns "" when it can be pressed.
func action(text: String, cb: Callable, check: Callable, variation := "", ic := "") -> Button:
	var b := UiKit.button(text, cb, variation, ic)
	live.append(func() -> void:
		var why: String = check.call()
		b.disabled = why != ""
		b.tooltip_text = why)
	return b
