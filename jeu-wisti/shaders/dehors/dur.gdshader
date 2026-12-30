shader_type spatial;
// Maisons, murets, troncs et petites choses. Les grands panneaux lisent leur lumière dans une image, les petits la portent en chaque point.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform sampler2D lampes : filter_linear, repeat_disable;
uniform float mousse = 0.0; // l'humidité monte au pied des murs
varying vec3 v_monde;
varying mediump float v_haut; // 1 : ce qui regarde le ciel
varying mediump vec4 v_jour;
varying mediump vec3 v_soleil;
varying mediump vec3 v_lampes;
// Le verre des réverbères brille lui-même.
vec3 verre_allume(vec3 p) {
	float s = 0.0;
	for (int i = 0; i < 5; i++) s = max(s, smoothstep(0.170, 0.145, distance(p.xz, REVERBERES[i].xz)) * smoothstep(2.31, 2.33, p.y) * smoothstep(2.635, 2.62, p.y));
	return FLAMME * reverberes * s * 7.0;
}
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_haut = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	v_jour = CUSTOM0;
	v_lampes = UV2.x < 0.0 ? pres_des_lampes(v_monde) : vec3(0.0);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	mediump vec3 g = texture(coup, UV * 1.6 + v_monde.xz * 0.3).rgb;
	mediump vec2 d = g.rg - 0.5;
	mediump vec3 c = texture(image, UV + d * 0.004).rgb * COLOR.rgb * (0.93 + 0.14 * g.b);
	c = sous_la_neige(mouille(c), v_haut, v_monde.xz + v_monde.y);
	mediump float pied = smoothstep(0.55, 0.0, v_monde.y + (g.r - 0.5) * 0.35) * mousse;
	c = mix(c, c * vec3(0.72, 0.80, 0.60), pied);
	mediump vec4 l = UV2.x < 0.0 ? v_jour : texture(lumiere, UV2 + d * 0.0006);
	mediump float voile = voile_d_air(distance(v_monde, CAMERA_POSITION_WORLD));
	ALBEDO = c * (1.0 - voile);
	v_soleil = plein_soleil(l.a);
	mediump vec3 nuit = v_lampes;
	if (reverberes > 0.0 && UV2.x >= 0.0) nuit = sous_les_lampes(texture(lampes, UV2).r);
	if (v_monde.y > 2.30 && reverberes > 0.0) nuit += verre_allume(v_monde);
	EMISSION = c * (jour(l.rgb) + nuit) * (1.0 - voile) + air_dehors.rgb * voile;
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
