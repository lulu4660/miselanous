shader_type spatial;
render_mode unshaded, cull_disabled;
#define DEUX_CHATS
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform sampler2D lumiere2 : filter_linear, repeat_disable;
varying vec3 v_monde;
varying vec3 v_teinte;
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_teinte = vec3(0.90, 0.78, 0.58) * mix(0.80, 1.06, COLOR.r) * mix(1.0, 0.72, UV.y);
}
void fragment() {
	vec2 ou = vec2(v_monde.x + 2.4, v_monde.z + 2.0) / vec2(4.8, 4.6);
	mediump vec4 l = textureLod(lumiere, ou, 0.0);
	if (melange > 0.0) l = entre_deux(l, textureLod(lumiere2, ou, 0.0));
	ALBEDO = v_teinte * (decode(l.rgb) * ombre_peinte(ombre_douce(v_monde)) + soleil(l.a) * entre_les_feuilles(v_monde, TIME));
}
