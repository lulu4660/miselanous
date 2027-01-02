shader_type spatial;
// Le halo d'une ampoule, d'une flamme, d'un réverbère ; ou une luciole.
// COLOR = sa lumière ; INSTANCE_CUSTOM = (hasard, combien il avance vers l'œil, sorte : 0 ampoule, 1 flamme, 2 luciole).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float force = 1.0;
uniform vec3 autour = vec3(0.0); // les lucioles restent près de là
uniform vec3 etendue = vec3(0.0); // et reviennent par l'autre côté
global uniform vec4 temps; // (ciel couvert, pluie, neige qui tombe, neige par terre)
global uniform vec4 air_du_temps; // (brouillard, vent, éclair, givre)
varying float v_vif;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float taille = length(MODEL_MATRIX[0].xyz);
	float g = INSTANCE_CUSTOM.x;
	v_vif = 1.0 + 0.05 * sin(TIME * (1.3 + g) + g * 40.0);
	if (INSTANCE_CUSTOM.z > 1.5) {
		float t = TIME * (0.16 + 0.10 * g) + g * 90.0;
		c += vec3(sin(t * 1.7) + 0.5 * sin(t * 4.1 + 1.0), 0.45 * sin(t * 2.6), cos(t * 1.4) + 0.5 * cos(t * 3.7)) * 0.32;
		if (etendue.x > 0.0) c.xz = autour.xz + (fract((c.xz - autour.xz) / etendue.xz + 0.5) - 0.5) * etendue.xz;
		// elle s'allume, brille un peu, et s'éteint doucement
		float vie = fract(TIME * (0.17 + 0.08 * g) + g * 7.0);
		v_vif = smoothstep(0.0, 0.12, vie) * smoothstep(0.62, 0.22, vie);
		// ni sous l'averse, ni dans la neige, ni par grand froid
		v_vif *= (1.0 - smoothstep(0.02, 0.25, temps.y + temps.z)) * (1.0 - temps.w) * (1.0 - air_du_temps.w);
	} else if (INSTANCE_CUSTOM.z > 0.5) {
		float s = sin(TIME * 9.0 + 2.0 * sin(TIME * 3.1)) * 0.5 + sin(TIME * 23.0) * 0.18 + sin(TIME * 2.3) * 0.35;
		v_vif = 1.0 + 0.16 * s;
		taille *= 1.0 + 0.05 * s;
	}
	v_vif *= smoothstep(0.35, 1.5, distance(CAMERA_POSITION_WORLD, c)); // tout contre l'œil, un halo voilerait l'image
	c += normalize(CAMERA_POSITION_WORLD - c) * INSTANCE_CUSTOM.y;
	c += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * taille;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(c, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float bord = max(1.0 - r, 0.0);
	// un cœur vif, et une grande lueur douce
	float a = 0.75 * exp(-r * r * 38.0) + 0.30 * exp(-r * r * 7.0) + 0.10 * bord;
	ALBEDO = COLOR.rgb * a * bord * v_vif * force;
}
