// La lumière du quartier : lancée par rayons dans Blender (atelier/quartier), repeinte, puis animée ici.
#include "res://shaders/lumiere_piece.gdshaderinc"
const vec2 COIN = vec2(-20.0, -16.0);
const vec2 ETENDUE = vec2(40.0, 32.0);
const vec3 JOUR = vec3(1.62, 1.66, 1.86); // le ciel et les rebonds
const vec3 OR_CLAIR = vec3(1.0, 0.80, 0.50);
const float PLEIN = 0.92;
const vec3 AIR = vec3(0.92, 0.84, 0.72); // au loin, tout se fond dans l'air doré
vec3 jour(vec3 c) { return c * c * JOUR; }
vec3 plein_soleil(float a) { return OR_CLAIR * a * a * 2.9 * PLEIN; }
float voile_d_air(float d) { return 0.46 * (1.0 - exp(-pow(max(d - 7.0, 0.0) / 36.0, 1.3))); }
vec3 dans_l_air(vec3 c, float d) { return mix(c, AIR, voile_d_air(d)); }
vec2 vent(vec3 p, float t) {
	return vec2(sin(t * 0.9 + p.x * 0.7 + p.z * 0.4) + 0.5 * sin(t * 2.1 + p.x * 1.9), cos(t * 0.75 + p.z * 0.8) + 0.5 * sin(t * 1.7 + p.z * 2.3 + p.x));
}
// Le ciel peint, dans une direction donnée.
vec2 place_ciel(vec3 d) {
	float haut = degrees(asin(clamp(d.y, -1.0, 1.0)));
	return vec2(atan(d.x, -d.z) / TAU + 0.5, clamp((56.0 - haut) / 62.0, 0.002, 0.998));
}
