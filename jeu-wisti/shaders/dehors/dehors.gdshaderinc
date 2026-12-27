// La lumière du quartier : lancée par rayons dans Blender (atelier/quartier), repeinte, puis animée ici.
#include "res://shaders/lumiere_piece.gdshaderinc"
const vec2 COIN = vec2(-20.0, -16.0);
const vec2 ETENDUE = vec2(40.0, 32.0);
// Ce qui change avec l'heure (scripts/balade/quartier.gd) :
global uniform vec3 jour_dehors; // le ciel et les rebonds
global uniform vec3 or_dehors; // le soleil, ou la lune
global uniform vec4 air_dehors; // au loin, tout se fond dans l'air ; w : son épaisseur
global uniform float reverberes; // 0 éteints, 1 allumés
mediump vec3 jour(mediump vec3 c) { return c * c * jour_dehors; }
mediump vec3 plein_soleil(mediump float a) { return or_dehors * a * a * 2.9; }
// La nuit, les réverbères : une image pour le sol et les murs (lancée par rayons), un calcul simple pour les feuilles et les petites choses.
const vec3 FLAMME = vec3(1.0, 0.61, 0.27);
const vec3 REVERBERES[5] = vec3[](vec3(-5.0, 2.47, 9.95), vec3(7.0, 2.47, 9.9), vec3(12.8, 2.47, 4.9), vec3(6.6, 2.47, -2.0), vec3(-12.9, 2.47, 10.0));
mediump vec3 sous_les_lampes(mediump float v) { return FLAMME * reverberes * v * v * 1.55; }
mediump vec3 pres_des_lampes(vec3 p) {
	if (reverberes <= 0.0) return vec3(0.0);
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		vec3 d = REVERBERES[i] - p;
		s += 1.0 / (dot(d, d) + 0.35);
	}
	return FLAMME * reverberes * s * 0.80;
}
mediump float voile_d_air(float d) { return air_dehors.w * (1.0 - exp(-pow(max(d - 7.0, 0.0) / 36.0, 1.3))); }
mediump vec3 dans_l_air(mediump vec3 c, float d) { return mix(c, air_dehors.rgb, voile_d_air(d)); }
vec2 vent(vec3 p, float t) {
	return vec2(sin(t * 0.9 + p.x * 0.7 + p.z * 0.4) + 0.5 * sin(t * 2.1 + p.x * 1.9), cos(t * 0.75 + p.z * 0.8) + 0.5 * sin(t * 1.7 + p.z * 2.3 + p.x));
}
// Le ciel peint, dans une direction donnée.
vec2 place_ciel(vec3 d) {
	float haut = degrees(asin(clamp(d.y, -1.0, 1.0)));
	return vec2(atan(d.x, -d.z) / TAU + 0.5, clamp((56.0 - haut) / 62.0, 0.002, 0.998));
}
