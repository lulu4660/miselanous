shader_type spatial;
// La litière : des milliers de petits grains. « creuse » dit où la pelle et les pattes sont passées ; le reste est vraie lumière.
render_mode ambient_light_disabled, specular_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
uniform sampler2D creuse : filter_linear, repeat_disable; // la hauteur de chaque point (m)
uniform sampler2D grains : filter_linear_mipmap_anisotropic, repeat_enable; // maison/grain_sable.py
uniform sampler2D neuf : filter_linear, repeat_disable, hint_default_black; // là où l'on vient d'en verser du propre
uniform vec4 zones[8]; // celles du bac : son sable est la troisième
uniform vec2 taille = vec2(0.449, 0.627); // ce que couvre l'image (m)
uniform float relief = 1.0; // 0 : tout plat
uniform float choisi = 0.0;
varying vec3 v_monde;
varying vec2 v_ici;
varying float v_bord;
varying mat3 v_tour;
varying vec3 v_haut; // vers où regarde la surface, avant ses creux
void vertex() {
	v_ici = VERTEX.xz;
	v_bord = COLOR.r;
	VERTEX.y += textureLod(creuse, UV, 0.0).r * relief * COLOR.g;
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_tour = mat3(MODEL_MATRIX);
	v_haut = NORMAL;
}
float h(vec2 uv) { return textureLod(creuse, uv, 0.0).r; }
void fragment() {
	vec2 pas = 1.0 / vec2(textureSize(creuse, 0));
	float ici = h(UV);
	float g = h(UV - vec2(pas.x, 0.0));
	float d = h(UV + vec2(pas.x, 0.0));
	float a = h(UV - vec2(0.0, pas.y));
	float b = h(UV + vec2(0.0, pas.y));
	vec2 pente = vec2(d - g, b - a) / (2.0 * pas * taille) * relief;
	// un creux garde l'ombre, une crête prend le jour
	float loin = 0.25 * (h(UV + pas * vec2(5.0, 0.0)) + h(UV - pas * vec2(5.0, 0.0)) + h(UV + pas * vec2(0.0, 5.0)) + h(UV - pas * vec2(0.0, 5.0)));
	mediump float cache = clamp(1.0 + (ici - loin) * relief * 62.0, 0.34, 1.22);
	mediump vec4 q = texture(grains, v_ici / 0.092);
	mediump vec2 grain = (q.xy - 0.5) * 1.5;
	vec3 n = normalize(v_tour * normalize(v_haut + vec3(-pente.x + grain.x, 0.0, -pente.y + grain.y)));
	vec3 doux = normalize(v_tour * normalize(v_haut + vec3(-pente.x, 0.0, -pente.y)));
	mediump float lent = texture(coup, v_ici * 3.1).b;
	mediump vec3 c = zones[2].rgb * (0.62 + 0.60 * q.b) * (0.93 + 0.14 * lent);
	c = mix(c, c * vec3(0.98, 0.95, 0.90), smoothstep(0.004, -0.030, ici)); // au fond, il est un peu plus frais
	c = mix(c, vec3(0.80, 0.79, 0.74) * (0.74 + 0.50 * q.b), 0.80 * textureLod(neuf, UV, 0.0).r);
	mediump vec4 sr;
	mediump vec4 sv;
	mediump vec4 sb;
	lit_sondes(v_monde + doux * 0.05, sr, sv, sb);
	vec3 m = normalize(mix(doux, n, 0.75));
	mediump vec3 jour = max(vec3(dot(sr.xyz, m) + sr.w, dot(sv.xyz, m) + sv.w, dot(sb.xyz, m) + sb.w), vec3(sr.w, sv.w, sb.w) * 0.22);
	mediump vec3 chat = ombre_des_chats(vec3(v_monde.x, v_monde.y - ici * relief, v_monde.z));
	ALBEDO = c;
	EMISSION = c * jour * REBONDS * ombre_peinte(chat.x * chat.y) * creux(chat.z) * mix(vec3(0.20, 0.15, 0.20), vec3(1.0), v_bord) * cache * (0.55 + 0.45 * q.a);
	if (choisi != 0.0) EMISSION = mix(EMISSION, choisi > 0.0 ? vec3(0.42, 1.05, 0.50) : vec3(1.4, 0.20, 0.14), 0.22 + 0.10 * sin(TIME * 5.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		mediump float l = dot(NORMAL, LIGHT);
		if (l > 0.0) DIFFUSE_LIGHT += or_soleil * 2.9 * l * par_les_vitres(v_monde) * ATTENUATION;
	}
}
