class_name UiKit
extends RefCounted
## Colours, fonts, theme and small widget builders shared by every screen. The look is that of a machine hall:
## enamelled steel plates (frame, dock, top bar) that hold sheets of paper; plans are drawn on blueprint.
## The surfaces are painted by tools/textures/make_ui.py.

# on paper
const INK := Color("23291f")
const INK2 := Color("5a5d4b")
const INK3 := Color("8d8b74")
const PAPER := Color("ebe5d3")
const CARD := Color("f7f3e8")
const LINE := Color("c6bea6")
const WELL := Color("ded7c2")
const ACCENT := Color("3d6650")        ## chosen, running, can be pressed
const ACCENT_SOFT := Color("d3dcc6")
const GOOD := Color("386b3d")
const WARN := Color("8f5c05")
const BAD := Color("b02f1d")           ## signal red: only for what is wrong, and for the one button that matters
# on enamel
const ENAMEL := Color("404f46")
const DEEP := Color("27302a")          ## windows of instruments, pressed keys
const CREAM := Color("f2ecd9")
const CREAM2 := Color("bfc4ae")
const LAMP_GOOD := Color("9fcf8f")
const LAMP_WARN := Color("f0bc55")
const LAMP_BAD := Color("ff9077")
# on blueprint
const BLUE := Color("1f3640")
const CHALK := Color("d5e3df")

## Colour of a good wherever it flows: in the flow sheet and over the roads. Finished goods are cream.
const GOODS := {"steel": Color("4f9bd0"), "chemicals": Color("b89420"), "castings": Color("8f7fe0"), "electronics": Color("2fa58a"),
	"parts": Color("c98330"), "explosives": Color("c26fa8"), "engine": Color("7fa636")}

static var _theme: Theme
static var _fonts := {}
static var _tex := {}


## Everything is set in Bahnschrift, the letters of technical drawings and road signs. Others step in where it is missing.
static func font(heading := false, weight := 400) -> Font:
	var k := "%s%d" % [heading, weight]
	if not _fonts.has(k):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Segoe UI", "Noto Sans"])
		f.font_weight = weight
		f.multichannel_signed_distance_field = false
		f.generate_mipmaps = true
		_fonts[k] = f
	return _fonts[k]


## The same with air between the letters, for headings in capitals.
static func spaced(weight := 600, air := 1) -> Font:
	var k := "s%d %d" % [weight, air]
	if not _fonts.has(k):
		var f := FontVariation.new()
		f.base_font = font(true, weight)
		f.spacing_glyph = air
		_fonts[k] = f
	return _fonts[k]


static func good_color(key: String) -> Color:
	return GOODS.get(Defs.base_of(key), Color("e8e0c8"))


static func texture(id: String) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = load("res://assets/ui/%s.png" % id)
	return _tex[id]


static func box(bg: Color, radius := 3, border := 0, border_col := LINE, pad := Vector4(12, 8, 12, 8)) -> StyleBoxFlat:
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


## A painted surface. rim: part of the picture that is not stretched, air: its shadow, which lies outside.
static func surface(id: String, rim: float, air: float, pad: Vector4) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = texture(id)
	s.set_texture_margin_all(rim)
	s.set_expand_margin_all(air)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	return s


## Chosen card in a list.
static func chosen() -> StyleBoxFlat:
	return box(ACCENT_SOFT, 3, 2, ACCENT)


