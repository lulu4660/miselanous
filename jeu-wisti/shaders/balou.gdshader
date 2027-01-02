shader_type spatial;
// La robe de Balou : fauve charbonné, masque noir. Poil court et serré, sous la même vraie lumière que les chats.
#define COULEURS
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"

uniform sampler2D robe : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // RVB ce qu'il diffuse, A dessus ou dessous
uniform sampler2D peau : filter_linear_mipmap_anisotropic, repeat_disable; // R peau nue, G truffe, B pente des mèches
uniform float gueule = 0.0;
const float LARGE = 0.27;
varying vec3 v_monde;
varying mediump vec4 v_sens; // w : creux
varying mediump vec2 v_ou; // tête, mâchoire
varying mediump vec3 f_n;
varying mediump vec3 f_v;
varying mediump vec3 f_t;
varying mediump vec4 f_robe; // a : peau nue
varying mediump vec3 f_piece;
varying mediump vec3 f_vu;
varying mediump float f_h;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_monde = monde;
	v_sens = vec4((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz, mix(0.35, 1.0, COLOR.r) * mix(0.60, 1.0, smoothstep(0.0, 0.16, monde.y - MODEL_MATRIX[3].y)));
	v_ou = COLOR.gb;
	vec4 l_r, l_v, l_b;
	float ici = lit_la_lumiere(monde, l_r, l_v, l_b);
	vec2 vu;
	v_cache = ce_que_cache(monde, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), ici, vu);
	v_jour = vec4(soleil_ici(monde, TIME), vu, ici);
	v_sr = l_r;
	v_sv = l_v;
	v_sb = l_b;
}

void fragment() {
	mediump vec4 r = texture(robe, UV);
	mediump vec4 k = texture(peau, UV);
	mediump float loin = clamp(textureQueryLod(robe, UV).x * 0.35, 0.0, 0.9);
	mediump vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	mediump vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	mediump vec3 t = normalize(v_sens.xyz - n * dot(v_sens.xyz, n));
	mediump float nue = k.r;
	r.rgb = mix(mix(vec3(dot(r.rgb, vec3(0.30, 0.59, 0.11))), r.rgb, 0.70) * vec3(0.92, 1.0, 0.93), r.rgb, nue); // son fauve, mesuré sur ses photos : du sable doré, jamais rose
	f_h = mix(clamp(0.5 + (r.a - 0.5) * 1.5, 0.0, 1.0), 0.5, max(loin, nue));
	n = normalize(n + cross(n, t) * (k.b - 0.5) * 1.1 * (1.0 - nue) * (1.0 - loin));
	t = normalize(t - n * dot(t, n));
	t = couche(n, t, 0.0, COUCHE * 0.7 + (f_h - 0.5) * 0.5 * (1.0 - loin));
	f_robe = vec4(r.rgb, nue);
	mediump float o = v_sens.w * (FRONT_FACING ? 1.0 : 0.4);
	mediump vec3 vitres = reflet_sources(v_monde, t, n, v, LARGE, v_jour.yz);
	// de face, ses poils pointent vers nous : court et mat, son masque ne brille qu'un peu
	mediump vec3 poil = poil_colore(n, v, t, f_h, r.rgb, vitres * mix(1.0, 0.18, v_ou.x));
	poil = mix(poil, (NOIR * BRUN + r.rgb) * clarte(n) * cache(n), 0.86 * v_ou.x);
	// la truffe, froide et mouillée ; la peau des oreilles
	mediump vec3 nu = r.rgb * clarte(n);
	mediump vec3 rv = reflect(-v, n);
	nu += clarte(rv) * vec3(0.040, 0.038, 0.038) * k.g * smoothstep(0.35, 1.0, rv.y * 0.5 + 0.5);
	f_piece = mix(poil, nu, nue) * o * mix(1.0, 0.30 + 0.70 * gueule, smoothstep(0.75, 0.95, nue) * (1.0 - k.g));
	ALBEDO = vec3(1.0);
	f_vu = avant_ecran(f_piece);
	EMISSION = f_vu;
	f_n = n;
	f_v = v;
	f_t = t;
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD) * 0.6;
	if (brume > 0.0) {
		ALBEDO = vec3(1.0 - brume);
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && ATTENUATION * v_jour.x > 0.0 && dot(f_n, vers_soleil) > -0.10) {
		mediump vec3 l = vers_soleil;
		mediump vec3 c = poil_colore_au_soleil(f_n, f_v, l, f_t, f_h, f_robe.rgb, LARGE);
		c = mix(c, SOLEIL_DIRECT / PI * (NOIR * BRUN + f_robe.rgb) * clamp(dot(f_n, l), 0.0, 1.0), 0.80 * v_ou.x);
		c = mix(c, SOLEIL_DIRECT / PI * f_robe.rgb * clamp(dot(f_n, l), 0.0, 1.0), f_robe.a) * ATTENUATION * v_jour.x * mix(0.4, 1.0, v_sens.w);
		DIFFUSE_LIGHT += max(avant_ecran(f_piece + c) - f_vu, vec3(0.0));
	}
}
