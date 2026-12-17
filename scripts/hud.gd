class_name Hud
extends CanvasLayer
## All 2D UI, built in code: the title menu (logo, play / continue, gallery and daily cards, board size), the
## in-game bars (picture title, moves, time, tiles in place, peek, numbers, reshuffle), the solved sheet with
## stars, and modal panels (gallery, pause, settings, statistics, confirm). Tells the world which part of the
## screen the board may use.

signal play(key: String, n: int, daily: bool)
signal resume_saved
signal to_menu
signal reshuffle
signal next_picture
signal again
signal peek(on: bool)
signal numbers_changed
signal ghost_changed
signal layout_changed

var root: Control
var menu_root: Control
var game_root: Control
var sheet_root: Control
var toast_root: Control
var modal_root: Control

# game bar
var btn_back: Button
var btn_numbers: Button
var btn_peek: Button
var btn_shuffle: Button
var title_lbl: Label
var sub_lbl: Label
var moves_box: PanelContainer
var time_box: PanelContainer
var moves_val: Label
var time_val: Label
var place_lbl: Label
var place_bar: ProgressBar
var tutorial: Label

var screen := "menu"
var free_rect := Rect2(0, 0.2, 1, 0.6)
var _modal_open := false
var _sheet_open := false
var _safe := Rect2()
var _landscape := false
var _toasts: Array = []
var _menu_box: VBoxContainer
var _logo: Control
var _sheet: PanelContainer
var _gallery_album := ""
var _gallery_size := 4
var _last_vp := Vector2.ZERO


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.theme = Ui.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	menu_root = _layer_ctrl()
	game_root = _layer_ctrl()
	sheet_root = _layer_ctrl()
	toast_root = _layer_ctrl()
	modal_root = _layer_ctrl()
	_build_game_bar()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize.call_deferred()


func _layer_ctrl() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	return c


func _vp() -> Vector2:
	return root.get_viewport_rect().size


func is_landscape() -> bool:
	return _landscape


func _on_resize() -> void:
	var vs := _vp()
	_landscape = vs.x > vs.y * 1.1
	var win := Vector2(DisplayServer.window_get_size())
	var sa := Rect2(Vector2.ZERO, win)
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		sa = Rect2(DisplayServer.get_display_safe_area())
	var k: Vector2 = vs / win.max(Vector2.ONE)
	_safe = Rect2(sa.position * k, sa.size * k)
	if _safe.size.x < 10:
		_safe = Rect2(Vector2.ZERO, vs)
	if screen == "menu":
		_layout_menu()
	else:
		_layout_game()
	if _sheet_open:
		_layout_sheet()
	layout_changed.emit()


func _process(_delta: float) -> void:
	if _vp() != _last_vp:
		_last_vp = _vp()
		_on_resize()


# ------------------------------------------------------------------ menu

func show_menu() -> void:
	screen = "menu"
	close_sheet()
	game_root.visible = false
	menu_root.visible = true
	for c in menu_root.get_children():
		c.queue_free()
	_build_menu()
	_layout_menu()
	layout_changed.emit()


func _build_menu() -> void:
	_logo = Ui.logo(1.0)
	menu_root.add_child(_logo)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 18)
	menu_root.add_child(_menu_box)
	var has_saved := not Game.current.is_empty() and Photos.has(str(Game.current.get("key", "")))
	var play_b := Ui.button("", true, Ui.GOLD, 36)
	play_b.custom_minimum_size = Vector2(0, 108)
	if has_saved:
		play_b.text = "%s · %s" % [Game.t("continue"), Photos.title(Game.current["key"])]
		play_b.pressed.connect(func():
			Sfx.play("confirm", 0.6)
			resume_saved.emit())
	else:
		play_b.text = Game.t("play")
		play_b.pressed.connect(func():
			Sfx.play("confirm", 0.6)
			play.emit(Game.next_key("", Game.last_size), Game.last_size, false))
	play_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_menu_box.add_child(play_b)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	_menu_box.add_child(cards)
	var any_key: String = Game.current.get("key", Photos.all()[0]) if has_saved else Photos.all()[(Time.get_ticks_msec() / 1000) % Photos.all().size()]
	var g := _card(Game.t("gallery"), "%d / %d" % [Game.solved_count(), Photos.all().size()], any_key, "gallery")
	g.pressed.connect(func():
		Sfx.play("click", 0.5)
		show_gallery())
	cards.add_child(g)
	var dk := Game.daily_key()
	var d := _card(Game.t("daily"), Game.t("daily_done") if Game.daily_done() else Photos.title(dk), dk, "calendar")
	d.pressed.connect(func():
		Sfx.play("confirm", 0.6)
		play.emit(dk, 4, true))
	cards.add_child(d)
	_menu_box.add_child(_size_row(Game.last_size, func(n: int):
		Game.last_size = n
		Game.save()))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_menu_box.add_child(row)
	var bs := Ui.icon_button("stats", 84)
	bs.pressed.connect(show_stats)
	row.add_child(bs)
	var bg := Ui.icon_button("gear", 84)
	bg.pressed.connect(func():
		Sfx.play("click", 0.5)
		show_settings())
	row.add_child(bg)
	var i := 0
	for c in _menu_box.get_children():
		Ui.pop_in.call_deferred(c, 0.06 * i)
		i += 1
	_logo.modulate.a = 0.0
	_logo.create_tween().tween_property(_logo, "modulate:a", 1.0, 0.6)


