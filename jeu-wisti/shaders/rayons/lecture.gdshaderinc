// Relire la lumière d'une pièce (voir atlas.gdshaderinc) : sur le sol, sur un mur, ou en un point de l'air.
#include "res://shaders/rayons/atlas.gdshaderinc"
global uniform sampler2D clarte_ici : filter_linear, repeat_disable; // la lumière de cette pièce
global uniform vec4 salle_ici; // ses murs : x et z les plus petits, puis les plus grands
global uniform float plafond_ici;
// La lampe la plus forte, calculée en direct : sa couleur (w : 1 s'il y en a une), où elle est (w : son abat-jour), et l'ombre des meubles.
global uniform vec4 lampe_prise;
global uniform vec4 lampe_la;
global uniform sampler2D ombre_lampe : filter_linear, repeat_disable;
// Le peintre force un peu le trait : plus de lumière franche, moins de lumière vague, pour autant de clarté.
mediump float reste_vague() { return 1.0 - 0.24 * lampe_prise.w; }
mediump vec3 sous_la_lampe(vec3 p, vec3 n, vec2 ou) {
	vec3 d = lampe_la.xyz - p;
	float l2 = dot(d, d);
	d *= inversesqrt(l2);
	mediump float abat = mix(1.0, mix(0.30, 1.0, smoothstep(0.48, 0.80, abs(d.y))), lampe_la.w);
	return lampe_prise.rgb * (1.75 * abat * max(dot(n, d), 0.0) / (l2 + 0.02) * textureLod(ombre_lampe, ou, 0.0).r);
}
// Entre les points, une courbe douce plutôt qu'une ligne droite : quatre lectures au lieu d'une, et plus aucun petit carreau.
vec3 lit_doux(vec2 uv) {
	vec2 p = uv * ATLAS - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = 1.0 - g0;
	vec2 a = (i - 0.5 + w1 / g0) / ATLAS;
	vec2 b = (i + 1.5 + w3 / g1) / ATLAS;
	return g0.y * (g0.x * textureLod(clarte_ici, a, 0.0).rgb + g1.x * textureLod(clarte_ici, vec2(b.x, a.y), 0.0).rgb)
			+ g1.y * (g0.x * textureLod(clarte_ici, vec2(a.x, b.y), 0.0).rgb + g1.x * textureLod(clarte_ici, b, 0.0).rgb);
}
// Le tour de la pièce, net ou flou. q : l'angle et la hauteur (sur_le_tour).
mediump vec3 lit_tour(vec2 q) { return textureLod(clarte_ici, (COIN_TOUR + vec2(fract(q.x), clamp(q.y, 0.004, 0.996)) * TOUR) / ATLAS, 0.0).rgb; }
mediump vec3 lit_flou(vec2 q) { return textureLod(clarte_ici, (COIN_FLOU + vec2(fract(q.x), clamp(q.y, 0.02, 0.98)) * FLOU_VU) / ATLAS, 0.0).rgb; }
void lit_sondes(vec3 p, out vec4 r, out vec4 v, out vec4 b) {
	vec2 bas;
	vec2 haut;
	float k;
	ou_sonde(p, salle_ici, bas, haut, k);
	r = mix(textureLod(clarte_ici, bas, 0.0), textureLod(clarte_ici, haut, 0.0), k);
	bas.y += SONDE_SUIVANTE;
	haut.y += SONDE_SUIVANTE;
	v = mix(textureLod(clarte_ici, bas, 0.0), textureLod(clarte_ici, haut, 0.0), k);
	bas.y += SONDE_SUIVANTE;
	haut.y += SONDE_SUIVANTE;
	b = mix(textureLod(clarte_ici, bas, 0.0), textureLod(clarte_ici, haut, 0.0), k);
}
