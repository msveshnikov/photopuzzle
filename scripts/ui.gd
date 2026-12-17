class_name Ui
extends RefCounted
## Theme and widget helpers: smoky glass panels with a thin light edge, warm gold accent, Rubik everywhere.

const INK := Color(0.045, 0.04, 0.065, 0.78)
const EDGE := Color(1.0, 0.96, 0.9, 0.16)
const TEXT := Color(0.97, 0.96, 0.94)
const MUTED := Color(0.74, 0.72, 0.76)
const GOLD := Color(1.0, 0.78, 0.4)
const PEACH := Color(1.0, 0.56, 0.42)
const CYAN := Color(0.45, 0.86, 1.0)
const GREEN := Color(0.45, 0.9, 0.6)

static var _theme: Theme
static var fonts := {}
static var accent := GOLD      # follows the current picture


static func font(weight := 500) -> FontVariation:
	if fonts.has(weight):
		return fonts[weight]
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/Rubik.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	fonts[weight] = f
	return f


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = 26
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", button_box(state, false))
	t.set_font("font", "Button", font(650))
	t.set_font_size("font_size", "Button", 28)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.55))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0.02, 0.015, 0.03, 0.75))
	t.set_constant("outline_size", "Label", 4)
	var grab := StyleBoxFlat.new()
	grab.bg_color = GOLD
	grab.set_corner_radius_all(8)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(1, 1, 1, 0.12)
	sl.set_corner_radius_all(6)
	sl.content_margin_top = 6
	sl.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var gi := _circle_tex(34, Color(1, 0.98, 0.94))
	t.set_icon("grabber", "HSlider", gi)
	t.set_icon("grabber_highlight", "HSlider", gi)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(1, 1, 1, 0.25)
	sc.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", sc)
	t.set_stylebox("grabber_highlight", "VScrollBar", sc)
	t.set_stylebox("grabber_pressed", "VScrollBar", sc)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	_theme = t
	return t


static func _circle_tex(size: int, col: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func panel_box(alpha := 0.8, radius := 28, edge := EDGE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(INK.r, INK.g, INK.b, alpha)
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, 6)
	s.content_margin_left = 30
	s.content_margin_right = 30
	s.content_margin_top = 24
	s.content_margin_bottom = 24
	s.anti_aliasing = true
	return s


static func button_box(state: String, primary: bool, acc := GOLD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var base := acc if primary else Color(1, 1, 1, 0.08)
	var border := acc.lightened(0.25) if primary else Color(1, 1, 1, 0.16)
	match state:
		"hover":
			base = base.lightened(0.1) if primary else Color(1, 1, 1, 0.14)
			border = border.lightened(0.2)
		"pressed":
			base = base.darkened(0.2) if primary else Color(1, 1, 1, 0.04)
		"disabled":
			base = Color(1, 1, 1, 0.04)
			border = Color(1, 1, 1, 0.08)
		"focus":
			s.draw_center = false
			border = Color(1, 1, 1, 0.0)
	s.bg_color = base
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(24)
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	if primary and state != "focus":
		s.shadow_color = Color(acc.r, acc.g, acc.b, 0.3)
		s.shadow_size = 16
		s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s


static func style_primary(b: Button, acc := GOLD) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, button_box(st, true, acc))
	var dark := Color(0.12, 0.07, 0.03)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, dark)


static func button(text: String, primary := false, acc := GOLD, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	if primary:
		style_primary(b, acc)
		b.add_theme_font_override("font", font(750))
	b.mouse_entered.connect(func(): Sfx.play("hover", 0.2))
	return b


static func label(text: String, size := 26, color := TEXT, weight := 500, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Round glass button with a vector icon.
static func icon_button(kind: String, size := 76.0, tint := Color(0.98, 0.97, 0.95)) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(size, size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := button_box(st, false)
		sb.set_corner_radius_all(int(size * 0.5))
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		sb.bg_color = Color(0.05, 0.045, 0.07, 0.62 if st != "hover" else 0.75)
		if st == "pressed":
			sb.bg_color = Color(0.15, 0.12, 0.08, 0.8)
		b.add_theme_stylebox_override(st, sb)
	var ic := Icon.make(kind, size * 0.46, tint)
	ic.position = Vector2(size * 0.27, size * 0.27)
	b.add_child(ic)
	b.set_meta("icon", ic)
	b.mouse_entered.connect(func(): Sfx.play("hover", 0.2))
	return b


## Stars "★★☆" as a row of icons.
static func stars(count: int, size := 28.0, total := 3) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(size * 0.12))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in total:
		var on := i < count
		h.add_child(Icon.make("star", size, GOLD if on else Color(1, 1, 1, 0.22)))
	return h


## The logo: "PHOTO PUZZLE" over a big golden "15".
static func logo(size := 1.0) -> Control:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", int(-26 * size))
	var top := label("%s  %s" % [Game.t("title_a"), Game.t("title_b")], int(52 * size), TEXT, 800)
	top.add_theme_constant_override("outline_size", int(10 * size))
	top.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.04, 0.7))
	box.add_child(top)
	var big := label("15", int(190 * size), GOLD, 900)
	big.add_theme_constant_override("outline_size", int(16 * size))
	big.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.02, 0.85))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/gold_text.gdshader")
	big.material = mat
	box.add_child(big)
	return box


## A square picture with rounded corners.
static func photo_rect(tex: Texture2D, size: float, radius := 0.08) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.custom_minimum_size = Vector2(size, size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/round_rect.gdshader")
	m.set_shader_parameter("radius", radius)
	r.material = m
	return r


static func pop_in(c: Control, delay := 0.0) -> void:
	if not is_instance_valid(c):
		return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 0.9
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.34).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(delay)
