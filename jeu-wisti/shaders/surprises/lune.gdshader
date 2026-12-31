shader_type spatial;
// La pleine lune au-dessus des clôtures : le même disque peint que dans l'intro, un halo, et, dans ses taches, un chat en boule pour qui regarde bien.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D image : source_color, filter_linear;
uniform float force = 1.0;
float rond(vec2 p, vec2 ou, vec2 r) { return smoothstep(1.12, 0.80, length((p - ou) / r)); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * 2.6; // 1 : le bord du disque
	float r = length(p);
	vec4 t = texture(image, clamp(p * 0.458 + 0.5, 0.0, 1.0));
	float disque = smoothstep(1.02, 0.975, r);
	vec3 c = mix(vec3(1.0, 0.88, 0.58), t.rgb, 0.40) * mix(1.0, 0.90, r * r);
	vec2 q = p - vec2(0.02, 0.10);
	float chat = max(rond(q, vec2(0.08, 0.06), vec2(0.52, 0.34)), rond(q, vec2(-0.40, 0.10), vec2(0.25, 0.21)));
	for (int i = 0; i < 2; i++) { // ses deux oreilles, pointues
		vec2 e = q - vec2(i == 0 ? -0.56 : -0.27, -0.22);
		chat = max(chat, smoothstep(0.02, -0.03, max(abs(e.x) - (e.y + 0.02) * 0.55, e.y - 0.24)));
	}
	chat *= 1.0 - 0.8 * smoothstep(0.06, 0.0, abs(length((q - vec2(0.02, 0.17)) / vec2(0.46, 0.20)) - 0.9)) * step(0.16, q.y); // sa queue ramenée devant lui
	c *= 1.0 - vec3(0.24, 0.30, 0.34) * chat;
	float halo = 0.30 * exp(-max(r - 1.0, 0.0) * 5.5) + 0.10 * exp(-max(r - 1.0, 0.0) * 1.6);
	halo *= smoothstep(2.6, 1.7, r);
	ALBEDO = (c * 1.05 * disque + vec3(0.95, 0.86, 0.62) * halo * (1.0 - disque)) * force;
	ALPHA = disque * force;
}
