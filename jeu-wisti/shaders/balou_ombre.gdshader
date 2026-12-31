shader_type spatial;
// Son ombre au contact du sol, sous tout son corps : une capsule douce (scripts/balou/balou.gd).
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

uniform float force = 0.4;
uniform float haut = 0.0; // de combien il a quitté le sol (m)

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.3, 1.9);
	p.y -= clamp(p.y, -0.30, 0.36);
	float large = 0.17 + haut * 0.25;
	ALBEDO = vec3(0.05, 0.05, 0.07);
	ALPHA = force * exp(-dot(p, p) / (large * large)) / (1.0 + haut * 3.0);
}
