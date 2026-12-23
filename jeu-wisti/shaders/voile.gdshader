shader_type canvas_item;
// Comme à travers un objectif : les coins s'assombrissent un peu, et un grain très fin casse les aplats.
render_mode blend_mul, unshaded;
uniform float coins = 0.42;
uniform float grain = 0.022;
float hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	vec2 d = UV - vec2(0.5, 0.48);
	float v = 1.0 - coins * smoothstep(0.30, 0.86, length(d * vec2(0.92, 1.0)));
	float g = hasard(floor(FRAGCOORD.xy * 0.5) + fract(TIME) * 61.0) - 0.5;
	COLOR = vec4(vec3(v * (1.0 + g * grain)), 1.0);
}
