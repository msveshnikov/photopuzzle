shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Expanding shock ring for merges. `progress` 0..1 drives size (via node scale) and fade.

uniform vec3 color : source_color = vec3(1.0);
uniform float progress = 0.0;
uniform float width = 0.08;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = width * (1.0 - progress * 0.6);
	float ring = smoothstep(1.0 - w * 2.0, 1.0 - w, r) * (1.0 - smoothstep(1.0 - w, 1.0, r));
	float inner = (1.0 - smoothstep(0.0, 1.0, r)) * 0.25 * (1.0 - progress);
	float a = (ring + inner) * (1.0 - progress) * (1.0 - progress);
	ALBEDO = color * a * 2.0;
}
