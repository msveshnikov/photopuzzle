class_name World
extends Node3D
## Camera, lights, glow and the blurred-photo background. The camera fits the board into the part of the screen
## the HUD leaves free (portrait and landscape), glides when that part changes, and can shake a little.

const PITCH := 64.0     # degrees down from the horizon

var env: Environment
var cam: Camera3D
var sun: DirectionalLight3D
var bg_rect: ColorRect
var bg_mat: ShaderMaterial
var free_rect := Rect2(0, 0, 1, 1)   # normalized screen rect where the board must fit
var half_extent := 2.2
var menu_mode := false
var zoom := 1.0                      # extra multiplier on the fitted distance (win close-up etc.)

var _key := ""
var _shake := 0.0
var _shake_t := 0.0
var _dist := 8.0
var _dist_want := 8.0
var _h := 0.0
var _h_want := 0.0
var _v := 0.0
var _v_want := 0.0
var _yaw_drift := 0.0
var _parallax := Vector2.ZERO
var _snap := true
var _fit_key := ""


func _ready() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	bg_rect = ColorRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = load("res://shaders/bg.gdshader")
	bg_rect.material = bg_mat
	bg.add_child(bg_rect)

	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -10
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.8)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7:
		env.set_glow_level(i, i in [1, 2, 3, 4])
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -32, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-22, 150, 0)
	rim.light_energy = 0.45
	rim.light_color = Color(0.7, 0.8, 1.0)
	add_child(rim)

	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 300.0
	add_child(cam)
	cam.current = true
	_apply_msaa()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


## 3D MSAA is off on Android only (Mali + Godot MSAA leak / crashes; see the global notes).
func _apply_msaa() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if OS.get_name() == "Android" else Viewport.MSAA_2X


func _on_resize() -> void:
	var s := get_viewport().get_visible_rect().size
	bg_mat.set_shader_parameter("aspect", Vector2(s.x / s.y, 1.0) if s.x > s.y else Vector2(1.0, s.y / s.x))
	fit()


## Crossfades the background to another picture.
func set_picture(key: String, dur := 1.2) -> void:
	if key == _key:
		return
	var tex := Photos.blurred(key)
	var acc := Photos.accent(key)
	if _key == "" or dur <= 0.0:
		bg_mat.set_shader_parameter("tex_a", tex)
		bg_mat.set_shader_parameter("tex_b", tex)
		bg_mat.set_shader_parameter("blend", 0.0)
		bg_mat.set_shader_parameter("accent", acc)
	else:
		# whatever is shown now becomes A, the new picture B
		var cur_blend: float = bg_mat.get_shader_parameter("blend")
		if cur_blend > 0.5:
			bg_mat.set_shader_parameter("tex_a", bg_mat.get_shader_parameter("tex_b"))
		bg_mat.set_shader_parameter("tex_b", tex)
		bg_mat.set_shader_parameter("blend", 0.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_method(func(v: float): bg_mat.set_shader_parameter("blend", v), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
		tw.tween_method(func(v: Color): bg_mat.set_shader_parameter("accent", v), bg_mat.get_shader_parameter("accent"), acc, dur)
	_key = key


func set_dim(v: float, dur := 0.8) -> void:
	var tw := create_tween()
	tw.tween_method(func(x: float): bg_mat.set_shader_parameter("dim", x), bg_mat.get_shader_parameter("dim"), v, dur)


func pulse(strength := 1.0) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float): bg_mat.set_shader_parameter("pulse", v), strength, 0.0, 1.6)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Board half size (world units) and the normalized screen rect it must fit in.
func frame(half: float, rect: Rect2, snap := false) -> void:
	half_extent = half
	free_rect = rect
	_snap = _snap or snap
	fit()


