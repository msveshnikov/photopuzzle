class_name BoardView
extends Node3D
## The 3D board: a smoked-glass tray and the photo tiles (thick acrylic blocks). Plays every animation: the intro
## drop, the shuffle (the missing piece floats away, the rest scatter), slides with a little lift and lean, wobble
## on blocked taps, a gold glow when a tile reaches home, peeking, and the solve (the missing piece comes back,
## the seams melt into one picture with a shine sweep).

const S := 1.0          # cell spacing
const FOOT := 0.94      # tile size relative to a cell
const H := 0.26         # tile height
const R := 0.07         # tile edge radius
const TRAY_H := 0.22
const PAD := 0.2        # tray margin around the tiles

static var _tile_shader: Shader
static var _font: FontVariation

var fx: Fx
var n := 4
var key := ""
var tex: Texture2D
var pivot: Node3D
var tray: MeshInstance3D
var tray_mat: ShaderMaterial
var sheet: MeshInstance3D
var sheet_mat: ShaderMaterial
var tiles := {}            # home id -> tile root Node3D
var numbers := false
var ghost := 0.12
var accent := Color(1, 0.8, 0.45)

var _tw := {}              # home id -> running Tween
var _tilt := Vector2.ZERO
var _tilt_want := Vector2.ZERO
var _peek := false
var _sheet_tw: Tween
var _bob_t := 0.0
var idle_bob := false


func _ready() -> void:
	if _tile_shader == null:
		_tile_shader = load("res://shaders/tile.gdshader")
		_font = Ui.font(800)
	pivot = Node3D.new()
	add_child(pivot)


func half_extent() -> float:
	return n * S * 0.5 + PAD


func cell_pos(i: int) -> Vector3:
	var c := Vector2i(i % n, i / n)
	return Vector3((c.x - (n - 1) * 0.5) * S, 0.0, (c.y - (n - 1) * 0.5) * S)


## World point -> cell index, or -1.
func cell_at(world: Vector3) -> int:
	var l := pivot.to_local(world)
	var x := int(floor(l.x / S + n * 0.5))
	var y := int(floor(l.z / S + n * 0.5))
	if x < 0 or y < 0 or x >= n or y >= n:
		return -1
	return y * n + x


func top_height() -> float:
	return H


# ------------------------------------------------------------------ build

func setup(size: int, picture: String) -> void:
	for t in _tw.values():
		if t and t.is_valid():
			t.kill()
	_tw.clear()
	for c in pivot.get_children():
		c.queue_free()
	tiles.clear()
	n = size
	key = picture
	tex = Photos.texture(picture)
	accent = Photos.accent(picture)
	_peek = false
	# tray
	tray = MeshInstance3D.new()
	var outer := n * S + PAD * 2.0
	tray.mesh = Meshes.rounded_box(Vector3(outer, TRAY_H, outer), 0.16, 4)
	tray.position.y = -TRAY_H * 0.5 - 0.005
	tray_mat = ShaderMaterial.new()
	tray_mat.shader = load("res://shaders/tray.gdshader")
	tray_mat.set_shader_parameter("photo", tex)
	tray_mat.set_shader_parameter("n", float(n))
	tray_mat.set_shader_parameter("inner", n * S)
	tray_mat.set_shader_parameter("outer", outer)
	tray_mat.set_shader_parameter("ghost", ghost)
	tray_mat.set_shader_parameter("accent", accent)
	tray.material_override = tray_mat
	pivot.add_child(tray)
	# soft contact shadow under the whole board
	var sh := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(outer * 1.5, outer * 1.5)
	sh.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = Meshes.soft_dot(128, 1.4)
	sm.albedo_color = Color(0, 0, 0, 0.55)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sh.material_override = sm
	sh.position.y = -TRAY_H - 0.05
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(sh)
	# tiles
	var mesh := Meshes.rounded_box(Vector3(FOOT * S, H, FOOT * S), R, 4)
	for id in n * n:
		var root := Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.position.y = H * 0.5
		var m := ShaderMaterial.new()
		m.shader = _tile_shader
		m.set_shader_parameter("photo", tex)
		m.set_shader_parameter("home", Vector2(id % n, id / n))
		m.set_shader_parameter("n", float(n))
		m.set_shader_parameter("foot", FOOT)
		m.set_shader_parameter("glow_color", Color(1.0, 0.82, 0.45))
		body.material_override = m
		root.add_child(body)
		var lbl := Label3D.new()
		lbl.text = str(id + 1)
		lbl.font = _font
		lbl.font_size = 64
		lbl.outline_size = 14
		lbl.pixel_size = 0.0034 * (4.0 / maxf(n, 4.0)) * 1.15
		lbl.modulate = Color(1, 1, 1, 0.95)
		lbl.outline_modulate = Color(0, 0, 0, 0.7)
		lbl.rotation_degrees.x = -90.0
		lbl.position = Vector3(-FOOT * 0.32, H + 0.004, -FOOT * 0.3)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.shaded = false
		lbl.visible = numbers
		lbl.render_priority = 1
		lbl.outline_render_priority = 0
		root.add_child(lbl)
		root.set_meta("mat", m)
		root.set_meta("label", lbl)
		root.position = cell_pos(id)
		pivot.add_child(root)
		tiles[id] = root
	# the whole picture as a sheet over the tiles (peek / solved)
	sheet = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(n * S - (1.0 - FOOT) * S, n * S - (1.0 - FOOT) * S)
	sheet.mesh = pm
	sheet.position.y = H + 0.006
	sheet_mat = ShaderMaterial.new()
	sheet_mat.shader = load("res://shaders/photo_plane.gdshader")
	sheet_mat.set_shader_parameter("photo", tex)
	sheet_mat.set_shader_parameter("alpha", 0.0)
	sheet_mat.set_shader_parameter("radius", 0.025 / n * 4.0)
	sheet.material_override = sheet_mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.visible = false
	pivot.add_child(sheet)


