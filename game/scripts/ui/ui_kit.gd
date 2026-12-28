class_name UiKit
extends RefCounted
## Theme and small widget helpers. Panels are generated 3px-per-dot frames.

const INK := Color("393440")
const PAPER := Color("dfd2be")
const PAPER_DIM := Color("c9bba4")
const NIGHT := Color("343a48")
const NIGHT_HI := Color("4c4f63")
const WARM := Color("a77d68")
const ROSE := Color("c69a98")
const SAGE := Color("9fae96")
const LILAC := Color("b9a3b4")
const GOLD := Color("f0d08a")
const CREAM := Color("f4ead6")

static var font: FontFile
static var bold: FontFile

static func frame(fill: Color, edge: Color, hi: Color, margin := 18) -> StyleBoxTexture:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	for i in 9:
		for p: Vector2i in [Vector2i(i, 0), Vector2i(i, 8), Vector2i(0, i), Vector2i(8, i)]:
			img.set_pixelv(p, edge)
	for i in range(1, 8):
		img.set_pixel(i, 1, hi)
		img.set_pixel(i, 7, fill.darkened(0.22))
	for p: Vector2i in [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 8), Vector2i(8, 8)]:
		img.set_pixelv(p, Color.TRANSPARENT)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(7, 1), Vector2i(1, 7), Vector2i(7, 7)]:
		img.set_pixelv(p, edge)
	img.resize(27, 27, Image.INTERPOLATE_NEAREST)
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(img)
	s.set_texture_margin_all(9)
	s.set_content_margin_all(margin)
	return s

static func _font(path: String) -> FontFile:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return f

static func theme() -> Theme:
	font = _font("res://assets/fonts/Galmuri11.ttf")
	bold = _font("res://assets/fonts/Galmuri11-Bold.ttf")
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 24
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", 6)
	t.set_stylebox("panel", "PanelContainer", frame(PAPER, INK, CREAM))
	t.set_stylebox("normal", "Button", frame(WARM, INK, Color("c79c84"), 14))
	t.set_stylebox("hover", "Button", frame(Color("bd9079"), CREAM, Color("e2bda6"), 14))
	t.set_stylebox("pressed", "Button", frame(Color("8a6454"), INK, Color("8a6454"), 14))
	t.set_stylebox("disabled", "Button", frame(Color("8d877f"), Color("5f5b5e"), Color("9b958c"), 14))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color("cbc4b6"))
	t.set_stylebox("panel", "TooltipPanel", frame(NIGHT, INK, NIGHT_HI, 12))
	t.set_color("font_color", "TooltipLabel", CREAM)
	return t

static func label(text: String, size := 24, color := INK, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if heavy:
		l.add_theme_font_override("font", bold)
	return l

static func wrapped(text: String, width: int, size := 24, color := INK) -> Label:
	var l := label(keep_words(text), size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

## Korean may break inside a word by default; word joiners keep words whole.
static func keep_words(text: String) -> String:
	var out := ""
	for i in text.length():
		out += text[i]
		if i + 1 < text.length() and text[i] not in " \n" and text[i + 1] not in " \n":
			out += "\u2060"
	return out

static func button(text: String, action: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		action.call())
	return b

static func main_button(text: String, action: Callable) -> Button:
	var b := button(text, action)
	b.add_theme_stylebox_override("normal", frame(Color("7f8f76"), INK, SAGE, 14))
	b.add_theme_stylebox_override("hover", frame(Color("92a388"), CREAM, Color("bccab2"), 14))
	return b

static func panel(dark := false) -> PanelContainer:
	var p := PanelContainer.new()
	if dark:
		p.add_theme_stylebox_override("panel", frame(NIGHT, INK, NIGHT_HI))
	return p

static func column(gap := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func row(gap := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func line(color := Color("b4aa91")) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size.y = 3
	return r