## A menu card: picture on the left, title + subtitle.
func _card(title: String, sub: String, key: String, icon: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 124)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "hover", "pressed"]:
		var sb := Ui.button_box(st, false)
		sb.bg_color = Color(0.05, 0.045, 0.07, 0.7 if st != "hover" else 0.8)
		if st == "pressed":
			sb.bg_color = Color(0.12, 0.1, 0.08, 0.85)
		sb.set_corner_radius_all(26)
		b.add_theme_stylebox_override(st, sb)
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_top = 12
	h.offset_bottom = -12
	h.offset_right = -10
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var pic := Ui.photo_rect(Photos.thumb(key), 100, 0.16)
	h.add_child(pic)
	var ic := Icon.make(icon, 34, Color(1, 1, 1, 0.95))
	ic.position = Vector2(66, 66)
	pic.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var tl := Ui.label(title, 27, Ui.TEXT, 750, HORIZONTAL_ALIGNMENT_LEFT)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sl := Ui.label(sub, 19, Ui.GOLD, 600, HORIZONTAL_ALIGNMENT_LEFT)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for c in [tl, sl]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)
	b.mouse_entered.connect(func(): Sfx.play("hover", 0.2))
	return b


## "Board size" with four chips.
func _size_row(cur: int, cb: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var chips := []
	for n in Game.SIZES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", -4)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var a := Ui.label(Game.size_label(n), 26, Ui.TEXT, 750)
		var c := Ui.label(Game.t("size_name_%d" % n), 15, Ui.MUTED, 500)
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(a)
		inner.add_child(c)
		b.set_meta("n", n)
		b.set_meta("labels", [a, c])
		chips.append(b)
		h.add_child(b)
	var paint := func(sel: int) -> void:
		for b in chips:
			var on: bool = b.get_meta("n") == sel
			for st in ["normal", "hover", "pressed"]:
				var sb := Ui.button_box(st, on, Ui.GOLD)
				sb.set_corner_radius_all(20)
				sb.content_margin_top = 4
				sb.content_margin_bottom = 4
				if not on:
					sb.bg_color = Color(0.05, 0.045, 0.07, 0.62 if st != "hover" else 0.75)
				b.add_theme_stylebox_override(st, sb)
			var ls: Array = b.get_meta("labels")
			ls[0].add_theme_color_override("font_color", Color(0.14, 0.08, 0.02) if on else Ui.TEXT)
			ls[1].add_theme_color_override("font_color", Color(0.3, 0.18, 0.05) if on else Ui.MUTED)
			ls[0].add_theme_constant_override("outline_size", 0 if on else 4)
			ls[1].add_theme_constant_override("outline_size", 0 if on else 4)
	for b in chips:
		var nn: int = b.get_meta("n")
		b.pressed.connect(func():
			Sfx.play("toggle", 0.5)
			paint.call(nn)
			cb.call(nn))
		b.mouse_entered.connect(func(): Sfx.play("hover", 0.2))
	paint.call(cur)
	v.add_child(h)
	return v


func _layout_menu() -> void:
	if _menu_box == null or not is_instance_valid(_menu_box):
		return
	var vs := _vp()
	var sa := _safe
	if _landscape:
		var w := minf(640.0, vs.x * 0.46)
		_menu_box.custom_minimum_size = Vector2(w, 0)
		_menu_box.size = Vector2(w, 0)
		_menu_box.reset_size()
		var x := sa.end.x - w - 40
		_logo.reset_size()
		var total := _logo.size.y + _menu_box.get_combined_minimum_size().y + 10
		var y0 := maxf(sa.position.y + 10, (vs.y - total) * 0.5)
		_logo.position = Vector2(x + (w - _logo.size.x) * 0.5, y0)
		_menu_box.position = Vector2(x, y0 + _logo.size.y + 10)
		var left := sa.position.x
		free_rect = Rect2(left / vs.x + 0.03, 0.08, (x - left - 50) / vs.x, 0.84)
	else:
		var w := minf(660.0, sa.size.x - 44)
		_menu_box.custom_minimum_size = Vector2(w, 0)
		_menu_box.size = Vector2(w, 0)
		_menu_box.reset_size()
		var h := _menu_box.get_combined_minimum_size().y
		_menu_box.position = Vector2((vs.x - w) * 0.5, sa.end.y - h - 28)
		_logo.reset_size()
		_logo.position = Vector2((vs.x - _logo.size.x) * 0.5, sa.position.y + 24)
		var top := (_logo.position.y + _logo.size.y) / vs.y
		var bottom := (_menu_box.position.y - 12) / vs.y
		free_rect = Rect2(0.1, top, 0.8, maxf(bottom - top, 0.12))


# ------------------------------------------------------------------ game bar

func _build_game_bar() -> void:
	btn_back = Ui.icon_button("menu", 84)
	btn_back.pressed.connect(func():
		Sfx.play("click", 0.5)
		show_pause())
	game_root.add_child(btn_back)
	btn_numbers = Ui.icon_button("hash", 84)
	btn_numbers.pressed.connect(func():
		Game.numbers = not Game.numbers
		Game.save()
		Sfx.play("toggle", 0.5)
		_paint_numbers()
		numbers_changed.emit())
	game_root.add_child(btn_numbers)
	title_lbl = Ui.label("", 32, Ui.TEXT, 800)
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	game_root.add_child(title_lbl)
	sub_lbl = Ui.label("", 19, Ui.GOLD, 600)
	game_root.add_child(sub_lbl)
	moves_box = _stat_box("moves")
	moves_val = moves_box.get_meta("val")
	game_root.add_child(moves_box)
	time_box = _stat_box("time")
	time_val = time_box.get_meta("val")
	game_root.add_child(time_box)
	place_lbl = Ui.label("", 20, Ui.MUTED, 600)
	game_root.add_child(place_lbl)
	place_bar = ProgressBar.new()
	place_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Ui.GOLD
	fg.set_corner_radius_all(5)
	place_bar.add_theme_stylebox_override("background", bg)
	place_bar.add_theme_stylebox_override("fill", fg)
	place_bar.max_value = 1.0
	place_bar.step = 0.0
	game_root.add_child(place_bar)
	btn_peek = Ui.icon_button("eye", 96)
	btn_peek.button_down.connect(func():
		Sfx.play("peek", 0.5)
		peek.emit(true))
	btn_peek.button_up.connect(func(): peek.emit(false))
	game_root.add_child(btn_peek)
	btn_shuffle = Ui.icon_button("shuffle", 96)
	btn_shuffle.pressed.connect(func():
		Sfx.play("click", 0.5)
		confirm(Game.t("restart_q"), func(): reshuffle.emit()))
	game_root.add_child(btn_shuffle)
	tutorial = Ui.label("", 21, Color(1, 0.97, 0.92, 0.85), 500)
	tutorial.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game_root.add_child(tutorial)
	game_root.visible = false
	_paint_numbers()


func _paint_numbers() -> void:
	var ic: Icon = btn_numbers.get_meta("icon")
	ic.color = Ui.GOLD if Game.numbers else Color(0.98, 0.97, 0.95, 0.75)
	ic.queue_redraw()


func _stat_box(key: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := Ui.panel_box(0.62, 22)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	sb.shadow_size = 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var cap := Ui.label(Game.t(key), 16, Ui.MUTED, 700)
	v.add_child(cap)
	var val := Ui.label("0", 38, Ui.TEXT, 800)
	v.add_child(val)
	p.set_meta("val", val)
	p.set_meta("cap", cap)
	return p


func show_game(key: String, n: int, daily: bool) -> void:
	screen = "game"
	close_sheet()
	menu_root.visible = false
	for c in menu_root.get_children():
		c.queue_free()
	_menu_box = null
	game_root.visible = true
	title_lbl.text = Photos.title(key)
	sub_lbl.text = ("%s · %s" % [Game.t("daily"), Game.size_label(n)]) if daily else ("%s · %s" % [Game.size_label(n), Game.t("size_name_%d" % n)])
	(moves_box.get_meta("cap") as Label).text = Game.t("moves")
	(time_box.get_meta("cap") as Label).text = Game.t("time")
	tutorial.text = Game.t("tap_tile") if DisplayServer.is_touchscreen_available() else Game.t("tap_tile_pc")
	tutorial.visible = not Game.seen_tutorial
	_paint_numbers()
	_layout_game()
	layout_changed.emit()
	for c in [btn_back, btn_numbers, title_lbl, sub_lbl, moves_box, time_box, btn_peek, btn_shuffle, place_lbl, place_bar]:
		c.modulate.a = 0.0
		var tw: Tween = c.create_tween()
		tw.tween_property(c, "modulate:a", 1.0, 0.35).set_delay(0.1 + randf() * 0.25)


func _layout_game() -> void:
	var vs := _vp()
	var sa := _safe
	var bsz := 84.0
	if _landscape:
		var x := sa.position.x + 28
		var y := sa.position.y + 26
		var colw := 330.0
		btn_back.position = Vector2(x, y)
		btn_numbers.position = Vector2(x + colw - bsz, y)
		y += bsz + 14
		title_lbl.position = Vector2(x, y)
		title_lbl.size = Vector2(colw, 44)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub_lbl.position = Vector2(x, y + 42)
		sub_lbl.size = Vector2(colw, 28)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		y += 86
		var bw := (colw - 14) * 0.5
		moves_box.position = Vector2(x, y)
		moves_box.size = Vector2(bw, 86)
		time_box.position = Vector2(x + bw + 14, y)
		time_box.size = Vector2(bw, 86)
		y += 86 + 22
		place_lbl.position = Vector2(x, y)
		place_lbl.size = Vector2(colw, 28)
		place_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		place_bar.position = Vector2(x, y + 34)
		place_bar.size = Vector2(colw, 10)
		y += 70
		btn_peek.position = Vector2(x, y)
		btn_shuffle.position = Vector2(x + 96 + 18, y)
		tutorial.position = Vector2(x, sa.end.y - 150)
		tutorial.size = Vector2(colw, 120)
		tutorial.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var left := (x + colw + 30) / vs.x
		free_rect = Rect2(left, 0.05, maxf(sa.end.x / vs.x - left - 0.02, 0.2), 0.9)
	else:
		var x0 := sa.position.x + 22
		var x1 := sa.end.x - 22
		var y := sa.position.y + 18
		btn_back.position = Vector2(x0, y)
		btn_numbers.position = Vector2(x1 - bsz, y)
		title_lbl.position = Vector2(x0 + bsz + 10, y + 2)
		title_lbl.size = Vector2(x1 - x0 - 2 * bsz - 20, 46)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.position = Vector2(x0 + bsz + 10, y + 48)
		sub_lbl.size = Vector2(x1 - x0 - 2 * bsz - 20, 28)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y += bsz + 18
		var bw := minf(200.0, (x1 - x0 - 16) * 0.5)
		var cx := vs.x * 0.5
		moves_box.position = Vector2(cx - bw - 8, y)
		moves_box.size = Vector2(bw, 86)
		time_box.position = Vector2(cx + 8, y)
		time_box.size = Vector2(bw, 86)
		y += 86 + 10
		var bottom_y := sa.end.y - 96 - 26
		btn_peek.position = Vector2(cx - 96 - 14, bottom_y)
		btn_shuffle.position = Vector2(cx + 14, bottom_y)
		place_bar.size = Vector2(minf(360.0, x1 - x0), 10)
		place_bar.position = Vector2(cx - place_bar.size.x * 0.5, bottom_y - 26)
		place_lbl.position = Vector2(x0, bottom_y - 62)
		place_lbl.size = Vector2(x1 - x0, 30)
		place_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bottom := bottom_y - 74
		tutorial.position = Vector2(x0, bottom - 70)
		tutorial.size = Vector2(x1 - x0, 64)
		tutorial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if tutorial.visible:
			bottom -= 70
		var top := y / vs.y
		free_rect = Rect2(0.02, top, 0.96, maxf(bottom / vs.y - top, 0.2))
	if _sheet_open:
		_layout_sheet()


func hide_tutorial() -> void:
	if tutorial.visible:
		var tw := tutorial.create_tween()
		tw.tween_property(tutorial, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func():
			tutorial.visible = false
			tutorial.modulate.a = 1.0
			_layout_game()
			layout_changed.emit())


func set_moves(m: int) -> void:
	if moves_val.text != str(m):
		moves_val.text = str(m)
		_bump(moves_box, 1.04)


func set_time(t: float) -> void:
	time_val.text = Game.format_time(t)


func set_place(k: int, total: int) -> void:
	place_lbl.text = Game.t("in_place") % [k, total]
	var tw := place_bar.create_tween()
	tw.tween_property(place_bar, "value", float(k) / float(maxi(total, 1)), 0.3).set_trans(Tween.TRANS_CUBIC)


func _bump(c: Control, amount := 1.08) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.05)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_bars_visible(on: bool) -> void:
	for c in [btn_peek, btn_shuffle, place_lbl, place_bar, btn_numbers, tutorial]:
		var tw: Tween = c.create_tween()
		tw.tween_property(c, "modulate:a", 1.0 if on else 0.0, 0.3)
	btn_peek.disabled = not on
	btn_shuffle.disabled = not on
	btn_numbers.disabled = not on


# ------------------------------------------------------------------ toasts

func toast(text: String, c: Color, size := 54, y_frac := 0.0, dur := 1.1) -> void:
	var vs := _vp()
	var l := Ui.label(text, size, c, 900)
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.04, 0.85))
	toast_root.add_child(l)
	l.size = Vector2(vs.x, size * 1.6)
	var fr := free_rect
	var y := (fr.position.y + fr.size.y * (0.45 + y_frac)) * vs.y
	var now := Time.get_ticks_msec() / 1000.0
	_toasts = _toasts.filter(func(e): return e[0] > now and is_instance_valid(e[1]))
	for e in _toasts:
		y = maxf(y, e[2] + e[3] * 0.5 + size * 0.7)
	_toasts.append([now + dur * 0.7, l, y, size * 1.6])
	l.position = Vector2(fr.position.x * vs.x + (fr.size.x * vs.x - vs.x) * 0.5, y - l.size.y * 0.5)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 0.4
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(dur * 0.5)
	tw.tween_property(l, "position:y", y - l.size.y * 0.5 - 50, dur * 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 0.0, dur * 0.5)
	tw.tween_callback(l.queue_free)


