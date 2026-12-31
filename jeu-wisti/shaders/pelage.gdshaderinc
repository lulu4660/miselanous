// La robe d'un chat : le relief de ses mèches, couchées dans le sens du poil (coups_poil.png pour le corps, ses photos pour la tête),
// et la vraie lumière de la pièce par-dessus (chat_peint.gdshaderinc).
// TANGENT = sens du poil, COLOR.r = creux du corps, COLOR.g = ombre sous la mâchoire, COLOR.b = longueur, COLOR.a = peau nue, UV2.x = type de peau (0 truffe, 0.35 coussinet, 0.7 oreille, -1 dans la bouche),
// UV2.y = poil clairsemé (la tempe : on y devine sa peau).
// Avec COULEURS (Bibou), une texture dit ce que chaque poil diffuse : blanc, noir, rose.
render_mode cull_disabled, ambient_light_disabled, specular_disabled; // les deux faces : dans un pli, la peau se retourne
#include "res://shaders/chat_peint.gdshaderinc"

uniform sampler2D coups : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0); // xyz monde, w = force
uniform vec3 sens_caresse = vec3(0.0);
uniform float souffle = 0.0;
uniform vec3 ballant = vec3(0.0); // le ventre suit les pas avec un temps de retard
#ifdef COULEURS
uniform vec3 entre_pattes = vec3(0.0, -9.0, 0.0); // le fond du pli entre ses pattes avant (monde) : sur du blanc, il se verrait
uniform sampler2D robe_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black; // RVB ce qu'il diffuse, A dessus ou dessous
#else
uniform sampler2D peau_photo : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent; // R pente, G sens, B dessus ou dessous, A tête
uniform float photo = 0.0;
#endif
varying vec3 v_monde;
uniform float gueule = 0.0; // bouche ouverte : on voit le bord de ses lèvres, noires elles aussi

varying vec4 v_sens; // w : poil clairsemé (tempe)
varying vec4 v_etat; // peau nue, creux, paupière, dessous de la tête
varying vec4 v_genre; // truffe, oreille, bouche, coussinet : pesés point par point, sinon un liseré rose naît entre l'œil et le poil
const vec3 PEAU_TEMPE = vec3(0.046, 0.0375, 0.0350); // sa peau brune
const float LARGE_REFLET = 0.24;
varying mediump vec3 f_n; // monde
varying mediump vec3 f_v;
varying mediump vec3 f_t;
varying mediump vec4 f_robe;
varying mediump vec3 f_peau;
varying mediump vec3 f_piece; // ce que la pièce lui donne déjà, avant le soleil
varying mediump vec3 f_fil; // peau nue, à quel point il est au-dessus, tempe
varying mediump vec3 f_vu; // la même, telle que l'écran la montrera

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz) / taille);
	vec3 sens = normalize(TANGENT + sens_caresse * appui * 1.4);
	v_etat.x = COLOR.a;
	v_genre = vec4(step(abs(UV2.x), 0.1), step(abs(UV2.x - 0.70), 0.1), step(UV2.x, -0.5), step(abs(UV2.x - 0.35), 0.1));
	v_etat.y = mix(0.20, 1.0, smoothstep(0.20, 0.85, COLOR.r)) * sous_la_tete(monde) * entre_cuisses(monde) * sous_la_queue(monde) * pres_du_sol(monde, MODEL_MATRIX[3].y);
#ifdef COULEURS
	v_etat.y *= mix(0.10, 1.0, smoothstep(0.010, 0.050, distance(monde, entre_pattes) / taille));
#endif
	v_etat.w = (1.0 - COLOR.g) * (1.0 - COLOR.g); // sous sa mâchoire, la lumière n'entre presque pas
	v_monde = monde;
	v_etat.z = 1.0 - smoothstep(0.20, 0.42, COLOR.r); // paupières, fond des narines
	v_etat.y = mix(v_etat.y, 0.95, v_etat.z * step(0.9, UV2.x));
	VERTEX += (NORMAL * souffle + ballant) * smoothstep(0.45, 0.65, COLOR.b);
#ifdef COULEURS
	float ras = 1.0 - smoothstep(0.55, 0.72, COLOR.b); // sur sa tête et ses pattes, le poil est court : pas de grosses touffes
#else
	float ras = UV2.y;
#endif
	v_sens = vec4((MODEL_MATRIX * vec4(sens, 0.0)).xyz, ras); // tout tient dans les mêmes canaux : le téléphone n'en accepte pas un de plus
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
	mediump vec4 k = texture(coups, UV);
	mediump float loin = clamp(textureQueryLod(coups, UV).x * 0.42, 0.0, 0.85); // de loin, les touches se fondent
	mediump vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	mediump vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	mediump vec3 t = normalize(v_sens.xyz - n * dot(v_sens.xyz, n));
