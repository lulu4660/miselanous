shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/decor.gdshaderinc"
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	mediump vec4 l;
	mediump vec3 c = couleur_peinte(UV, l);
	mediump vec3 direct = l.a < 0.004 ? vec3(0.0) : soleil(l.a) * entre_les_feuilles(v_monde, TIME);
	ALBEDO = c * (decode(l.rgb) * eclat + direct);
}