func fit() -> void:
	if cam == null:
		return
	var vs := get_viewport().get_visible_rect().size
	if vs.x < 2 or vs.y < 2:
		return
	var aspect := vs.x / vs.y
	var h := half_extent
	var top := 0.32
	var pts := [Vector3(-h, top, -h), Vector3(h, top, -h), Vector3(-h, -0.2, h), Vector3(h, -0.2, h),
		Vector3(-h, top, h), Vector3(h, top, h), Vector3(-h, -0.2, -h), Vector3(h, -0.2, -h)]
	var pitch := deg_to_rad(PITCH)
	var tan_v := tan(deg_to_rad(cam.fov) * 0.5)
	var tan_h := tan_v * aspect
	var rx := free_rect.size.x
	var ry := free_rect.size.y
	var lo := 1.0
	var hi := 120.0
	for _i in 32:
		var d := (lo + hi) * 0.5
		var r := _project_bounds(pts, d, pitch, tan_h, tan_v)
		if r.size.x <= rx * 0.96 and r.size.y <= ry * 0.96:
			hi = d
		else:
			lo = d
	_dist_want = hi
	var r2 := _project_bounds(pts, _dist_want, pitch, tan_h, tan_v)
	var off := free_rect.get_center() - r2.get_center()
	_h_want = -off.x * 2.0 * tan_h * _dist_want
	_v_want = off.y * 2.0 * tan_v * _dist_want
	if _snap:
		_snap = false
		_dist = _dist_want
		_h = _h_want
		_v = _v_want
		_place(0.0)


func _project_bounds(pts: Array, d: float, pitch: float, tan_h: float, tan_v: float) -> Rect2:
	var cp := Vector3(0, sin(pitch) * d, cos(pitch) * d)
	var basis := Basis.from_euler(Vector3(-pitch, 0, 0))
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in pts:
		var v: Vector3 = basis.inverse() * (p - cp)
		var z := -v.z
		var sx := (v.x / (z * tan_h)) * 0.5 + 0.5
		var sy := 0.5 - (v.y / (z * tan_v)) * 0.5
		mn = Vector2(minf(mn.x, sx), minf(mn.y, sy))
		mx = Vector2(maxf(mx.x, sx), maxf(mx.y, sy))
	return Rect2(mn, mx - mn)


func _place(yaw: float) -> void:
	var pitch := deg_to_rad(PITCH)
	var b := Basis.from_euler(Vector3(-pitch, yaw, 0))
	var pos := b * Vector3(0, 0, _dist * zoom)
	cam.transform = Transform3D(b, pos)
	cam.h_offset = _h * zoom
	cam.v_offset = _v * zoom


## Screen point -> point on the horizontal plane y = `height` (world space), or null.
func pick(screen: Vector2, height: float):
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	if absf(dir.y) < 1e-5:
		return null
	var t := (height - from.y) / dir.y
	if t < 0.0:
		return null
	return from + dir * t


func _process(delta: float) -> void:
	var key := "%s|%s|%s" % [get_viewport().get_visible_rect().size, free_rect, half_extent]
	if key != _fit_key:
		_fit_key = key
		fit()
	var k := minf(1.0, delta * 5.0)
	_dist = lerpf(_dist, _dist_want, k)
	_h = lerpf(_h, _h_want, k)
	_v = lerpf(_v, _v_want, k)
	var yaw := 0.0
	if menu_mode:
		_yaw_drift += delta * 0.1
		yaw = sin(_yaw_drift) * 0.12
	_place(yaw)
	if _shake > 0.001:
		_shake_t += delta * 40.0
		cam.h_offset += sin(_shake_t * 1.3) * _shake * 0.05
		cam.v_offset += cos(_shake_t * 1.7) * _shake * 0.05
		_shake = move_toward(_shake, 0.0, delta * 2.5)
	_parallax = _parallax.lerp(Vector2(yaw * 6.0, 0) + Vector2(cam.h_offset, cam.v_offset) * 0.3, minf(1.0, delta * 2.0))
	bg_mat.set_shader_parameter("parallax", _parallax)
