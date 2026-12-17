shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The board the tiles slide on: dark smoked glass with a faint ghost of the picture on its top face
// (setting "picture hint"), thin cell grooves and a warm edge tinted by the picture's accent colour.

uniform sampler2D photo : source_color, filter_linear_mipmap, repeat_disable;
uniform float n = 4.0;
uniform float inner = 4.0;     // tile area size in world units
uniform float outer = 4.4;     // tray size in world units
uniform float ghost = 0.12;
uniform vec3 accent : source_color = vec3(1.0, 0.8, 0.45);
uniform float pulse = 0.0;

varying vec3 ln;
varying vec3 lp;

void vertex() {
	ln = NORMAL;
	lp = VERTEX;
}

void fragment() {
	float top = smoothstep(0.85, 0.99, ln.y);
	vec2 p = lp.xz / inner + 0.5;          // 0..1 over the tile area
	float inside = step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
	vec3 img = texture(photo, clamp(p, 0.0, 1.0)).rgb;
	vec2 g = abs(fract(p * n + 0.5) - 0.5);
	float groove = (1.0 - smoothstep(0.0, 0.035, min(g.x, g.y))) * inside;
	vec3 base = vec3(0.035, 0.032, 0.045);
	vec3 col = base + img * ghost * inside * top;
	col *= 1.0 - groove * 0.5;
	float rim = (1.0 - top) * smoothstep(0.0, 0.6, ln.y);
	ALBEDO = col;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	METALLIC = 0.1;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 e = img * ghost * inside * top * 0.9;
	e += accent * (rim * 0.5 + fr * 0.12) * (1.0 + pulse * 2.0);
	vec2 q = abs(lp.xz) / (outer * 0.5);
	float border = smoothstep(0.9, 0.985, max(q.x, q.y)) * top;
	e += accent * border * (0.22 + pulse * 1.2);
	EMISSION = e;
}