func confetti(cols: Array) -> void:
	var vs := _vp()
	for side in [-1, 1]:
		var p := CPUParticles2D.new()
		p.amount = 110
		p.one_shot = true
		p.explosiveness = 0.92
		p.lifetime = 3.0
		p.position = Vector2(vs.x * (0.5 + side * 0.5), vs.y * 0.55)
		p.direction = Vector2(-side * 0.55, -1)
		p.spread = 26
		p.initial_velocity_min = 750
		p.initial_velocity_max = 1400
		p.gravity = Vector2(0, 1000)
		p.damping_min = 50
		p.damping_max = 110
		p.angular_velocity_min = -420
		p.angular_velocity_max = 420
		p.scale_amount_min = 7
		p.scale_amount_max = 15
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.75, Color(1, 1, 1, 1))
		p.color_ramp = g
		var cg := Gradient.new()
		cg.set_color(0, cols[0])
		cg.set_color(1, cols[cols.size() - 1])
		for i in range(1, cols.size() - 1):
			cg.add_point(float(i) / (cols.size() - 1), cols[i])
		p.color_initial_ramp = cg
		toast_root.add_child(p)
		p.emitting = true
		get_tree().create_timer(3.4).timeout.connect(p.queue_free)


# ------------------------------------------------------------------ solved sheet