static func choose(b: Button) -> void:
	for k: String in ["normal", "hover"]:
		b.add_theme_stylebox_override(k, chosen())


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", surface("sheet", 36, 14, Vector4(20, 16, 20, 16)))
	_panel(t, "Frame", surface("frame", 36, 14, Vector4(6, 4, 6, 6)))             # holds a heading and a sheet
	_panel(t, "Sheet", surface("paper", 8, 0, Vector4(14, 12, 14, 12)))
	_panel(t, "Plate", surface("plate", 36, 14, Vector4(22, 6, 22, 6)))           # screwed on
	_panel(t, "Card", surface("card", 8, 0, Vector4(12, 10, 12, 10)))
	_panel(t, "Well", box(WELL, 2, 0, LINE, Vector4(10, 8, 10, 8)))
	_panel(t, "Accent", box(ACCENT_SOFT, 2, 1, Color("aebb9d"), Vector4(12, 10, 12, 10)))
	_panel(t, "Alarm", box(Color("f1dccf"), 2, 1, Color("d79c86"), Vector4(12, 10, 12, 10)))
	_panel(t, "TopBar", surface("bar", 36, 14, Vector4(12, 5, 12, 6)))
	_panel(t, "Gauge", _window())
	_panel(t, "Toast", surface("note", 28, 12, Vector4(14, 9, 16, 9)))
	_panel(t, "Plain", StyleBoxEmpty.new())
	_button(t, "Button", CARD, Color("fffdf6"), WELL, INK, Color("b9b197"))
	_button(t, "Primary", ACCENT, Color("497a60"), Color("2d4e3d"), CREAM, Color("2a4738"))
	_button(t, "Signal", BAD, Color("c73f2b"), Color("8c2415"), Color("fff6e8"), Color("7c1f12"))
	_button(t, "Danger", CARD, Color("f6e0d8"), Color("ecc9bd"), BAD, Color("d3a394"))
	_button(t, "Ghost", Color(1, 1, 1, 0), Color(0.16, 0.2, 0.1, 0.09), Color(0.16, 0.2, 0.1, 0.16), INK, Color(0, 0, 0, 0))
	_button(t, "Seg", CARD, Color("fffdf6"), ACCENT, INK, Color("b9b197"), Vector4(10, 6, 10, 6))
	_button(t, "Dark", Color(1, 1, 1, 0), Color(1, 1, 0.9, 0.1), Color(0, 0, 0, 0.3), CREAM, Color(0, 0, 0, 0), Vector4(8, 6, 8, 6))
	_button(t, "Key", Color("4d5e53"), Color("5b6e62"), DEEP, CREAM, Color("2a342d"), Vector4(9, 6, 9, 6))
	_button(t, "Tool", Color(1, 1, 1, 0), Color(1, 1, 0.9, 0.1), DEEP, CREAM, Color(0, 0, 0, 0), Vector4(4, 6, 4, 5))
	_button(t, "Menu", Color(1, 1, 1, 0), Color(1, 1, 0.9, 0.1), Color(0, 0, 0, 0.3), CREAM, Color(0, 0, 0, 0), Vector4(18, 10, 18, 10))
	for k: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(k, "Seg", CREAM)
		for v: String in ["Key", "Tool"]:
			t.set_color(k, v, LAMP_WARN)
	for v: String in ["Dark", "Key", "Tool", "Menu"]:
		for k: String in ["font_disabled_color", "icon_disabled_color"]:
			t.set_color(k, v, Color(CREAM2, 0.45))
	t.set_font_size("font_size", "Menu", 20)
	t.set_font("font", "Menu", font(true, 500))
	t.set_stylebox("background", "ProgressBar", box(Color("cfc8b1"), 1, 0, LINE, Vector4.ZERO))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 1, 0, LINE, Vector4.ZERO))
	t.set_stylebox("panel", "TooltipPanel", surface("note", 28, 0, Vector4(24, 20, 24, 22)))
	t.set_color("font_color", "TooltipLabel", CREAM)
	t.set_font_size("font_size", "TooltipLabel", 14)
	t.set_stylebox("normal", "LineEdit", box(CARD, 2, 1, Color("a9a187"), Vector4(12, 8, 12, 8)))
	t.set_stylebox("focus", "LineEdit", box(Color(1, 1, 1, 0), 2, 2, ACCENT, Vector4(12, 8, 12, 8)))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.3))
	var groove := box(Color("bdb59b"), 1, 0, LINE, Vector4(0, 2, 0, 2))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 1, 0, LINE, Vector4(0, 2, 0, 2)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 1, 0, LINE, Vector4(0, 2, 0, 2)))
	var knob := _knob(18, ACCENT)
	for k: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(k, "HSlider", knob)
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	for k: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(k, "CheckButton", box(Color(0, 0, 0, 0), 2, 0, LINE, Vector4(2, 3, 2, 3)))
	t.set_stylebox("focus", "CheckButton", _focus())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "CheckButton", INK)
	var sb := box(Color(0.2, 0.2, 0.1, 0.06), 2, 0, LINE, Vector4(3, 3, 3, 3))
	var grab := box(Color("b0a98f"), 2, 0, LINE, Vector4(3, 3, 3, 3))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, sb)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, box(INK3, 2, 0, LINE, Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_pressed", bar, box(INK2, 2, 0, LINE, Vector4(3, 3, 3, 3)))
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


## Recessed window of an instrument.
static func _window() -> StyleBoxFlat:
	var s := box(DEEP, 2, 1, Color("1a211c"), Vector4(8, 2, 10, 2))
	s.border_width_bottom = 0
	return s


static func _focus() -> StyleBoxFlat:
	var f := box(Color(0, 0, 0, 0), 3, 2, Color(ACCENT, 0.75), Vector4.ZERO)
	f.set_expand_margin_all(1)
	return f


static func _panel(t: Theme, n: String, s: StyleBox) -> void:
	t.set_type_variation(n, "PanelContainer")
	t.set_stylebox("panel", n, s)


## A key: raised by a darker lower edge, pressed it goes down.
static func _button(t: Theme, n: String, bg: Color, hover: Color, press: Color, fg: Color, line: Color, pad := Vector4(14, 8, 14, 8)) -> void:
	if n != "Button":
		t.set_type_variation(n, "Button")
	var up := func(c: Color) -> StyleBoxFlat:
		var s := box(c, 3, 1, line, pad)
		if line.a > 0.0:
			s.border_width_bottom = 2
		return s
	var down := box(press, 3, 1, line, pad)
	if line.a > 0.0:
		down.border_width_top = 2
	t.set_stylebox("normal", n, up.call(bg))
	t.set_stylebox("hover", n, up.call(hover))
	t.set_stylebox("pressed", n, down)
	t.set_stylebox("hover_pressed", n, down)
	t.set_stylebox("disabled", n, box(Color(WELL, 0.7) if bg.a > 0 and bg.get_luminance() > 0.5 or n in ["Primary", "Signal"] else Color(bg, bg.a * 0.5), 3, 1, Color(LINE, bg.a), pad))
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
			img.set_pixel(x, y, Color((ACCENT if on else Color("a49d85")).lerp(Color.WHITE, k), a))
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


## Heading in capitals, as on the plate of a machine.
static func caps(text: String, size := 14, col := INK2, weight := 600) -> Label:
	var l := label(text, size, col)
	l.uppercase = true
	l.add_theme_font_override("font", spaced(weight, 1))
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


## Picture of a building or a good. An icon stands in for it as long as there is none.
static func pic(id: String, size := 48, col := Color.WHITE) -> TextureRect:
	var tex := Defs.thumb(Defs.model_of(id))
	if tex:
		return image(tex, size, col)
	var r := image(Defs.icon(icon_of(id)), size, Color(INK2, col.a))
	r.texture = padded(r.texture)
	return r


## An icon with air around it, so that it looks as large as a picture.
static func padded(tex: Texture2D) -> Texture2D:
	var a := AtlasTexture.new()
	a.atlas = tex
	var s := tex.get_size()
	a.region = Rect2(Vector2.ZERO, s)
	a.margin = Rect2(s * 0.35, s * 0.7)
	return a


static func icon_of(id: String) -> String:
	if ResourceLoader.exists("res://assets/icons/%s.svg" % id):
		return id
	if id.begins_with("rail") or id.begins_with("loco"):
		return "rail"
	match Defs.BUILDINGS.get(id, {}).get("cat", ""):
		"production": return "build"
		"power": return "power"
		"people": return "workers"
		"logistics": return "truck"
	return "box"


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


## Paper in an enamelled frame with a heading. extra: controls at the right of the heading.
static func sheet(text: String, child: Control, extra: Array = [], size := 14) -> PanelContainer:
	var h := row([spacer(4, 1), caps(text, size, CREAM), spacer()] + extra, 6)
	h.custom_minimum_size.y = 26
	var p := panel(col([h, panel(child, "Sheet")], 3), "Frame")
	p.set_meta("head", h.get_child(1))
	return p


## Small output curve of the last days.
static func spark(values: Callable, col := ACCENT, height := 34.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var v: PackedFloat32Array = values.call()
		var s := c.size
		c.draw_line(Vector2(0, s.y - 0.5), Vector2(s.x, s.y - 0.5), LINE, 1.0)
		if v.size() < 2:
			return
		var most := 0.0001
		for x in v:
			most = maxf(most, x)
		var pts := PackedVector2Array()
		for i in v.size():
			pts.append(Vector2(s.x * i / (v.size() - 1), s.y - 2.0 - (s.y - 7.0) * v[i] / most))
		c.draw_colored_polygon(pts + PackedVector2Array([Vector2(s.x, s.y - 1.0), Vector2(0, s.y - 1.0)]), Color(col, 0.14))
		c.draw_polyline(pts, col, 2.0, true)
		c.draw_circle(pts[-1], 3.0, col))
	return c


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
		p.add_theme_stylebox_override("fill", box(col, 1, 0, LINE, Vector4.ZERO))


## Row of exclusive choices. options: [text] or [text, icon, tooltip].
static func segmented(options: Array, current: int, cb: Callable, grow := true, look := "Seg") -> HBoxContainer:
	var h := row([], 4)
	var g := ButtonGroup.new()
	for i in options.size():
		var o: Array = options[i] if options[i] is Array else [options[i]]
		var b := button(o[0], cb.bind(i), look, o[1] if o.size() > 1 else "", o[2] if o.size() > 2 else "")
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
	p.add_theme_stylebox_override("panel", box(Color(col, 0.14), 2, 1, Color(col, 0.45), Vector4(7, 1, 7, 1)))
	p.add_child(label(text, 13, col, false, 600))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