func _mat(id: int) -> ShaderMaterial:
	return tiles[id].get_meta("mat")


func set_numbers(on: bool) -> void:
	numbers = on
	for id in tiles:
		(tiles[id].get_meta("label") as Label3D).visible = on and id != n * n - 1


func set_ghost(v: float) -> void:
	ghost = v
	if tray_mat:
		var tw := create_tween()
		tw.tween_method(func(x: float): tray_mat.set_shader_parameter("ghost", x), tray_mat.get_shader_parameter("ghost"), v, 0.4)


## Puts every tile where the puzzle says, without animation. The hole tile is hidden unless solved.
func place_all(p: Puzzle) -> void:
	for i in n * n:
		var id := p.cells[i]
		var t: Node3D = tiles[id]
		if _tw.has(id) and _tw[id].is_valid():
			_tw[id].kill()
		t.position = cell_pos(i)
		t.rotation = Vector3.ZERO
		t.scale = Vector3.ONE
		t.visible = true
	var hole_tile: Node3D = tiles[n * n - 1]
	hole_tile.visible = p.is_solved()
	set_numbers(numbers)
	sheet.visible = false
	sheet_mat.set_shader_parameter("alpha", 0.0)


# ------------------------------------------------------------------ animations

## Tiles fall onto the tray in a diagonal wave: the complete picture, or the position of `p` (hole hidden).
func intro(p: Puzzle = null, delay := 0.0) -> float:
	var dur := 0.0
	sheet.visible = false
	sheet_mat.set_shader_parameter("alpha", 0.0)
	var where := {}
	for i in n * n:
		where[p.cells[i] if p else i] = i
	for id in tiles:
		var t: Node3D = tiles[id]
		var cell_i: int = where[id]
		var c := Vector2i(cell_i % n, cell_i / n)
		var d := delay + (c.x + c.y) * 0.045
		var target := cell_pos(cell_i)
		if p and id == n * n - 1 and not p.is_solved():
			t.visible = false
			continue
		t.visible = true
		t.position = target + Vector3(0, 3.0 + (c.x + c.y) * 0.1, -0.6)
		t.rotation = Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		t.scale = Vector3.ONE * 0.7
		var tw := create_tween().set_parallel(true)
		tw.tween_property(t, "position", target, 0.55).set_delay(d).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "rotation", Vector3.ZERO, 0.45).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(t, "scale", Vector3.ONE, 0.4).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw[id] = tw
		dur = maxf(dur, d + 0.55)
	return dur


