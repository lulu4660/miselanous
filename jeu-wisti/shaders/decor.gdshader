shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/decor.gdshaderinc"
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 l;
	vec3 c = couleur_peinte(UV, l);
	ALBEDO = c * (decode(l.rgb) * eclat + soleil(l.a) * entre_les_feuilles(v_monde, TIME));
}
