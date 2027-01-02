shader_type canvas_item;
// La lumière du soleil telle qu'elle sort des fenêtres, vue par le soleil : les vitres, l'ombre des petits bois, les branches du dehors qui
// bougent. Comme ses rayons sont parallèles, cette seule petite image dit, pour tout point de la pièce, s'il y est (scripts/maison/rais.gd).
render_mode unshaded, blend_disabled;
uniform sampler2D feuillage : filter_linear_mipmap, repeat_enable;
uniform vec3 vers_lui = vec3(0.0, 1.0, 0.0);
uniform vec3 coin = vec3(0.0); // le point de la pièce au coin de l'image, puis ses deux bords
uniform vec3 bord_u = vec3(1.0, 0.0, 0.0);
uniform vec3 bord_v = vec3(0.0, 1.0, 0.0);
// Les vitres par où il entre, deux nombres à quatre chacune : le mur (0 au fond, 1 à gauche, 2 à droite, 3 devant), le milieu, le bas,
// le haut ; la demi-largeur, les carreaux en large, en haut, le plan du mur.
uniform vec4 vitres[8];
uniform int combien = 0; // -1 : au jardin, pas de vitres ; le soleil passe à travers un grand feuillage
uniform sampler2D ombrage : filter_linear, repeat_enable; // (atelier/maison/ombrage.py)
uniform vec4 cadre; // au jardin : ce que l'image couvre, vu par le soleil (m)
global uniform sampler2D coup : filter_linear_mipmap_anisotropic, repeat_enable;
// Par endroits un feuillage au-dessus de nous, que le vent remue : des taches de soleil rondes et molles ; ailleurs, le plein soleil.
float sous_l_arbre(vec2 m) {
	vec2 w = vec2(sin(TIME * 0.7 + m.x * 1.3) + 0.5 * sin(TIME * 1.9 + m.y * 3.0), sin(TIME * 1.1 + m.x * 2.0)) * vec2(0.0050, 0.0032);
	float a = textureLod(ombrage, m / 2.1 + w, 0.0).r;
	float b = textureLod(ombrage, vec2(m.x * 0.80 - m.y * 0.60, m.x * 0.60 + m.y * 0.80) / 3.5 - w * 0.7 + vec2(0.3, 0.6), 0.0).r;
	float dense = smoothstep(0.37, 0.50, textureLod(coup, m * 0.045 + 0.21, 3.0).b);
	return mix(1.0, mix(0.08, 1.0, smoothstep(0.08, 0.80, a * 0.55 + b * 0.45)), dense);
}
float par_la_vitre(vec3 p, vec4 a, vec4 b) {
	bool face = a.x < 0.5 || a.x > 2.5; // au fond, ou devant
	vec3 q = p + vers_lui * (face ? (b.w - p.z) / vers_lui.z : (b.w - p.x) / vers_lui.x);
	float u = (face ? q.x : q.z) - a.y;
	float haut = (a.w - a.z) * 0.5;
	float y = q.y - a.z - haut;
	vec2 dans = smoothstep(vec2(0.03), vec2(-0.03), vec2(abs(u) - b.x, abs(y) - haut));
	if (dans.x * dans.y <= 0.0) return 0.0;
	const float FLOU = 0.024;
	vec2 c = vec2((u / b.x * 0.5 + 0.5) * b.y, (y / haut * 0.5 + 0.5) * b.z);
	vec2 bois = (0.5 - abs(fract(c) - 0.5)) * vec2(2.0 * b.x / b.y, 2.0 * haut / b.z); // du trait le plus proche, en mètres
	vec2 passe = smoothstep(vec2(0.017 - FLOU), vec2(0.017 + FLOU), bois);
	float vent = sin(TIME * 0.7 + u * 1.3) + 0.5 * sin(TIME * 1.9 + q.y * 3.0);
	vec2 uv = vec2(u + 1.12 + a.x * 0.7, 2.25 - q.y) / 2.4 + vec2(vent * 0.0042, sin(TIME * 1.1 + u * 5.0) * 0.0025);
	return dans.x * dans.y * mix(0.12, 1.0, passe.x * passe.y) * textureLod(feuillage, vec2(uv.x, clamp(uv.y, 0.002, 0.998)), 0.0).r;
}
void fragment() {
	vec3 p = coin + bord_u * UV.x + bord_v * UV.y;
	float r = combien < 0 ? sous_l_arbre(cadre.xy + cadre.zw * UV) : 0.0;
	for (int i = 0; i < combien; i++) r += par_la_vitre(p, vitres[i * 2], vitres[i * 2 + 1]);
	COLOR = vec4(vec3(min(r, 1.0)), 1.0);
}
