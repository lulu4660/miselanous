shader_type spatial;
// Tout ce qui pousse au jardin : touffes d'arbre tournées vers nous, fleurs et légumes sur leurs cartes. La lumière est celle des rayons lancés
// en direct ; le soleil passe entre les feuilles et leur ombre bouge dans l'herbe. La maille est faite par scripts/maison/verdure.gd :
// VERTEX = cœur de la touffe (ou point de la carte), UV2 = le coin de la touffe, COLOR = (jour qui y entre, hasard),
// CUSTOM0 = les couleurs (feuille, fleur, cœur : zones du meuble) et la hauteur sur la tige.
render_mode cull_disabled, ambient_light_disabled, specular_disabled, world_vertex_coords, alpha_to_coverage;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/vert.gdshaderinc"
uniform sampler2D image : filter_linear_mipmap, repeat_disable; // maison/verdure.png : ton, fleur, cœur
uniform vec4 zones[8];
uniform float choisi = 0.0;
uniform float loin_de_tout = 0.0; // 1 : un arbre du paysage, hors de la portée des sondes
varying mediump vec3 v_vert;
varying mediump vec3 v_fleur;
varying mediump vec3 v_coeur;
varying mediump vec3 v_clarte;
varying mediump vec2 v_soleil; // ce qu'il en reçoit, et de quel côté
varying vec3 v_la; // où son ombre se lit
varying float v_loin;
varying mediump float v_haut;
varying mediump float v_plat; // un arbre au loin : ses rameaux se fondent, on ne les compte plus

void vertex() {
	vec3 n = normalize(NORMAL);
	vec3 c = VERTEX;
	vec2 w = vent(c, TIME + COLOR.g * 0.8);
	bool touffe = dot(UV2, UV2) > 0.0;
	if (loin_de_tout < 0.5) c.xz += frole(c) * 0.055 * smoothstep(0.02, 0.14, c.y); // un chat les frôle
	v_vert = vert_vrai(zones[int(CUSTOM0.r * 255.0 + 0.5)].rgb, COLOR.g) * (1.0 - 0.30 * loin_de_tout);
	v_fleur = zones[int(CUSTOM0.g * 255.0 + 0.5)].rgb;
	v_coeur = zones[int(CUSTOM0.b * 255.0 + 0.5)].rgb;
	float d = distance(c, CAMERA_POSITION_WORLD);
	v_la = c + vers_soleil * 0.05;
	if (touffe) {
		c += vec3(w.x, 0.3 * w.y, w.y) * 0.012 * clamp(c.y, 0.15, 2.2);
		float a = (w.x + 0.6 * sin(TIME * 2.3 + COLOR.g * 40.0)) * 0.035 + (fract(COLOR.g * 17.0) - 0.5) * 2.6; // aucune ne pousse dans le même sens
		vec2 o = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * UV2 * mix(1.24, 1.55, loin_de_tout);
		if (!IN_SHADOW_PASS) o *= smoothstep(0.25, 0.65, d); // tout contre l'œil, une feuille ne cache pas tout
		v_la = c + vers_soleil * length(UV2) * 0.62;
		c += INV_VIEW_MATRIX[0].xyz * o.x + INV_VIEW_MATRIX[1].xyz * o.y;
	} else {
		float h = CUSTOM0.a * 2.55;
		c.xz += (w * 0.045 + (vec2(COLOR.g, fract(COLOR.g * 7.0)) - 0.5) * 0.10) * h * h / (0.35 + h);
	}
	VERTEX = c;
	vec4 r;
	vec4 v;
	vec4 b;
	vec3 ou = vec3(clamp(c.xz, salle_ici.xy, salle_ici.zw), c.y).xzy;
	lit_sondes(mix(ou, vec3((salle_ici.x + salle_ici.z) * 0.5, 2.6, (salle_ici.y + salle_ici.w) * 0.5), loin_de_tout), r, v, b);
	mediump vec3 jour = max(vec3(dot(r.xyz, n) + r.w, dot(v.xyz, n) + v.w, dot(b.xyz, n) + b.w), vec3(r.w, v.w, b.w) * 0.30);
	v_clarte = jour * REBONDS * mix(0.30, 1.12, COLOR.r);
	vec3 vue = normalize(c - CAMERA_POSITION_WORLD);
	float nl = dot(n, vers_soleil);
	float contre = pow(clamp(dot(vue, vers_soleil), 0.0, 1.0), 2.0); // à contre-jour, les feuilles s'allument
	v_soleil = vec2((0.08 + 0.86 * clamp(nl * 0.8 + 0.2, 0.0, 1.0) + 0.42 * contre) * mix(0.35, 1.0, COLOR.r), nl);
	v_loin = d;
	v_plat = touffe ? 0.65 * smoothstep(1.5, 9.0, d) : 0.0;
	v_haut = 0.5 + 0.5 * n.y;
}

void fragment() {
	mediump vec4 t = texture(image, UV);
	t.r = mix(t.r, clamp(0.36 + 2.6 * (texture(coup, UV * 6.0).g - 0.5), 0.0, 1.0), v_plat * (1.0 - t.g));
	mediump vec3 fleur = mix(v_fleur, v_coeur, t.b) * (0.42 + 0.78 * t.r);
	mediump vec3 c = mix(vert_feuille(v_vert, t.r, t.b), fleur, smoothstep(0.3, 0.7, t.g));
	c = givree(c, smoothstep(0.4, 1.0, v_haut), t.r);
	if (temps.w > 0.0) c = feuille_enneigee(c, v_haut, t.r);
	mediump float voile = voile_d_air(v_loin);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(v_la, 1.0)).xyz;
	ALBEDO = c * (1.0 - voile) * smoothstep(0.02, 0.55, t.r + 0.22 * v_soleil.y + 0.10 * t.g);
	EMISSION = mix(c * v_clarte, air_dehors.rgb, voile);
	if (choisi != 0.0) EMISSION = mix(EMISSION, choisi > 0.0 ? vec3(0.42, 1.05, 0.50) : vec3(1.4, 0.20, 0.14), 0.22 + 0.10 * sin(TIME * 5.0));
	ALPHA = clamp((t.a - 0.45) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.3;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += or_soleil * 2.9 * v_soleil.x * ATTENUATION * par_les_vitres(v_la);
}
