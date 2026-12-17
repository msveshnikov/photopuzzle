shader_type canvas_item;
// Rounded corners for square pictures (radius in UV units) with a soft inner edge light.

uniform float radius = 0.08;
uniform float dim = 0.0;
uniform float gray = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = abs(UV - 0.5);
	vec2 q = p - (0.5 - radius);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = 1.0 - smoothstep(-0.006, 0.0, d);
	float rim = smoothstep(-0.03, -0.004, d) * a;
	vec3 col = c.rgb;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), gray);
	col *= 1.0 - dim;
	col += vec3(1.0) * rim * 0.12;
	COLOR = vec4(col, c.a * a) * COLOR;
}
