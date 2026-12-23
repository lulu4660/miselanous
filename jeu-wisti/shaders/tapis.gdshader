shader_type spatial;
// Tapis à longs poils et à carreaux, fait de couches superposées.
render_mode cull_back, diffuse_lambert_wrap;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform float couche = 0.0;
uniform float dessous = 0.0; // 1 : des touffes le recouvrent
uniform sampler2D brins : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 v_sol;
varying vec3 v_monde;
varying vec3 v_lampe;

float hasard(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5453); }

void vertex() {
	v_sol = VERTEX.xz;
	VERTEX.y += couche * mix(0.022, 0.013, dessous);
	VERTEX.xz += vec2(sin(VERTEX.x * 31.0 + VERTEX.z * 17.0), cos(VERTEX.z * 27.0 - VERTEX.x * 13.0)) * 0.006 * couche * couche;
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 b = texture(brins, v_sol * 2.6);
	float doux = texture(brins, v_sol * 0.9).b;
	if (couche > 0.0 && b.r < couche * 0.95) discard;
	vec2 bord = vec2(0.86, 0.72) - abs(v_sol);
	if (min(bord.x, bord.y) < (doux - 0.5) * 0.03) discard;
	vec2 c = v_sol * 5.2 + (doux - 0.5) * mix(0.35, 0.12, dessous);
	vec2 id = floor(c);
	float h = hasard(id);
	vec3 creme = vec3(0.72, 0.62, 0.48);
	vec3 brun = vec3(0.36, 0.25, 0.165);
	vec3 bleu = vec3(0.17, 0.21, 0.26);
	vec3 sable = vec3(0.55, 0.42, 0.29);
	vec3 rouille = vec3(0.42, 0.19, 0.09);
	vec3 col = mod(id.x + id.y, 2.0) < 0.5 ? creme : (h < 0.35 ? brun : (h < 0.65 ? bleu : (h < 0.88 ? sable : rouille)));
	col *= mix(0.80, 1.15, b.g) * mix(0.42, 1.0, couche) * mix(1.0, 0.62, dessous);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec2 m = vec2(v_monde.x + 0.90, v_monde.z + 0.78) / vec2(1.80, 1.52);
	vec4 l = texture(lumiere, m);
	IRRADIANCE = vec4(decode(l.rgb) * ombre_douce(v_monde) * force_reste, 1.0);
	v_lampe = lampe_au_sol(l.a);
	EMISSION = col * v_lampe;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.3) / 1.3, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	else DIFFUSE_LIGHT -= v_lampe * ombre_lampe(LIGHT, VIEW_MATRIX, ATTENUATION);
}