## Bottom sheet over a dim-free screen, so the solved picture stays visible above it.
func show_solved(key: String, n: int, moves: int, time: float, stars: int, par3: int, new_best: bool, daily: bool) -> void:
	close_sheet()
	_sheet_open = true
	set_bars_visible(false)
	_sheet = PanelContainer.new()
	var sb := Ui.panel_box(0.86, 34)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 26
	_sheet.add_theme_stylebox_override("panel", sb)
	sheet_root.add_child(_sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_sheet.add_child(v)
	var title := Ui.label(Game.t("perfect") if stars >= 3 else (Game.t("great") if stars == 2 else Game.t("solved")), 48, Ui.GOLD, 900)
	v.add_child(title)
	var cap := Ui.label(Photos.title(key) + " · " + Game.size_label(n), 22, Ui.MUTED, 600)
	v.add_child(cap)
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 14)
	v.add_child(sr)
	var star_icons := []
	for i in 3:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(72, 72)
		var bgs := Icon.make("star", 72, Color(1, 1, 1, 0.14))
		holder.add_child(bgs)
		var fs := Icon.make("star", 72, Ui.GOLD)
		fs.pivot_offset = Vector2(36, 36)
		fs.scale = Vector2.ZERO
		holder.add_child(fs)
		sr.add_child(holder)
		star_icons.append(fs)
	var stat := HBoxContainer.new()
	stat.alignment = BoxContainer.ALIGNMENT_CENTER
	stat.add_theme_constant_override("separation", 40)
	v.add_child(stat)
	for kv in [[Game.t("moves"), str(moves)], [Game.t("time"), Game.format_time(time)]]:
		var b := VBoxContainer.new()
		b.add_theme_constant_override("separation", -6)
		b.add_child(Ui.label(kv[0], 17, Ui.MUTED, 700))
		b.add_child(Ui.label(kv[1], 40, Ui.TEXT, 800))
		stat.add_child(b)
	var info := ""
	if new_best:
		info = Game.t("new_best")
	elif stars < 3:
		info = Game.t("stars_par") % par3
	if info != "":
		var il := Ui.label(info, 20, Ui.GOLD if new_best else Ui.MUTED, 600)
		v.add_child(il)
		if new_best:
			var tw := il.create_tween().set_loops()
			tw.tween_property(il, "modulate", Color(1.4, 1.3, 1.0), 0.5)
			tw.tween_property(il, "modulate", Color(1, 1, 1), 0.5)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	v.add_child(hb)
	var bg := Ui.icon_button("gallery", 92)
	bg.pressed.connect(func():
		Sfx.play("click", 0.5)
		show_gallery())
	hb.add_child(bg)
	var ba := Ui.icon_button("shuffle", 92)
	ba.pressed.connect(func():
		Sfx.play("click", 0.5)
		close_sheet()
		again.emit())
	hb.add_child(ba)
	var bn := Ui.button(Game.t("next") if not daily else Game.t("gallery"), true, Ui.GOLD, 30)
	bn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bn.custom_minimum_size = Vector2(0, 92)
	bn.pressed.connect(func():
		Sfx.play("confirm", 0.6)
		if daily:
			show_gallery()
		else:
			close_sheet()
			next_picture.emit())
	hb.add_child(bn)
	_layout_sheet()
	layout_changed.emit()
	_relayout_sheet_later.call_deferred()
	# slide up
	var target := _sheet.position
	_sheet.position.y = _vp().y + 20
	var tw2 := _sheet.create_tween()
	tw2.tween_property(_sheet, "position", target, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# stars pop one by one
	for i in stars:
		var s: Icon = star_icons[i]
		var t2 := s.create_tween()
		t2.tween_interval(0.55 + i * 0.32)
		t2.tween_callback(func():
			Sfx.play("star", 0.6, 1.0 + i * 0.12, 0.0)
			Game.vibrate(15))
		t2.tween_property(s, "scale", Vector2.ONE * 1.35, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t2.tween_property(s, "scale", Vector2.ONE, 0.18)
	if new_best:
		get_tree().create_timer(0.55 + stars * 0.32 + 0.1).timeout.connect(func(): Sfx.play("record", 0.6))


func _layout_sheet() -> void:
	if _sheet == null or not is_instance_valid(_sheet):
		return
	var vs := _vp()
	var sa := _safe
	_sheet.size = Vector2(_sheet.size.x, 0)
	_sheet.reset_size()
	if _landscape:
		var w := minf(560.0, vs.x * 0.42)
		_sheet.custom_minimum_size = Vector2(w, 0)
		_sheet.reset_size()
		_sheet.position = Vector2(sa.end.x - w - 30, (vs.y - _sheet.size.y) * 0.5)
		var right := (_sheet.position.x - 30) / vs.x
		free_rect = Rect2(sa.position.x / vs.x + 0.02, 0.06, right - sa.position.x / vs.x - 0.02, 0.88)
	else:
		var w := minf(660.0, sa.size.x - 36)
		_sheet.custom_minimum_size = Vector2(w, 0)
		_sheet.reset_size()
		_sheet.position = Vector2((vs.x - w) * 0.5, sa.end.y - _sheet.size.y - 20)
		var top := (sa.position.y + 120) / vs.y
		var bottom := (_sheet.position.y - 16) / vs.y
		free_rect = Rect2(0.04, top, 0.92, maxf(bottom - top, 0.15))


func _relayout_sheet_later() -> void:
	if _sheet and is_instance_valid(_sheet):
		_sheet.size = Vector2(_sheet.size.x, 0)
		var y := _sheet.position.y
		_layout_sheet()
		if absf(_sheet.position.y - y) > 1.0:
			layout_changed.emit()


func close_sheet() -> void:
	if _sheet and is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null
	if _sheet_open:
		_sheet_open = false
		if screen == "game":
			set_bars_visible(true)
			_layout_game()
			layout_changed.emit()


func sheet_open() -> bool:
	return _sheet_open


# ------------------------------------------------------------------ modals

func modal_open() -> bool:
	return _modal_open


func close_modal() -> void:
	for c in modal_root.get_children():
		c.queue_free()
	_modal_open = false


func _modal(title: String, width := 560.0, closable := true) -> VBoxContainer:
	close_modal()
	_modal_open = true
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_root.add_child(dim)
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.2)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(width, _vp().x - 32), 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	if title != "":
		var hb := HBoxContainer.new()
		v.add_child(hb)
		var t := Ui.label(title, 40, Ui.TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hb.add_child(t)
		if closable:
			var x := Ui.icon_button("close", 68)
			x.pressed.connect(func():
				Sfx.play("back", 0.5)
				_on_close())
			hb.add_child(x)
	Ui.pop_in.call_deferred(panel)
	return v


var _on_close_cb: Callable


func _on_close() -> void:
	close_modal()
	if _on_close_cb.is_valid():
		var cb := _on_close_cb
		_on_close_cb = Callable()
		cb.call()


func show_pause() -> void:
	_on_close_cb = Callable()
	var v := _modal(Game.t("menu"), 520)
	var items := [["resume", true], ["gallery", false], ["new_shuffle", false], ["settings", false], ["menu", false]]
	for it in items:
		var k: String = it[0]
		var b := Ui.button(Game.t(k), it[1])
		b.custom_minimum_size = Vector2(0, 86)
		v.add_child(b)
		match k:
			"resume":
				b.pressed.connect(func():
					Sfx.play("click", 0.5)
					close_modal())
			"gallery":
				b.pressed.connect(func():
					Sfx.play("click", 0.5)
					show_gallery())
			"new_shuffle":
				b.pressed.connect(func():
					Sfx.play("click", 0.5)
					confirm(Game.t("restart_q"), func(): reshuffle.emit()))
			"settings":
				b.pressed.connect(func():
					Sfx.play("click", 0.5)
					show_settings(show_pause))
			"menu":
				b.pressed.connect(func():
					Sfx.play("back", 0.5)
					close_modal()
					to_menu.emit())


func confirm(text: String, yes: Callable) -> void:
	_on_close_cb = Callable()
	var v := _modal("", 540, false)
	var l := Ui.label(text, 29, Ui.TEXT, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	v.add_child(l)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	v.add_child(hb)
	var bn := Ui.button(Game.t("no"))
	var by := Ui.button(Game.t("yes"), true, Ui.PEACH)
	for b in [bn, by]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 84)
		hb.add_child(b)
	bn.pressed.connect(func():
		Sfx.play("back", 0.5)
		close_modal())
	by.pressed.connect(func():
		Sfx.play("confirm", 0.5)
		close_modal()
		yes.call())


func show_settings(back: Callable = Callable()) -> void:
	_on_close_cb = back
	var v := _modal(Game.t("settings"), 600)
	v.add_child(_slider_row(Game.t("sound"), Game.sfx_volume, func(x: float):
		Game.sfx_volume = x
		Game.save()))
	v.add_child(_slider_row(Game.t("music"), Game.music_volume, func(x: float):
		Game.music_volume = x
		Sfx.apply_volume()
		Game.save()))
	v.add_child(_toggle_row(Game.t("numbers"), Game.numbers, func(on: bool):
		Game.numbers = on
		Game.save()
		_paint_numbers()
		numbers_changed.emit()))
	v.add_child(_toggle_row(Game.t("ghost"), Game.ghost, func(on: bool):
		Game.ghost = on
		Game.save()
		ghost_changed.emit()))
	if OS.get_name() == "Android" or Game.flag("autotest"):
		v.add_child(_toggle_row(Game.t("vibration"), Game.vibration, func(on: bool):
			Game.vibration = on
			Game.save()
			Game.vibrate(30)))
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 12)
	var ll := Ui.label(Game.t("language"), 26, Ui.TEXT, 500, HORIZONTAL_ALIGNMENT_LEFT)
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(ll)
	for code in ["en", "ru"]:
		var b := Ui.button("English" if code == "en" else "Русский", Game.lang == code, Ui.GOLD, 22)
		b.custom_minimum_size = Vector2(130, 64)
		b.pressed.connect(func():
			if Game.lang == code:
				return
			Sfx.play("toggle", 0.5)
			Game.lang = code
			Game.save()
			_relocalize()
			show_settings(back))
		lr.add_child(b)
	v.add_child(lr)
	var cr := Ui.label("%s · %s · v%s" % [Game.t("credits"), Game.t("photos_credit"), ProjectSettings.get_setting("application/config/version")], 17, Ui.MUTED)
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cr)


