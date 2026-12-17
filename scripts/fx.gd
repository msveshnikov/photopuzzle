class_name Fx
extends Node3D
## Visual effects in world space: sparkle bursts, shock rings, floating text, fireworks.

static var _ring_shader: Shader
var _mats := {}
var _font: FontVariation


func _ready() -> void:
	_ring_shader = load("res://shaders/ring.gdshader")
	_font = Ui.font(800)


func _particle_mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Meshes.sparkle() if kind == "spark" else Meshes.soft_dot(48, 2.0)
	_mats[kind] = m
	return m


func _fade_ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1).lerp(c, 0.3))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	g.add_point(0.25, Color(c.r * 1.3, c.g * 1.3, c.b * 1.3, 1.0))
	return g


func burst(pos: Vector3, c: Color, amount := 22, speed := 3.0, size := 0.11, kind := "dot", life := 0.7,
		gravity := -5.0) -> void:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = _particle_mat(kind)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = sc
	p.color_ramp = _fade_ramp(c)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


func ring(pos: Vector3, c: Color, size := 2.2, dur := 0.45) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = _ring_shader
	mat.set_shader_parameter("color", c)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	m.scale = Vector3.ONE * 0.6
	add_child(m)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * size, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v), 0.0, 1.0, dur)
	tw.chain().tween_callback(m.queue_free)


func float_text(pos: Vector3, text: String, c: Color, size := 1.0, rise := 0.9, dur := 0.9) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 96
	l.outline_size = 20
	l.pixel_size = 0.0042 * size
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = c.darkened(0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	l.position = pos
	l.scale = Vector3.ONE * 0.4
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", pos.y + rise, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, dur * 0.45).set_delay(dur * 0.55)
	tw.tween_property(l, "outline_modulate:a", 0.0, dur * 0.45).set_delay(dur * 0.55)
	tw.chain().tween_callback(l.queue_free)


## Fireworks over the board in the picture's colours (plus white and gold).
func fireworks(center: Vector3, spread: float, count := 7, delay_step := 0.22, cols: Array = []) -> void:
	if cols.is_empty():
		cols = [Color(1.0, 0.8, 0.4), Color(1.0, 0.5, 0.45), Color(0.5, 0.85, 1.0), Color(0.6, 1.0, 0.65)]
	for i in count:
		var c: Color = cols[i % cols.size()]
		c = c.lerp(Color.WHITE, 0.15)
		var p := center + Vector3(randf_range(-spread, spread), randf_range(1.6, 3.2), randf_range(-spread * 0.7, spread * 0.3))
		get_tree().create_timer(i * delay_step).timeout.connect(func():
			burst(p, c, 50, 4.4, 0.12, "dot", 1.4, -2.5)
			burst(p, Color.WHITE, 12, 2.6, 0.28, "spark", 1.0, -1.0)
			Sfx.play("sparkle", 0.35, 0.8 + randf() * 0.4))
