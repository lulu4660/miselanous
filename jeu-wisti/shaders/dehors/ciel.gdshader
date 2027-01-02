shader_type spatial;
// Le ciel peint, tout autour.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/dehors/nues.gdshaderinc"
uniform float clair = 1.55;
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
	mediump vec3 c = textureGrad(image, uv, dx, dy).rgb;
	float s = max(dot(d, vers_soleil), 0.0);
	c *= clair;
	c = sous_les_nues(c, d, uv);
	ALBEDO = c + or_dehors * (1.0 - temps.x) * (1.0 - 0.8 * reverberes) * (pow(s, 40.0) * 0.60 + pow(s, 900.0) * 3.2);
}