#ifdef COULEURS
	mediump vec4 ph = texture(robe_couleur, UV);
	f_robe = vec4(ph.rgb, 0.0);
#else
	mediump vec4 ph = texture(peau_photo, UV);
	f_robe = vec4(ph.rgb, ph.a * photo);
#endif
	mediump float bouche = smoothstep(0.2, 0.7, v_genre.z);
	f_fil.x = smoothstep(0.25, 0.75, v_etat.x) * mix(1.0, clamp(v_genre.x + v_genre.y + v_genre.z + v_genre.w, 0.0, 1.0), f_robe.a);
	f_fil.y = mix(clamp(0.5 + (k.b - 0.5) * 1.3 - (k.a - 0.5) * 0.10, 0.0, 1.0), 0.5, loin);
#ifdef COULEURS
	f_fil.y = mix(clamp(mix(f_fil.y, 0.5, 0.75 * v_sens.w) + (ph.a - 0.5) * (0.9 + 0.5 * v_sens.w), 0.0, 1.0), 0.5, loin * 0.6);
#else
	f_fil.y = mix(f_fil.y, ph.b, f_robe.a); // sur sa tête, ses vrais poils
#endif
	// chaque touffe est un petit volume rond, tourné un peu à sa façon
	n = normalize(n + v * 0.7 * v_etat.z * (1.0 - v_genre.x)); // le poil de la paupière prolonge celui de la joue
	mediump float relief = (1.0 - f_fil.x) * (1.0 - loin) * (1.0 - f_robe.a);
#ifdef COULEURS
	relief *= 1.0 - 0.72 * v_sens.w;
#endif
	n = normalize(n + (cross(n, t) * (k.r - 0.5) * 0.85 + t * (k.g - 0.5) * 0.14) * relief);
	// la peau nue a son relief fin, elle aussi
	vec3 px = dFdx(v_monde);
	vec3 py = dFdy(v_monde);
	vec2 bosse = vec2(dFdx(ph.b), dFdy(ph.b));
	mediump float nue = f_fil.x * f_robe.a;
	if (nue > 0.004) {
		vec3 r1 = cross(py, n);
		vec3 r2 = cross(n, px);
		float det = dot(px, r1);
		n = normalize(abs(det) * n - sign(det) * (bosse.x * r1 + bosse.y * r2) * (0.00045 * nue));
	}
	t = normalize(t - n * dot(t, n));
	// les poils ne sont pas tous couchés pareil : ceux du dessus se redressent, le reflet s'y brise en fils
	mediump float pente_poil = mix(COUCHE + (f_fil.y - 0.5) * 0.60 * (1.0 - loin), (ph.r - 0.5) * PI, f_robe.a);
	t = couche(n, t, (ph.g - 0.5) * PI * f_robe.a, pente_poil);
	// la peau nue : truffe, intérieur de l'oreille, bord des yeux, coussinets
	mediump float oreille = v_genre.y / max(v_etat.x, 0.4);
	oreille = clamp(oreille, 0.0, 1.0);
#ifdef COULEURS
	mediump vec3 peau = mix(f_robe.rgb, vec3(0.30, 0.115, 0.110), bouche * smoothstep(0.02, 0.25, gueule)); // la bouche ouverte est rose
#else
	mediump vec3 peau = vec3(0.0130, 0.0112, 0.0118);
	peau = mix(peau, vec3(0.0185, 0.0165, 0.0162) * (0.8 + 0.4 * k.b), smoothstep(0.25, 0.75, v_genre.x)); // sa truffe est noire
	peau = mix(peau, vec3(0.088, 0.066, 0.061), smoothstep(0.25, 0.75, v_genre.w)); // ses coussinets, gris-brun
	peau = mix(peau, vec3(0.0215, 0.0180, 0.0174) * TEINTE * mix(0.35, 1.65, f_fil.y) * mix(0.55, 1.0, smoothstep(0.45, 1.0, v_etat.x)), oreille); // brun-gris sombre, avec ses poils fins
	peau = mix(peau, mix(vec3(0.0085, 0.0082, 0.0080), vec3(0.030, 0.0135, 0.0145), smoothstep(0.02, 0.25, gueule)), bouche); // fermée, ses lèvres se perdent dans le noir
#endif
	f_peau = peau;
	mediump float o = mix(0.30, 1.0, v_etat.y) * (FRONT_FACING ? 1.0 : 0.6); // les creux du corps voient moins la pièce
	mediump float machoire = v_etat.w;
