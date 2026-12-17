shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A puzzle tile: a thick glossy acrylic block with its piece of the photo printed on top. The top face shows the
// photo almost unlit (emission) so colours stay true; the bevel catches a highlight, the sides are the photo seen
// through tinted acrylic. `home` glows gold when the tile reaches its place, `flash` is a white pop.

uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 home = vec2(0.0);
uniform float n = 4.0;
uniform float foot = 0.94;
uniform float flash = 0.0;
uniform float glow = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.4);
uniform float hint = 0.0;
uniform float edge_light = 1.0;

varying vec3 ln;
varying vec3 lp;

void vertex() {
	ln = NORMAL;
	lp = VERTEX;
}

void fragment() {
	float top = smoothstep(0.82, 0.985, ln.y);
	vec2 uv = (home + 0.5 + (clamp(UV, 0.0, 1.0) - 0.5) * foot) / n;
	vec3 img = texture(photo, uv).rgb;
	float bevel = smoothstep(0.15, 0.6, ln.y) * (1.0 - top);
	float side = 1.0 - smoothstep(0.05, 0.35, ln.y);
	vec3 body = img * 0.42 + vec3(0.02, 0.018, 0.025);
	vec3 col = mix(body, img, top);
	col = mix(col, img * 0.8 + 0.12, bevel * 0.6);
	ALBEDO = col * mix(0.55, 0.32, top);
	ROUGHNESS = mix(0.35, 0.16, top);
	SPECULAR = 0.55;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 e = img * 0.74 * top;
	e += (img * 0.55 + 0.1) * bevel * 0.3 * edge_light;
	e += vec3(1.0) * fr * 0.08 * (1.0 - side);
	e += glow_color * glow * (bevel * 1.6 + top * 0.18 + side * 0.4);
	e += vec3(1.0, 0.98, 0.95) * flash * 0.6;
	e += vec3(1.0, 0.95, 0.8) * hint * (0.5 + 0.5 * sin(TIME * 8.0)) * 0.3;
	EMISSION = e;
}
