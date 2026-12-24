shader_type spatial;
// Maisons, murets, troncs et petites choses. Les grands panneaux lisent leur lumière dans une image, les petits la portent en chaque point.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform float mousse = 0.0; // l'humidité monte au pied des murs
varying vec3 v_monde;
varying vec4 v_jour;
varying vec3 v_soleil;
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_jour = CUSTOM0;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 g = texture(coup, UV * 1.6 + v_monde.xz * 0.3).rgb;
	vec2 d = g.rg - 0.5;
	vec3 c = texture(image, UV + d * 0.004).rgb * COLOR.rgb * (0.93 + 0.14 * g.b);
	float pied = smoothstep(0.55, 0.0, v_monde.y + (g.r - 0.5) * 0.35) * mousse;
	c = mix(c, c * vec3(0.72, 0.80, 0.60), pied);
	vec4 l = UV2.x < 0.0 ? v_jour : texture(lumiere, UV2 + d * 0.0006);
	float voile = voile_d_air(distance(v_monde, CAMERA_POSITION_WORLD));
	ALBEDO = c * (1.0 - voile);
	v_soleil = plein_soleil(l.a);
	EMISSION = c * jour(l.rgb) * (1.0 - voile) + AIR * voile;
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