#ifdef COULEURS
	// dans un creux blanc, la lumière rebondit d'un poil à l'autre : l'ombre y est bien plus claire
	mediump float blanc = blancheur(f_robe.rgb);
	o = mix(o, sqrt(o), blanc);
	machoire = mix(0.30 + 0.70 * machoire, 0.45 + 0.55 * machoire, blanc);
#endif
	mediump vec3 vitres = reflet_sources(v_monde, t, n, v, LARGE_REFLET, v_jour.yz);
#ifdef COULEURS
	mediump vec3 poil = poil_colore(n, v, t, f_fil.y, f_robe.rgb, vitres);
	f_fil.z = 0.0;
#else
	mediump vec3 poil = poil_dans_la_piece(n, v, t, f_fil.y, TEINTE, vitres);
	// à la tempe, le poil est rare : entre les poils du dessus, c'est sa peau qui prend la lumière
	f_fil.z = clamp(v_sens.w, 0.0, 1.0) * smoothstep(0.80, 0.30, f_fil.y) * (1.0 - f_fil.x) * 0.50;
	poil = mix(poil, PEAU_TEMPE * clarte(n), f_fil.z);
#endif
	// un éclat doux et mouillé sur la truffe
	mediump vec3 nu = peau * clarte(n) + vitres * 0.35 * oreille;
	mediump float mouille = smoothstep(0.25, 0.75, v_genre.x);
	nu += clarte(reflect(-v, n)) * vec3(0.050, 0.047, 0.045) * mouille * smoothstep(0.30, 1.0, dot(reflect(-v, n), normalize(vec3(-0.3, 0.9, 0.2))) * 0.5 + 0.5);
#ifndef COULEURS
	nu = mix(nu, vec3(1.03, 1.0, 0.98) * dot(nu, vec3(0.3, 0.5, 0.2)), 0.80 * mouille); // noire, sans violet
#endif
	// à contre-jour, le soleil traverse ses oreilles
	nu += vec3(0.040, 0.0185, 0.0130) * oreille * soleil_tete * v_jour.x * smoothstep(0.15, 0.75, dot(-v, vers_soleil)) * (0.6 + 0.5 * k.b);
	mediump float narine = v_etat.z;
#ifdef COULEURS
	narine = 0.68 * smoothstep(0.35, 1.0, narine); // une fente douce, dans le rose
#endif
	f_piece = mix(poil, nu, f_fil.x) * o * mix(1.0, 1.0 - 0.92 * narine, smoothstep(0.25, 0.75, v_genre.x)) * machoire;
	ALBEDO = vec3(1.0);
	f_vu = avant_ecran(f_piece);
	EMISSION = f_vu;
	f_n = n;
#ifdef COULEURS
	if (!FRONT_FACING) { // le fond d'un pli, vu entre deux plaques de poil : une ombre, jamais la fenêtre ni le soleil
		f_piece = vec3(0.105, 0.080, 0.066) * clarte(n);
		f_vu = avant_ecran(f_piece);
		EMISSION = f_vu;
		f_n = -vers_soleil;
	}
#endif
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD) * 0.42;
	if (brume > 0.0) {
		ALBEDO = vec3(1.0 - brume);
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
	f_t = t;
	f_v = v;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// à l'ombre, ou tourné de l'autre côté, le soleil n'ajoute rien
		if (ATTENUATION * v_jour.x > 0.0 && dot(f_n, vers_soleil) > -0.06) {
			mediump vec3 l = vers_soleil;
#ifdef COULEURS
			mediump vec3 c = poil_colore_au_soleil(f_n, f_v, l, f_t, f_fil.y, f_robe.rgb, LARGE_REFLET);
#else
			mediump vec3 c = poil_au_soleil(f_n, f_v, l, f_t, f_fil.y, TEINTE, LARGE_REFLET);
#endif
			c = mix(c, SOLEIL_DIRECT / PI * PEAU_TEMPE * clamp(dot(f_n, l), 0.0, 1.0), f_fil.z);
			c = mix(c, SOLEIL_DIRECT / PI * f_peau * clamp(dot(f_n, l), 0.0, 1.0), f_fil.x) * ATTENUATION * v_jour.x * mix(0.5, 1.0, v_etat.y) * smoothstep(0.12, 0.96, v_etat.w); // contre la joue, le soleil n'entre pas
			DIFFUSE_LIGHT += max(avant_ecran(f_piece + c) - f_vu, vec3(0.0)); // la courbe de l'écran se prend sur le total
		}
	}
}
