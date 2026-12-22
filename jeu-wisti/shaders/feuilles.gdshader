shader_type spatial;
render_mode unshaded, cull_disabled, alpha_to_coverage;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 v_lum;
void vertex() { v_lum = decode(COLOR.rgb); }
void fragment() {
	vec4 t = texture(image, UV);
	ALBEDO = t.rgb * v_lum;
	ALPHA = clamp((t.a - 0.45) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
}
