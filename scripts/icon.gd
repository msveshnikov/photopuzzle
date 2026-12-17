class_name Icon
extends Control
## Vector icons drawn in code (the font has no symbol glyphs).

var kind := "menu"
var color := Color(0.98, 0.97, 0.95)


static func make(k: String, size := 36.0, col := Color(0.98, 0.97, 0.95)) -> Icon:
	var i := Icon.new()
	i.kind = k
	i.color = col
	i.custom_minimum_size = Vector2(size, size)
	i.size = Vector2(size, size)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func set_kind(k: String) -> void:
	kind = k
	queue_redraw()


func _star_points(c: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + k * PI / 5.0
		var r := r_out if k % 2 == 0 else r_in
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var w := maxf(2.5, s.y * 0.1)
	match kind:
		"menu":
			for k in 3:
				var y := s.y * (0.24 + 0.26 * k)
				draw_line(Vector2(s.x * 0.12, y), Vector2(s.x * 0.88, y), color, w, true)
		"back":
			draw_polyline(PackedVector2Array([Vector2(s.x * 0.62, s.y * 0.14), Vector2(s.x * 0.26, s.y * 0.5),
				Vector2(s.x * 0.62, s.y * 0.86)]), color, w * 1.2, true)
		"next":
			draw_polyline(PackedVector2Array([Vector2(s.x * 0.38, s.y * 0.14), Vector2(s.x * 0.74, s.y * 0.5),
				Vector2(s.x * 0.38, s.y * 0.86)]), color, w * 1.2, true)
		"eye":
			var pts := PackedVector2Array()
			for k in 25:
				var t := k / 24.0
				pts.append(Vector2(s.x * (0.06 + 0.88 * t), c.y - sin(t * PI) * s.y * 0.3))
			for k in 25:
				var t := 1.0 - k / 24.0
				pts.append(Vector2(s.x * (0.06 + 0.88 * t), c.y + sin(t * PI) * s.y * 0.3))
			draw_polyline(pts, color, w * 0.9, true)
			draw_circle(c, s.x * 0.16, color)
			draw_circle(c + Vector2(-s.x * 0.05, -s.y * 0.05), s.x * 0.05, Color(0, 0, 0, 0.5))
		"hash":
			for k in 2:
				var x := s.x * (0.38 + 0.26 * k)
				draw_line(Vector2(x + s.x * 0.04, s.y * 0.12), Vector2(x - s.x * 0.04, s.y * 0.88), color, w, true)
				var y := s.y * (0.37 + 0.27 * k)
				draw_line(Vector2(s.x * 0.12, y), Vector2(s.x * 0.88, y), color, w, true)
		"shuffle":
			draw_arc(c, s.x * 0.36, deg_to_rad(-60), deg_to_rad(250), 28, color, w, true)
			var a := deg_to_rad(-60)
			var tip := c + Vector2(cos(a), sin(a)) * s.x * 0.36
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-s.x * 0.2, -s.y * 0.06), tip + Vector2(s.x * 0.06, -s.y * 0.06),
				tip + Vector2(-s.x * 0.04, s.y * 0.18)]), color)
		"gear":
			for k in 8:
				var a := k * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * s.x * 0.22, c + Vector2(cos(a), sin(a)) * s.x * 0.44, color, w * 1.4)
			draw_circle(c, s.x * 0.3, color)
			draw_circle(c, s.x * 0.12, Color(0.08, 0.07, 0.1))
		"stats":
			for k in 3:
				var hgt: float = s.y * [0.35, 0.6, 0.8][k]
				draw_rect(Rect2(s.x * (0.14 + 0.27 * k), s.y * 0.9 - hgt, s.x * 0.18, hgt), color)
		"close":
			draw_line(s * 0.22, s * 0.78, color, w, true)
			draw_line(Vector2(s.x * 0.78, s.y * 0.22), Vector2(s.x * 0.22, s.y * 0.78), color, w, true)
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.28, s.y * 0.16), Vector2(s.x * 0.86, s.y * 0.5),
				Vector2(s.x * 0.28, s.y * 0.84)]), color)
		"star":
			draw_colored_polygon(_star_points(c + Vector2(0, s.y * 0.03), s.x * 0.5, s.x * 0.21), color)
		"gallery":
			var r := Rect2(s.x * 0.08, s.y * 0.16, s.x * 0.84, s.y * 0.68)
			draw_rect(r, color, false, w * 0.8)
			draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.14, s.y * 0.78), Vector2(s.x * 0.4, s.y * 0.44),
				Vector2(s.x * 0.58, s.y * 0.66), Vector2(s.x * 0.68, s.y * 0.54), Vector2(s.x * 0.86, s.y * 0.78)]), color)
			draw_circle(Vector2(s.x * 0.7, s.y * 0.33), s.x * 0.07, color)
		"calendar":
			draw_rect(Rect2(s.x * 0.1, s.y * 0.18, s.x * 0.8, s.y * 0.7), color, false, w * 0.8)
			draw_rect(Rect2(s.x * 0.1, s.y * 0.18, s.x * 0.8, s.y * 0.18), color)
			for k in 2:
				draw_line(Vector2(s.x * (0.3 + 0.4 * k), s.y * 0.06), Vector2(s.x * (0.3 + 0.4 * k), s.y * 0.26), color, w)
			draw_rect(Rect2(s.x * 0.56, s.y * 0.56, s.x * 0.18, s.y * 0.18), color)
		"check":
			draw_polyline(PackedVector2Array([Vector2(s.x * 0.14, s.y * 0.52), Vector2(s.x * 0.4, s.y * 0.78),
				Vector2(s.x * 0.88, s.y * 0.24)]), color, w * 1.3, true)
		"grid":
			for k in 3:
				for j in 3:
					draw_rect(Rect2(s.x * (0.1 + 0.28 * k), s.y * (0.1 + 0.28 * j), s.x * 0.24, s.y * 0.24), color)
