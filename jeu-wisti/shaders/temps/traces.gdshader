shader_type spatial;
// Les petites pattes mouillées sur le parquet, qui sèchent ; ou leurs pas dans la neige, qui restent plus longtemps.
// INSTANCE_CUSTOM = (naissance, force, 1 dans la neige).
render_mode unshaded, blend_mul, cull_back, shadows_disabled, depth_draw_never;
uniform float maintenant = 0.0;
varying mediump float v_a;
varying mediump float v_neige;

void vertex() {
	float age = maintenant - INSTANCE_CUSTOM.x;
	v_neige = INSTANCE_CUSTOM.z;
	v_a = INSTANCE_CUSTOM.y * (1.0 - smoothstep(mix(9.0, 60.0, v_neige), mix(26.0, 90.0, v_neige), age));
	if (v_a <= 0.001) VERTEX = vec3(0.0, -50.0, 0.0);
}

mediump float rond(vec2 p, vec2 c, vec2 r) { return smoothstep(1.15, 0.80, length((p - c) / r)); }

void fragment() {
	vec2 p = vec2(abs(UV.x - 0.5), UV.y - 0.5) * 2.0; // un gros coussinet, quatre doigts
	mediump float a = max(rond(p, vec2(0.0, 0.34), vec2(0.42, 0.34)), max(rond(p, vec2(0.22, -0.50), vec2(0.17, 0.25)), rond(p, vec2(0.60, -0.14), vec2(0.16, 0.24))));
	ALBEDO = mix(vec3(1.0), mix(vec3(0.64, 0.62, 0.64), vec3(0.72, 0.79, 0.93), v_neige), a * v_a);
}