## From the solved picture to the shuffled position: the missing piece floats up and away, then every tile hops
## to its new cell along an arc. Returns the duration.
func scatter(p: Puzzle, delay := 0.0) -> float:
	var hole_id := n * n - 1
	var ht: Node3D = tiles[hole_id]
	ht.visible = true
	ht.position = cell_pos(hole_id)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ht, "position", cell_pos(hole_id) + Vector3(0.6, 4.5, -1.5), 0.7).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ht, "rotation", Vector3(-0.6, 0.8, 0.3), 0.7).set_delay(delay)
	tw.tween_property(ht, "scale", Vector3.ONE * 0.3, 0.7).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func(): ht.visible = false)
	_tw[hole_id] = tw
	var start := delay + 0.45
	var end := start
	for i in n * n:
		var id := p.cells[i]
		if id == hole_id:
			continue
		var t: Node3D = tiles[id]
		var from := t.position
		var to := cell_pos(i)
		var d := start + randf() * 0.35
		var dur := 0.5 + minf(from.distance_to(to) * 0.05, 0.25)
		var hop := 0.45 + from.distance_to(to) * 0.08
		var arc := func(k: float) -> void:
			var pos := from.lerp(to, k)
			pos.y = sin(k * PI) * hop
			t.position = pos
			t.rotation = Vector3(sin(k * PI) * 0.25 * signf(to.z - from.z), 0, -sin(k * PI) * 0.25 * signf(to.x - from.x))
		var tt := create_tween()
		tt.tween_interval(d)
		tt.tween_method(arc, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tt.tween_callback(func(): _land(t))
		_tw[id] = tt
		end = maxf(end, d + dur)
	return end


func _land(t: Node3D) -> void:
	t.rotation = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(t, "scale", Vector3(1.05, 0.85, 1.05), 0.06)
	tw.tween_property(t, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Animates slides from Puzzle.slide(). `quick` is used by the menu demo.
func slide(moves: Array, quick := false) -> float:
	var dur := 0.11 if quick else 0.15
	for k in moves.size():
		var mv: Dictionary = moves[k]
		var id: int = mv["tile"]
		var t: Node3D = tiles[id]
		if _tw.has(id) and _tw[id].is_valid():
			_tw[id].kill()
		var from := t.position
		from.y = 0.0
		var to := cell_pos(mv["to"])
		var dir := (to - from).normalized()
		var step := func(x: float) -> void:
			var pos := from.lerp(to, x)
			var s := sin(clampf(x, 0.0, 1.0) * PI)
			pos.y = s * 0.07
			t.position = pos
			t.rotation = Vector3(dir.z * s * 0.12, 0, -dir.x * s * 0.12)
		var tw := create_tween()
		tw.tween_method(step, 0.0, 1.0, dur + k * 0.015).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			t.position = to
			t.rotation = Vector3.ZERO)
		_tw[id] = tw
	return dur + moves.size() * 0.015


## Blocked tap: the tile shivers.
func wobble(id: int) -> void:
	if not tiles.has(id):
		return
	var t: Node3D = tiles[id]
	if _tw.has(id) and _tw[id].is_valid() and _tw[id].is_running():
		return
	var base := t.position
	var tw := create_tween()
	for k in 4:
		var a := 0.05 * (1.0 - k * 0.22) * (1 if k % 2 == 0 else -1)
		tw.tween_property(t, "rotation", Vector3(0, a, a * 0.6), 0.04)
	tw.tween_property(t, "rotation", Vector3.ZERO, 0.05)
	tw.tween_callback(func(): t.position = base)


## A tile arrived at its home cell: warm glow + sparkle.
func glow_home(id: int) -> void:
	var m := _mat(id)
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("glow", v), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if fx:
		var p: Vector3 = pivot.to_global(tiles[id].position + Vector3(0, H, 0))
		fx.burst(p, Color(1.0, 0.85, 0.5), 8, 1.6, 0.1, "spark", 0.55, -1.0)


func flash(id: int, strength := 1.0) -> void:
	var m := _mat(id)
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("flash", v), strength, 0.0, 0.5)


