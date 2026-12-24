shader_type spatial;
// Les dalles et l'herbe devant la porte, en plein soleil, tachetées par l'ombre des feuilles.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 zone = vec2(1.0, 0.0); // hauteur de l'image montrée, et son départ
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(image, vec2(UV.x, UV.y * zone.x + zone.y)).rgb;
	ALBEDO = c * mix(vec3(0.62, 0.66, 0.92), vec3(1.55, 1.42, 1.18), entre_les_feuilles(v_monde, TIME));
}
