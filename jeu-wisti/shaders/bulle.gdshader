shader_type spatial;
// Une bulle de savon : presque rien au milieu, des couleurs qui coulent sur le bord, et la fenêtre qui s'y reflète.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
varying vec3 v_n;
varying vec3 v_v;
varying float v_graine;
void vertex() {
	v_graine = INSTANCE_CUSTOM.x;
	// elle tremblote
	float t = TIME * 5.0 + v_graine * 40.0;
	VERTEX *= 1.0 + 0.035 * vec3(sin(t), sin(t + 2.1), sin(t + 4.2));
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_v = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 v = normalize(v_v);
	float bord = 1.0 - max(dot(n, v), 0.0);
	// l'eau descend : le film est plus épais en bas, ses couleurs changent
	float film = 1.4 * bord + 0.55 * n.y + 0.18 * sin(n.x * 5.0 + TIME * 0.8 + v_graine * 9.0) + v_graine;
	vec3 iris = 0.62 + 0.38 * cos(6.2832 * (film * vec3(1.0, 1.12, 1.27) + vec3(0.0, 0.33, 0.62)));
	vec3 r = reflect(-v, n);
	// la fenêtre et ses carreaux, en petit et arrondis
	vec2 w = vec2(dot(r, vec3(1.0, 0.0, 0.0)) + 0.42, r.y - 0.42) / 0.21;
	float carreau = smoothstep(1.0, 0.86, abs(w.x)) * smoothstep(1.0, 0.86, abs(w.y)) * smoothstep(0.03, 0.10, abs(w.x)) * smoothstep(0.03, 0.10, abs(w.y)) * step(r.z, 0.55);
	float eclat = smoothstep(0.965, 0.99, dot(r, normalize(vec3(0.5, -0.5, 0.7))));
	float a = 0.05 + 0.75 * pow(bord, 2.6);
	ALBEDO = mix(iris * 1.05, vec3(1.0, 0.98, 0.92), clamp(carreau * 0.9 + eclat, 0.0, 1.0));
	ALPHA = clamp(a + carreau * 0.72 + eclat * 0.7, 0.0, 0.96);
}
