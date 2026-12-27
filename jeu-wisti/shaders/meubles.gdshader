shader_type spatial;
// Comme les murs, mais l'ombre de Wisti peut tomber dessus.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#define DEUX_CHATS
#include "res://shaders/decor.gdshaderinc"
varying mediump vec3 v_soleil;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	mediump vec4 l;
	mediump vec3 c = couleur_peinte(UV, l);
	mediump float dessus = smoothstep(0.3, 0.8, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = c;
	v_soleil = l.a < 0.004 ? vec3(0.0) : soleil(l.a) * entre_les_feuilles(v_monde, TIME);
	EMISSION = c * decode(l.rgb) * ombre_peinte(dessus > 0.0 ? mix(1.0, ombre_douce(v_monde), dessus) : 1.0);
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
