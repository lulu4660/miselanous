shader_type spatial;
// La robe de Wisti : des coups de pinceau couchés dans le sens du poil (coups_poil.png), sa vraie tête repeinte d'après ses photos.
// TANGENT = sens du poil, COLOR.r = creux du corps, COLOR.b = longueur, COLOR.a = peau nue, UV2.x = type de peau (0 truffe, 0.35 coussinet, 0.7 oreille, -1 dans la bouche).
render_mode cull_disabled, ambient_light_disabled, specular_disabled; // les deux faces : dans un pli, la peau se retourne
#include "res://shaders/chat_peint.gdshaderinc"

uniform sampler2D coups : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0); // xyz monde, w = force
uniform vec3 sens_caresse = vec3(0.0);
uniform float souffle = 0.0;
uniform vec3 ballant = vec3(0.0); // le ventre suit les pas avec un temps de retard
uniform sampler2D peau_photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent; // sa robe, A = confiance
uniform float photo = 0.0;
uniform float gueule = 0.0; // bouche ouverte : on voit le bord de ses lèvres, noires elles aussi

varying vec3 v_sens;
varying float v_nue;
varying vec4 v_genre; // truffe, oreille, bouche, coussinet : pesés point par point, sinon un liseré rose naît entre l'œil et le poil
varying float v_creux;
varying float v_paupiere; // ses paupières : plus sombres (COLOR.r presque nul, écrit par atelier/9_dessin.py)
varying float v_col;
varying vec3 f_n; // monde
varying vec3 f_t;
varying float f_valeur;
varying vec4 f_robe;
varying vec3 f_peau;
varying float f_nu;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
	vec3 sens = normalize(TANGENT + sens_caresse * appui * 1.4);
	v_nue = COLOR.a;
	v_genre = vec4(step(abs(UV2.x), 0.1), step(abs(UV2.x - 0.70), 0.1), step(UV2.x, -0.5), step(abs(UV2.x - 0.35), 0.1));
	v_creux = mix(0.50, 1.0, smoothstep(0.20, 0.85, COLOR.r)) * sous_la_tete(monde) * entre_cuisses(monde) * sous_la_queue(monde) * pres_du_sol(monde, MODEL_MATRIX[3].y);
	v_col = col(monde);
	v_paupiere = 1.0 - smoothstep(0.20, 0.42, COLOR.r);
	VERTEX += (NORMAL * souffle + ballant) * smoothstep(0.45, 0.65, COLOR.b);
	v_sens = (MODEL_MATRIX * vec4(sens, 0.0)).xyz;
	v_feuille = entre_les_feuilles(monde, TIME) * par_les_vitres(monde);
	vec3 sonde = place_sonde(monde);
	v_sr = textureLod(sondes_r, sonde, 0.0);
	v_sv = textureLod(sondes_v, sonde, 0.0);
	v_sb = textureLod(sondes_b, sonde, 0.0);
}

void fragment() {
	vec4 k = texture(coups, UV);
	float loin = clamp(textureQueryLod(coups, UV).x * 0.42, 0.0, 0.85); // de loin, les touches se fondent
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 t = normalize(v_sens - n * dot(v_sens, n));
	vec4 ph = texture(peau_photo, UV);
	float bouche = smoothstep(0.2, 0.7, v_genre.z);
	f_robe = vec4(ph.rgb, ph.a * photo * (1.0 - bouche) * (1.0 - 0.35 * v_paupiere));
	f_nu = smoothstep(0.25, 0.75, v_nue);
	f_valeur = mix(clamp(0.5 + (k.b - 0.5) * 1.3 - (k.a - 0.5) * 0.10, 0.0, 1.0), 0.5, loin);
	f_valeur = mix(0.42, f_valeur, smoothstep(0.15, 0.65, v_creux)); // au fond d'un creux, les touches se perdent dans l'ombre
	f_valeur = mix(f_valeur, clamp(0.5 + (dot(f_robe.rgb, vec3(0.3, 0.5, 0.2)) - 0.0090) * 42.0, 0.0, 1.0), 0.70 * f_robe.a); // sur sa tête, les touches suivent ses vrais poils
	// chaque touffe est un petit volume rond, tourné un peu à sa façon
	float relief = (1.0 - f_nu) * (1.0 - loin) * mix(1.0, 0.22, f_robe.a);
	n = normalize(n + (cross(n, t) * (k.r - 0.5) * 0.85 + t * (k.g - 0.5) * 0.50) * relief);
	// la peau nue : truffe, intérieur de l'oreille, bord des yeux, coussinets
	float oreille = v_genre.y / max(v_nue, 0.4);
	oreille = clamp(oreille, 0.0, 1.0);
	vec3 peau = vec3(0.0130, 0.0112, 0.0118);
	peau = mix(peau, vec3(0.0185, 0.0165, 0.0162) * (0.8 + 0.4 * k.b), smoothstep(0.25, 0.75, v_genre.x)); // sa truffe est noire
	peau = mix(peau, vec3(0.088, 0.066, 0.061), smoothstep(0.25, 0.75, v_genre.w)); // ses coussinets, gris-brun
	peau = mix(peau, vec3(0.0225, 0.0180, 0.0176) * (0.45 + 1.1 * k.b) * mix(0.55, 0.95, smoothstep(0.45, 1.0, v_nue)), oreille); // brun-gris sombre, plus encore vers les bords
	peau = mix(peau, mix(vec3(0.010, 0.008, 0.009), vec3(0.030, 0.0135, 0.0145), smoothstep(0.02, 0.25, gueule)), bouche);
	f_peau = peau;
	float o = v_creux * (FRONT_FACING ? 1.0 : 0.6);
	vec3 ombre = ombre_peinte(o);
	vec3 poil = poil_dans_la_piece(n, v, f_valeur, f_robe) * ombre;
	// un éclat doux et mouillé sur la truffe
	vec3 nu = peau * clarte(n) * 1.5 * ombre;
	float mouille = smoothstep(0.25, 0.75, v_genre.x);
	nu += clarte(reflect(-v, n)) * vec3(0.050, 0.047, 0.045) * mouille * smoothstep(0.30, 1.0, dot(reflect(-v, n), normalize(vec3(-0.3, 0.9, 0.2))) * 0.5 + 0.5);
	nu = mix(nu, vec3(1.03, 1.0, 0.98) * dot(nu, vec3(0.3, 0.5, 0.2)), 0.80 * mouille); // noire, sans violet
	// à contre-jour, le soleil traverse ses oreilles
	nu += vec3(0.040, 0.0185, 0.0130) * oreille * soleil_tete * v_feuille * smoothstep(0.15, 0.75, dot(-v, VERS_SOLEIL)) * (0.6 + 0.5 * k.b);
	ALBEDO = vec3(1.0);
	EMISSION = mix(poil, nu, f_nu) * (1.0 - 0.18 * v_paupiere) * v_col;
	f_n = n;
	f_t = t;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
		vec3 l = normalize(mat3(INV_VIEW_MATRIX) * LIGHT);
		vec3 c = poil_au_soleil(f_n, v, l, f_t, f_valeur, f_robe.rgb, f_robe.a);
		c = mix(c, f_peau * smoothstep(0.0, 0.25, dot(f_n, l)), smoothstep(0.05, 0.45, v_nue));
		DIFFUSE_LIGHT += c * OR * 2.86 * ATTENUATION * v_feuille * mix(0.5, 1.0, v_creux) * v_col;
	}
}
