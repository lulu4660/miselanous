shader_type spatial;
// Le ciel peint, tout autour.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_d;
void vertex() { v_d = VERTEX; }
void fragment() {
	vec3 d = normalize(v_d);
	vec2 uv = place_ciel(d);
	vec2 dx = dFdx(uv);
	dx.x -= round(dx.x); // pas de couture au sud
	vec2 dy = dFdy(uv);
	dy.x -= round(dy.x);
	vec3 c = textureGrad(image, uv, dx, dy).rgb;
	float s = max(dot(d, VERS_SOLEIL), 0.0);
	ALBEDO = c * 1.55 + OR_CLAIR * (pow(s, 40.0) * 0.55 + pow(s, 900.0) * 3.0);
}
