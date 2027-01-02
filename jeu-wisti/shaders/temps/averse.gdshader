shader_type spatial;
// Ce qui tombe du ciel, tout autour de nous : la pluie, la neige, et les ronds que font les gouttes par terre. Rien n'est calculé par le jeu :
// chaque goutte sait où elle est d'après l'heure, et suit la vue. INSTANCE_CUSTOM = quatre hasards.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords, fog_disabled;
global uniform vec4 temps; // ciel couvert, pluie, neige qui tombe, neige par terre
global uniform vec3 jour_dehors;
global uniform vec4 air_du_temps; // brouillard, vent, éclair, givre
#include "res://shaders/dehors/terrain.gdshaderinc"
uniform int quoi = 0; // 0 pluie, 1 neige, 2 ronds dans l'eau
uniform vec4 bornes = vec4(-3.0, -3.0, 3.0, 3.0); // le jardin, pour les ronds
uniform vec3 boite = vec3(5.2, 4.2, 5.2);
varying vec2 v_c;
varying mediump float v_a;

void vertex() {
	vec4 h = INSTANCE_CUSTOM;
	vec2 c = UV - 0.5;
	v_c = c * 2.0;
	float force = quoi == 1 ? temps.z : temps.y;
	v_a = step(h.w, 0.15 + force);
	if (quoi == 2) {
		float t = TIME * 1.5 + h.x * 7.0;
		float f = fract(t);
		vec2 q = fract(h.yz + floor(t) * vec2(0.618034, 0.754878));
		vec2 la = mix(bornes.xy, bornes.zw, q);
		VERTEX = vec3(la.x, 0.013, la.y) + vec3(c.x, 0.0, c.y) * (0.03 + 0.13 * f);
		v_a *= (1.0 - f) * force * (1.0 - terrain(la).r); // dans l'herbe, on ne les voit pas
	} else {
		float w = air_du_temps.y;
		vec3 vit = quoi == 1 ? vec3(0.02 + 2.4 * w * w, -0.55 - 0.25 * h.w, 0.01 + 0.9 * w * w) : vec3(0.1 + 4.0 * w * w, -7.5 - 1.5 * h.w, 0.05 + 1.8 * w * w);
		vec3 p = h.xyz * boite + vit * TIME;
		if (quoi == 1) p.xz += vec2(sin(TIME * (0.6 + h.y) + h.x * 40.0), cos(TIME * (0.5 + h.x) + h.y * 40.0)) * 0.16;
		vec3 ici = CAMERA_POSITION_WORLD - INV_VIEW_MATRIX[2].xyz * 2.6;
		p = ici + mod(p - ici, boite) - boite * 0.5;
		vec3 vue = p - CAMERA_POSITION_WORLD;
		float d = length(vue);
		vec3 cote;
		vec3 haut;
		if (quoi == 1) {
			float t = 0.006 + 0.014 * h.w * h.w * (0.5 + 0.5 * temps.z);
			cote = INV_VIEW_MATRIX[0].xyz * t;
			haut = INV_VIEW_MATRIX[1].xyz * t;
		} else {
			haut = normalize(vit) * (0.13 + 0.09 * h.w);
			cote = normalize(cross(haut, vue)) * (0.0006 + 0.0006 * d);
		}
		VERTEX = p + cote * c.x * 2.0 + haut * c.y * 2.0;
		vec3 bord = abs(p - ici) / boite * 2.0;
		v_a *= smoothstep(0.9, 1.7, d) * smoothstep(1.0, 0.7, max(bord.x, max(bord.y, bord.z))) * (p.y > 0.0 ? 1.0 : 0.0);
	}
	if (v_a <= 0.001) VERTEX = vec3(0.0, -50.0, 0.0);
}

void fragment() {
	mediump float a;
	if (quoi == 0) a = (1.0 - v_c.x * v_c.x) * (1.0 - v_c.y * v_c.y) * 0.42;
	else {
		mediump float r = length(v_c);
		a = quoi == 1 ? smoothstep(1.0, 0.45, r) * 0.95 : smoothstep(0.62, 0.80, r) * smoothstep(1.0, 0.86, r) * 0.55;
	}
	ALBEDO = (quoi == 1 ? vec3(0.62, 0.62, 0.60) : vec3(0.52, 0.56, 0.58)) * (quoi == 1 ? max(jour_dehors, vec3(0.40, 0.38, 0.40)) : jour_dehors); // la nuit, les flocons prennent la lumière de la maison
	ALPHA = a * v_a;
}
