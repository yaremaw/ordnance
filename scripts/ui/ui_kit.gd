class_name UiKit
extends RefCounted
## Colours, fonts, theme and small widget builders shared by every screen.

const INK := Color("1a2530")
const INK2 := Color("56636f")
const INK3 := Color("8b959d")
const PAPER := Color("f3f4f0")
const CARD := Color("ffffff")
const LINE := Color("d3d8d6")
const WELL := Color("e6e9e6")
const ACCENT := Color("2456c4")
const ACCENT_SOFT := Color("e3eafa")
const GOOD := Color("2b7a4b")
const WARN := Color("a8690a")
const BAD := Color("bb3527")

static var _theme: Theme
static var _fonts := {}


## Body text uses Segoe UI, headings and numbers use Bahnschrift. Both fall back to system fonts.
static func font(heading := false, weight := 400) -> Font:
	var k := "%s%d" % [heading, weight]
	if not _fonts.has(k):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Segoe UI", "Noto Sans"]) if heading \
			else PackedStringArray(["Segoe UI", "Inter", "Roboto", "Noto Sans", "Helvetica Neue"])
		f.font_weight = weight
		f.multichannel_signed_distance_field = false
		f.generate_mipmaps = true
		_fonts[k] = f
	return _fonts[k]


static func box(bg: Color, radius := 6, border := 0, border_col := LINE, pad := Vector4(12, 8, 12, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_col
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	s.anti_aliasing_size = 0.8
	return s


static func _shadowed(s: StyleBoxFlat) -> StyleBoxFlat:
	s.shadow_color = Color(0.06, 0.1, 0.14, 0.22)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 3)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", _shadowed(box(PAPER, 8, 1, Color("c4cac8"), Vector4(16, 14, 16, 14))))
	_panel(t, "Card", box(CARD, 6, 1, LINE, Vector4(12, 10, 12, 10)))
	_panel(t, "Well", box(WELL, 6, 0, LINE, Vector4(10, 8, 10, 8)))
	_panel(t, "Accent", box(ACCENT_SOFT, 6, 1, Color("b9caf0"), Vector4(12, 10, 12, 10)))
	_panel(t, "TopBar", _top())
	_panel(t, "Toast", _shadowed(box(INK, 6, 0, INK, Vector4(14, 9, 16, 9))))
	_panel(t, "Plain", StyleBoxEmpty.new())
	_button(t, "Button", CARD, Color("f0f3f8"), WELL, INK, LINE)
	_button(t, "Primary", ACCENT, Color("1d49ab"), Color("173b8c"), Color.WHITE, ACCENT)
	_button(t, "Danger", CARD, Color("fbeae8"), Color("f4d5d1"), BAD, Color("e2b5b0"))
	_button(t, "Ghost", Color(1, 1, 1, 0), Color(0.1, 0.2, 0.3, 0.07), Color(0.1, 0.2, 0.3, 0.13), INK, Color(0, 0, 0, 0))
	_button(t, "Tool", Color(1, 1, 1, 0), Color(0.1, 0.2, 0.3, 0.07), ACCENT_SOFT, INK, Color(0, 0, 0, 0), Vector4(6, 6, 6, 5))
	_button(t, "Seg", CARD, Color("f0f3f8"), ACCENT, INK, LINE, Vector4(10, 6, 10, 6))
	for k: String in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Seg", Color.WHITE)
	for k: String in ["icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(k, "Seg", Color.WHITE)
	for k: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(k, "Tool", ACCENT)
	_button(t, "Menu", Color(1, 1, 1, 0), Color(1, 1, 1, 1), ACCENT_SOFT, INK, Color(0, 0, 0, 0), Vector4(18, 11, 18, 11))
	t.set_font_size("font_size", "Menu", 20)
	t.set_font("font", "Menu", font(true, 500))
	t.set_stylebox("background", "ProgressBar", box(Color("dde1de"), 3, 0, LINE, Vector4.ZERO))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 3, 0, LINE, Vector4.ZERO))
	var tip := _shadowed(box(INK, 5, 0, INK, Vector4(11, 8, 11, 8)))
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Color("f1f3f0"))
	t.set_font_size("font_size", "TooltipLabel", 14)
	t.set_stylebox("normal", "LineEdit", box(CARD, 5, 1, LINE, Vector4(12, 8, 12, 8)))
	t.set_stylebox("focus", "LineEdit", box(Color(1, 1, 1, 0), 5, 2, ACCENT, Vector4(12, 8, 12, 8)))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.3))
	var groove := box(Color("cfd5d3"), 2, 0, LINE, Vector4(0, 2, 0, 2))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 2, 0, LINE, Vector4(0, 2, 0, 2)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 2, 0, LINE, Vector4(0, 2, 0, 2)))
	var knob := _knob(18, ACCENT)
	for k: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(k, "HSlider", knob)
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	for k: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(k, "CheckButton", box(Color(0, 0, 0, 0), 4, 0, LINE, Vector4(2, 3, 2, 3)))
	t.set_stylebox("focus", "CheckButton", _focus())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "CheckButton", INK)
	var sb := box(Color(0, 0, 0, 0), 3, 0, LINE, Vector4(3, 3, 3, 3))
	var grab := box(Color("b5bdbb"), 3, 0, LINE, Vector4(3, 3, 3, 3))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, sb)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, box(INK3, 3, 0, LINE, Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_pressed", bar, box(INK2, 3, 0, LINE, Vector4(3, 3, 3, 3)))
	for c: String in ["HBoxContainer", "VBoxContainer"]:
		t.set_constant("separation", c, 8)
	var sep := StyleBoxLine.new()
	sep.color = LINE
	t.set_stylebox("separator", "HSeparator", sep)
	var vs := StyleBoxLine.new()
	vs.color = LINE
	vs.vertical = true
	t.set_stylebox("separator", "VSeparator", vs)
	_theme = t
	return t


static func _top() -> StyleBoxFlat:
	var s := box(PAPER, 0, 0, Color("c4cac8"), Vector4(16, 6, 12, 6))
	s.border_width_bottom = 1
	s.shadow_color = Color(0.06, 0.1, 0.14, 0.18)
	s.shadow_size = 8
	return s


static func _focus() -> StyleBoxFlat:
	var f := box(Color(0, 0, 0, 0), 6, 2, Color(ACCENT, 0.75), Vector4.ZERO)
	f.set_expand_margin_all(1)
	return f


static func _panel(t: Theme, n: String, s: StyleBox) -> void:
	t.set_type_variation(n, "PanelContainer")
	t.set_stylebox("panel", n, s)


static func _button(t: Theme, n: String, bg: Color, hover: Color, press: Color, fg: Color, line: Color, pad := Vector4(14, 8, 14, 8)) -> void:
	if n != "Button":
		t.set_type_variation(n, "Button")
	t.set_stylebox("normal", n, box(bg, 6, 1, line, pad))
	t.set_stylebox("hover", n, box(hover, 6, 1, line if n != "Button" else Color("aebbd6"), pad))
	t.set_stylebox("pressed", n, box(press, 6, 1, line, pad))
	t.set_stylebox("hover_pressed", n, box(press, 6, 1, line, pad))
	t.set_stylebox("disabled", n, box(Color(WELL, 0.8 if bg.a > 0 else 0.0), 6, 1, Color(LINE, bg.a), pad))
	t.set_stylebox("focus", n, _focus())
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(k, n, fg)
	t.set_color("font_disabled_color", n, INK3)
	t.set_color("icon_disabled_color", n, INK3)
	t.set_constant("h_separation", n, 8)
	t.set_constant("icon_max_width", n, 20)
	t.set_font("font", n, font(false, 600))


static func _knob(size: int, col: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var outer := clampf(c + 0.5 - d, 0, 1)
			img.set_pixel(x, y, Color(col.lerp(Color.WHITE, clampf(c - 3.0 - d, 0, 1)), outer))
	return ImageTexture.create_from_image(img)


static func _switch(on: bool) -> Texture2D:
	var w := 40
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h / 2.0
	var kx := w - r - 0.5 if on else r - 0.5
	for y in h:
		for x in w:
			var px := clampf(x, r - 0.5, w - r - 0.5)
			var a := clampf(r - Vector2(x - px, y - r + 0.5).length() + 0.3, 0, 1)
			var k := clampf(r - 3.0 - Vector2(x - kx, y - r + 0.5).length() + 0.5, 0, 1)
			img.set_pixel(x, y, Color((ACCENT if on else Color("aab3b1")).lerp(Color.WHITE, k), a))
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------- widgets ------
static func label(text: String, size := 15, col := INK, heading := false, weight := 400) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if heading or weight != 400:
		l.add_theme_font_override("font", font(heading, weight))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func title(text: String, size := 20) -> Label:
	return label(text, size, INK, true, 600)


static func para(text: String, size := 14, col := INK2, width := 0.0) -> Label:
	var l := label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if width > 0:
		l.custom_minimum_size.x = width
	return l


static func icon(id: String, size := 18, col := INK) -> TextureRect:
	return image(Defs.icon(id), size, col)


static func image(tex: Texture2D, size := 48, col := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.modulate = col
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, cb: Callable, variation := "", ic := "", tip := "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	if ic != "":
		b.icon = Defs.icon(ic)
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void:
		Sfx.play("click", 0.6)
		cb.call())
	return b


static func row(children: Array, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c: Control in children:
		h.add_child(c)
	return h


static func col(children: Array, sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c: Control in children:
		v.add_child(c)
	return v


static func panel(child: Control, variation := "") -> PanelContainer:
	var p := PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	if child:
		p.add_child(child)
	return p


static func spacer(w := 0.0, h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	if w == 0.0 and h == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func bar(value := 0.0, height := 6.0, col := ACCENT) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = 1.0
	p.step = 0.001
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if col != ACCENT:
		bar_color(p, col)
	return p


static func bar_color(p: ProgressBar, col: Color) -> void:
	if p.get_meta("col", ACCENT) != col:
		p.set_meta("col", col)
		p.add_theme_stylebox_override("fill", box(col, 3, 0, LINE, Vector4.ZERO))


## Row of exclusive choices. options: [text] or [text, icon, tooltip].
static func segmented(options: Array, current: int, cb: Callable, grow := true) -> HBoxContainer:
	var h := row([], 4)
	var g := ButtonGroup.new()
	for i in options.size():
		var o: Array = options[i] if options[i] is Array else [options[i]]
		var b := button(o[0], cb.bind(i), "Seg", o[1] if o.size() > 1 else "", o[2] if o.size() > 2 else "")
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = i == current
		b.add_theme_font_size_override("font_size", 14)
		if grow:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


static func toggle(text: String, on: bool, cb: Callable, tip := "") -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = on
	c.tooltip_text = tip
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(v: bool) -> void:
		Sfx.play("click", 0.6)
		cb.call(v))
	return c


## "Label ........ value" line. Returns the row; the value label is its last child.
static func stat_row(name: String, value: String, col := INK, ic := "") -> HBoxContainer:
	var h := row([])
	if ic != "":
		h.add_child(icon(ic, 16, INK2))
	h.add_child(label(name, 14, INK2))
	h.add_child(spacer())
	h.add_child(label(value, 15, col, true, 500))
	return h


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func pop_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.14)


## Lets clicks pass through a whole branch.
static func mute(c: Node) -> Node:
	if c is Control:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for x in c.get_children():
		mute(x)
	return c


## A button that can hold any layout. The Button itself is in meta "btn".
static func card(content: Control, cb: Callable, variation := "", pad := 10, tip := "") -> MarginContainer:
	var m := MarginContainer.new()
	var b := button("", cb, variation, "", tip)
	m.add_child(b)
	var inner := MarginContainer.new()
	for side: String in ["left", "right"]:
		inner.add_theme_constant_override("margin_" + side, pad)
	for side: String in ["top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, maxi(4, pad - 3))
	inner.add_child(content)
	m.add_child(mute(inner))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_meta("btn", b)
	return m


## Small coloured label, for states such as "New" or "Short".
static func tag(text: String, col := ACCENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(col, 0.12), 4, 0, LINE, Vector4(7, 2, 7, 2)))
	p.add_child(label(text, 13, col, false, 600))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
