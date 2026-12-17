shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The whole picture as one flat sheet over the tiles: shown while peeking and when the puzzle is solved
// (hides the seams), with a diagonal shine sweep.

uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha = 0.0;
uniform float shine = -1.0;    // sweep position, -1 = off
uniform float radius = 0.02;

void fragment() {
	vec3 c = texture(photo, UV).rgb;
	vec2 p = abs(UV - 0.5);
	vec2 q = p - (0.5 - radius);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-0.003, 0.0, d);
	float s = UV.x + UV.y * 0.6 - shine * 2.2 + 0.3;
	float band = exp(-s * s * 90.0) * step(-0.99, shine);
	ALBEDO = c + vec3(1.0, 0.97, 0.9) * band * 0.55;
	ALPHA = alpha * a;
}
