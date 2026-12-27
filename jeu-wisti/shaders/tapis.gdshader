shader_type spatial;
// Le tapis aux poissons : une peinture posée par terre, avec ses franges.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#define DEUX_CHATS
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform sampler2D lumiere2 : filter_linear, repeat_disable;
uniform vec3 pattes[PATTES];
varying vec3 v_monde;
varying mediump vec3 v_soleil;
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vers_soleil; // ainsi le moteur ne décale pas l'ombre : elle part de la patte
}
void fragment() {
	mediump vec3 g = texture(coup, v_monde.xz * 2.6).rgb;
	mediump vec2 d = g.rg - 0.5;
	mediump vec3 c = texture(couleur, UV + d * 0.0022).rgb * (0.91 + 0.18 * g.b);
	mediump float o = ombre_douce(v_monde) * mix(1.0, ombre_fenetre(v_monde, pattes), 0.90);
	mediump float pose = contact(v_monde, pattes);
	mediump vec4 l = texture(lumiere, UV + d * 0.011);
	if (melange > 0.0) l = entre_deux(l, texture(lumiere2, UV + d * 0.011));
	ALBEDO = c;
	v_soleil = l.a < 0.004 ? vec3(0.0) : soleil(l.a) * entre_les_feuilles(v_monde, TIME) * mix(0.75, 1.0, o) * mix(0.3, 1.0, pose);
	EMISSION = c * decode(l.rgb) * ombre_peinte(o) * creux(pose);
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