var relocalized: Callable


func _relocalize() -> void:
	if screen == "menu":
		show_menu()
	elif relocalized.is_valid():
		relocalized.call()


func _slider_row(text: String, val: float, cb: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := Ui.label(text, 26, Ui.TEXT, 500, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(170, 64)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(220, 44)
	s.value_changed.connect(cb)
	s.drag_ended.connect(func(_c): Sfx.play("click", 0.6))
	h.add_child(s)
	return h


func _toggle_row(text: String, on: bool, cb: Callable) -> Control:
	var h := HBoxContainer.new()
	var l := Ui.label(text, 25, Ui.TEXT, 500, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var b := Ui.button(Game.t("on") if on else Game.t("off"), on, Ui.GOLD, 22)
	b.custom_minimum_size = Vector2(130, 64)
	var state := [on]
	b.pressed.connect(func():
		state[0] = not state[0]
		Sfx.play("toggle", 0.5)
		cb.call(state[0])
		b.text = Game.t("on") if state[0] else Game.t("off")
		if state[0]:
			Ui.style_primary(b, Ui.GOLD)
		else:
			for st in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(st, Ui.button_box(st, false))
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.remove_theme_color_override(k))
	h.add_child(b)
	return h


func show_stats() -> void:
	Sfx.play("click", 0.5)
	_on_close_cb = Callable()
	var v := _modal(Game.t("stats"), 620)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, minf(_vp().y * 0.62, 820))
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	var st: Dictionary = Game.stats
	var rows := [["pictures", "%d / %d" % [Game.solved_count(), Photos.all().size()]],
		["stars_total", "%d / %d" % [Game.total_stars(), Photos.all().size() * 3 * Game.SIZES.size()]],
		["started", str(int(st.get("started", 0)))], ["solved_n", str(int(st.get("solved", 0)))],
		["moves_total", str(int(st.get("moves", 0)))], ["playtime", Game.format_time(float(st.get("time", 0.0)))]]
	for r in rows:
		inner.add_child(_kv(Game.t(r[0]), r[1]))
	inner.add_child(Ui.label(Game.t("albums"), 28, Ui.GOLD, 800, HORIZONTAL_ALIGNMENT_LEFT))
	for a in Photos.ALBUMS:
		inner.add_child(_kv(Game.t("album_" + a), "%d / %d" % [Game.solved_count(a), Photos.in_album(a).size()]))


func _kv(k: String, v: String) -> Control:
	var h := HBoxContainer.new()
	var a := Ui.label(k, 24, Ui.MUTED, 500, HORIZONTAL_ALIGNMENT_LEFT)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Ui.label(v, 26, Ui.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT))
	return h


# ------------------------------------------------------------------ gallery

func show_gallery(album := "") -> void:
	_on_close_cb = Callable()
	if album == "":
		album = Game.last_album if _gallery_album == "" else _gallery_album
	_gallery_album = album
	_gallery_size = Game.last_size
	var vs := _vp()
	var v := _modal(Game.t("gallery"), minf(vs.x - 24, 1100.0))
	var tabs_sc := ScrollContainer.new()
	tabs_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_sc.custom_minimum_size = Vector2(0, 70)
	v.add_child(tabs_sc)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs_sc.add_child(tabs)
	for a in Photos.ALBUMS:
		var on: bool = a == album
		var b := Ui.button("%s  %d/%d" % [Game.t("album_" + a), Game.solved_count(a), Photos.in_album(a).size()], on, Ui.GOLD, 21)
		b.custom_minimum_size = Vector2(0, 60)
		b.pressed.connect(func():
			Sfx.play("toggle", 0.5)
			Game.last_album = a
			Game.save()
			show_gallery(a))
		tabs.add_child(b)
	var grid_holder := [null]
	v.add_child(_size_row(_gallery_size, func(n: int):
		_gallery_size = n
		Game.last_size = n
		Game.save()
		_fill_gallery(grid_holder[0], album, n)))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var panel_w := minf(vs.x - 24, 1100.0) - 60
	var maxh := vs.y - 420.0 - _safe.position.y - (vs.y - _safe.end.y)
	sc.custom_minimum_size = Vector2(0, clampf(maxh, 300.0, 1400.0))
	v.add_child(sc)
	var grid := GridContainer.new()
	var cols := clampi(int(panel_w / 200.0), 3, 6)
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.set_meta("cell", floorf((panel_w - 14 - (cols - 1) * 12) / cols))
	sc.add_child(grid)
	grid_holder[0] = grid
	_fill_gallery(grid, album, _gallery_size)


func _fill_gallery(grid: GridContainer, album: String, n: int) -> void:
	for c in grid.get_children():
		c.queue_free()
	var cell: float = grid.get_meta("cell")
	var i := 0
	for key in Photos.in_album(album):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(cell, cell + 40)
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxEmpty.new()
			b.add_theme_stylebox_override(st, sb)
		var pic := Ui.photo_rect(Photos.thumb(key), cell, 0.09)
		pic.position = Vector2.ZERO
		pic.size = Vector2(cell, cell)
		b.add_child(pic)
		var st := Game.stars(key, n)
		var best := Game.best_stars(key)
		if best == 0:
			(pic.material as ShaderMaterial).set_shader_parameter("dim", 0.12)
		if st > 0:
			var badge := PanelContainer.new()
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = Color(0.03, 0.02, 0.04, 0.72)
			bsb.set_corner_radius_all(14)
			bsb.content_margin_left = 8
			bsb.content_margin_right = 8
			bsb.content_margin_top = 4
			bsb.content_margin_bottom = 4
			badge.add_theme_stylebox_override("panel", bsb)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_child(Ui.stars(st, 22))
			badge.position = Vector2(8, cell - 42)
			b.add_child(badge)
		var cap := Ui.label(Photos.title(key), 18, Ui.TEXT if best > 0 else Ui.MUTED, 600)
		cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cap.position = Vector2(0, cell + 4)
		cap.size = Vector2(cell, 32)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cap)
		b.pressed.connect(func():
			Sfx.play("confirm", 0.6)
			close_modal()
			play.emit(key, n, false))
		b.mouse_entered.connect(func():
			Sfx.play("hover", 0.2)
			pic.scale = Vector2.ONE * 1.03)
		b.mouse_exited.connect(func(): pic.scale = Vector2.ONE)
		pic.pivot_offset = Vector2(cell, cell) * 0.5
		grid.add_child(b)
		b.modulate.a = 0.0
		b.create_tween().tween_property(b, "modulate:a", 1.0, 0.25).set_delay(0.02 * i)
		i += 1
