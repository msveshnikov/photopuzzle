shader_type canvas_item;
// Background: the current picture, hugely blurred and darkened, slowly drifting (Ken Burns), crossfaded between
// pictures, with soft bokeh discs rising through it and a vignette.

uniform sampler2D tex_a : source_color, filter_linear, repeat_disable;
uniform sampler2D tex_b : source_color, filter_linear, repeat_disable;
uniform float blend = 0.0;
uniform vec2 aspect = vec2(1.0, 1.0);
uniform vec2 parallax = vec2(0.0);
uniform float dim = 0.5;
uniform float pulse = 0.0;
uniform vec3 accent : source_color = vec3(1.0, 0.8, 0.45);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 blur(sampler2D t, vec2 uv) {
	vec3 c = vec3(0.0);
	float o = 0.035;
	c += texture(t, uv).rgb * 0.25;
	c += texture(t, uv + vec2(o, 0.0)).rgb * 0.125;
	c += texture(t, uv - vec2(o, 0.0)).rgb * 0.125;
	c += texture(t, uv + vec2(0.0, o)).rgb * 0.125;
	c += texture(t, uv - vec2(0.0, o)).rgb * 0.125;
	c += texture(t, uv + vec2(o, o)).rgb * 0.0625;
	c += texture(t, uv - vec2(o, o)).rgb * 0.0625;
	c += texture(t, uv + vec2(o, -o)).rgb * 0.0625;
	c += texture(t, uv - vec2(o, -o)).rgb * 0.0625;
	return c;
}

float bokeh(vec2 uv, float scale, float speed, float seed) {
	vec2 g = uv * scale + vec2(0.0, TIME * speed);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(id + seed);
	if (h < 0.55) return 0.0;
	vec2 o = vec2(hash(id + 3.1 + seed), hash(id + 7.7 + seed)) - 0.5;
	float r = 0.16 + 0.22 * hash(id + 1.9 + seed);
	float d = length(f - o * 0.5);
	float disc = 1.0 - smoothstep(r * 0.82, r, d);
	float ring = smoothstep(r * 0.7, r * 0.95, d) * disc;
	float tw = 0.55 + 0.45 * sin(TIME * (0.4 + h) + h * 30.0);
	return (disc * 0.55 + ring * 0.45) * tw * (h - 0.55) * 2.2;
}

void fragment() {
	vec2 a = aspect / max(aspect.x, aspect.y);
	float z = 0.82 + 0.04 * sin(TIME * 0.05);
	vec2 drift = vec2(sin(TIME * 0.031), cos(TIME * 0.023)) * 0.04 + parallax * 0.01;
	vec2 uv = 0.5 + (UV - 0.5) * a * z + drift;
	vec3 col = mix(blur(tex_a, uv), blur(tex_b, uv), blend);
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(vec3(l), col, 1.25);
	col *= dim;
	vec2 c = (UV - 0.5) * aspect;
	float b = bokeh(c + parallax * 0.01, 3.0, 0.035, 0.0) + bokeh(c * 1.0 + 7.0, 5.5, 0.05, 4.0) * 0.6;
	vec3 bc = mix(col * 2.2 + 0.08, accent, 0.25);
	col += bc * b * 0.22;
	col += accent * pulse * 0.18 * (1.0 - length(c));
	float vign = 1.0 - smoothstep(0.35, 1.15, length(c * vec2(0.95, 0.8)));
	col *= 0.45 + 0.55 * vign;
	COLOR = vec4(col, 1.0);
}
