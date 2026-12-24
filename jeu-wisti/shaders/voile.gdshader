shader_type canvas_item;
// Le grain du papier, et des coins à peine plus denses, comme une aquarelle qui sèche.
render_mode blend_mul, unshaded;
uniform float coins = 0.16;
uniform float papier = 0.045;
float hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 d = UV - vec2(0.5, 0.48);
	vec3 v = mix(vec3(1.0), vec3(1.0 - coins, 1.0 - coins * 1.1, 1.0 - coins * 0.8), smoothstep(0.34, 0.86, length(d * vec2(0.92, 1.0))));
	float g = bruit(FRAGCOORD.xy * 0.42) * 0.6 + bruit(FRAGCOORD.xy * 0.19 + 7.0) * 0.4;
	COLOR = vec4(v * (1.0 - papier * g), 1.0);
}
