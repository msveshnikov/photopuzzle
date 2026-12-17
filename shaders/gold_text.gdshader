shader_type canvas_item;
// Golden gradient + a slow glint for the big "15" of the logo. Dark outline pixels are left alone.

uniform float height = 230.0;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float y = clamp(lp.y / height, 0.0, 1.0);
	vec3 g = mix(vec3(1.0, 0.93, 0.66), vec3(1.0, 0.55, 0.18), smoothstep(0.25, 0.85, y));
	float s = fract((lp.x * 0.004 - lp.y * 0.002) - TIME * 0.12);
	float glint = smoothstep(0.0, 0.03, s) * (1.0 - smoothstep(0.03, 0.09, s));
	g += vec3(1.0, 0.95, 0.85) * glint * 0.55;
	float k = smoothstep(0.25, 0.5, lum);
	COLOR = vec4(mix(c.rgb, g, k), c.a);
}
