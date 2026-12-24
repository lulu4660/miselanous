shader_type spatial;
// Le tapis aux poissons : une peinture posée par terre, avec ses franges.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform vec3 pattes[8];
varying vec3 v_monde;
varying vec3 v_soleil;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 g = texture(coup, v_monde.xz * 2.6).rgb;
	vec2 d = g.rg - 0.5;
	vec3 c = texture(couleur, UV + d * 0.0022).rgb * (0.91 + 0.18 * g.b);
	float o = ombre_douce(v_monde) * mix(1.0, ombre_fenetre(v_monde, pattes), 0.90);
	for (int i = 0; i < 4; i++) {
		vec3 v = pattes[i] - v_monde;
		o *= 1.0 - 0.80 * exp(-dot(v.xz, v.xz) / 0.00080) * smoothstep(0.06, 0.022, v.y);
	}
	vec4 l = texture(lumiere, UV + d * 0.011);
	ALBEDO = c;
	v_soleil = soleil(l.a) * entre_les_feuilles(v_monde, TIME) * mix(0.75, 1.0, o);
	EMISSION = c * decode(l.rgb) * ombre_peinte(o);
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