## Hold to peek at the whole picture.
func set_peek(on: bool) -> void:
	if on == _peek:
		return
	_peek = on
	if _sheet_tw and _sheet_tw.is_valid():
		_sheet_tw.kill()
	sheet.visible = true
	_sheet_tw = create_tween()
	_sheet_tw.tween_method(func(v: float): sheet_mat.set_shader_parameter("alpha", v),
		sheet_mat.get_shader_parameter("alpha"), 0.94 if on else 0.0, 0.18 if on else 0.25)
	if not on:
		_sheet_tw.tween_callback(func(): sheet.visible = false)


## The missing piece flies back home and the seams melt. Returns the duration until the picture is whole.
func solve_anim() -> float:
	var hole_id := n * n - 1
	var ht: Node3D = tiles[hole_id]
	var home := cell_pos(hole_id)
	ht.visible = true
	(ht.get_meta("label") as Label3D).visible = false
	ht.position = home + Vector3(0.5, 4.0, -1.2)
	ht.rotation = Vector3(-0.5, 0.7, 0.3)
	ht.scale = Vector3.ONE * 0.4
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ht, "position", home, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ht, "rotation", Vector3.ZERO, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ht, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		_land(ht)
		Sfx.play("drop", 0.8)
		Game.vibrate(40)
		if fx:
			fx.ring(pivot.to_global(home + Vector3(0, H + 0.02, 0)), accent.lightened(0.3), 2.4, 0.5)
			fx.burst(pivot.to_global(home + Vector3(0, H, 0)), Color(1, 0.9, 0.65), 26, 3.0, 0.12, "dot", 0.8)
		for id in tiles:
			(tiles[id].get_meta("label") as Label3D).visible = false
		# glow wave from the last tile across the board
		for id in tiles:
			var c := Vector2i(id % n, id / n)
			var d := ((n - 1 - c.x) + (n - 1 - c.y)) * 0.05
			var m := _mat(id)
			var g := create_tween()
			g.tween_interval(d)
			g.tween_method(func(v: float): m.set_shader_parameter("glow", v), 0.0, 0.9, 0.12)
			g.tween_method(func(v: float): m.set_shader_parameter("glow", v), 0.9, 0.0, 0.5)
		# the seams melt into one picture
		sheet.visible = true
		var st := create_tween()
		st.tween_interval(0.35 + n * 0.05)
		st.tween_method(func(v: float): sheet_mat.set_shader_parameter("alpha", v), 0.0, 1.0, 0.6)
		st.tween_method(func(v: float): sheet_mat.set_shader_parameter("shine", v), -0.4, 1.4, 1.1).set_trans(Tween.TRANS_SINE)
		st.tween_callback(func(): sheet_mat.set_shader_parameter("shine", -1.0))
		var tp := create_tween()
		tp.tween_method(func(v: float): tray_mat.set_shader_parameter("pulse", v), 1.0, 0.0, 1.4))
	_tw[hole_id] = tw
	return 0.6 + 0.35 + n * 0.05 + 0.6


## Solved picture shown straight away (e.g. re-entering a solved board).
func show_whole() -> void:
	for id in tiles:
		tiles[id].visible = true
		tiles[id].position = cell_pos(id)
		(tiles[id].get_meta("label") as Label3D).visible = false
	sheet.visible = true
	sheet_mat.set_shader_parameter("alpha", 1.0)


## Board leans a little towards the pointer (normalized -1..1).
func lean(v: Vector2) -> void:
	_tilt_want = v.clamp(Vector2(-1, -1), Vector2(1, 1))


func _process(delta: float) -> void:
	_tilt = _tilt.lerp(_tilt_want, minf(1.0, delta * 4.0))
	_bob_t += delta
	var bob := Vector3.ZERO
	if idle_bob:
		bob = Vector3(sin(_bob_t * 0.7) * 0.02, 0, cos(_bob_t * 0.55) * 0.02)
	pivot.rotation = Vector3(_tilt.y * 0.035, 0, -_tilt.x * 0.035) + bob
