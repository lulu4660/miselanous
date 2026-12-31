shader_type spatial;
// Sa buée sur la vitre, devant sa truffe : elle vient à chaque souffle et s'efface (scripts/balou/balou.gd).
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

uniform float force = 0.0;

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p * vec2(1.0, 1.25)) * 2.0;
	r += 0.05 * sin(atan(p.y, p.x) * 5.0 + 1.0);
	ALBEDO = vec3(0.90, 0.93, 0.96);
	ALPHA = force * smoothstep(1.0, 0.25, r) * 0.55;
}
