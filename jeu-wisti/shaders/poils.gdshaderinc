// Les mèches du contour : elles dépassent là où le corps tourne, sous la même vraie lumière que le reste (chat_peint.gdshaderinc).
// TANGENT = sens du poil, NORMAL = peau, UV = (case + travers, avancée), UV2 = place sur la peau,
// COLOR = (hasard de la mèche, V, largeur / 3 mm, creux du corps), V < 0.5 : blancheur ; V > 0.5 : flanc soulevé par le souffle.
// UV.x = case + 8 × (de combien la mèche se dresse, sur 15) ; + 128 : un poil de la crête, caché tant qu'elle est couchée (COLOR.a = longueur / 3 cm).
render_mode cull_disabled, shadows_disabled, alpha_to_coverage, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"

uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0);
uniform vec3 sens_caresse = vec3(0.0);
uniform float finesse = 1.0; // largeur des mèches
uniform float souffle = 0.0;
uniform float crete = 0.0; // 1 : tout ému, le poil du dos et de la queue se dresse
uniform vec3 ballant = vec3(0.0);
#ifdef COULEURS
uniform sampler2D robe_couleur : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
#else
uniform sampler2D peau_photo : filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform float photo = 0.0;
#endif

varying vec3 v_sens;
varying vec3 v_cote;
varying vec3 v_n;
varying vec4 v_c; // hasard, blancheur, finesse à l'écran, creux du corps
varying vec3 v_uv; // travers, avancée, un poil seul
varying vec4 v_ph;
varying vec4 v_vitres; // w : la crête reste noire à contre-jour, ses poils sont serrés
varying mediump vec3 f_piece;
varying mediump vec3 f_n;
varying mediump float f_valeur;
varying mediump vec3 f_vu;

void vertex() {
	// La plupart des mèches sont couchées sur la peinture et ne se voient pas : pour elles, on s'arrête là. La marge est plus grande
	// que ce dont une mèche peut tourner entre son pied et sa pointe : elle est calculée en entier, ou pas du tout.
	float a = UV.y;
	float code = floor(UV.x);
	float epi = step(128.0, code);
	code -= 128.0 * epi;
	float dresse = floor(code / 8.0) / 15.0;
	float seul = step(6.5, mod(code, 8.0));
	// les touffes ne se lèvent pas toutes à la fois, ni toutes autant
	dresse *= smoothstep(0.0, 1.0, clamp(crete * 1.5 - 0.5 * COLOR.r, 0.0, 1.0)) * mix(0.75, 1.0, COLOR.r);
	float blanc = step(0.01, COLOR.g) * step(COLOR.g, 0.5); // le duvet clair de l'oreille : des traits fins
	float de_face = dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
	bool au_bord = epi < 0.5 && abs(de_face + 0.15) < 0.75 && (seul < 0.5 || COLOR.g > 0.01);
	bool crete_levee = epi > 0.5 && dresse > 0.05 && de_face < 0.98;
	if (blanc < 0.5 && !au_bord && !crete_levee) {
		// ses deux bords restent au même endroit : elle n'a pas de largeur, donc rien à dessiner
		v_sens = vec3(0.0);
		v_cote = vec3(0.0);
		v_n = vec3(0.0);
		v_c = vec4(0.0);
		v_uv = vec3(0.0);
		v_ph = vec4(0.0);
		v_vitres = vec4(0.0);
		v_sr = vec4(0.0);
		v_sv = vec4(0.0);
		v_sb = vec4(0.0);
		v_jour = vec3(0.0);
		v_cache = vec4(0.0);
	} else {
		vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
		float long = mix(0.0145, COLOR.a * 0.030, epi);
		VERTEX += (NORMAL * (0.92 - 0.12 * a) - TANGENT * mix(0.42, 0.24, a) * mix(0.6, 0.35 + 1.1 * fract(COLOR.r * 7.0), epi)) * long * a * dresse;
		float noir = mix(1.0, mix(0.35, mix(0.08, 0.26, a), epi), dresse);
		// la main couche le poil et l'entraîne
		VERTEX += (sens_caresse * 0.0050 - NORMAL * 0.0028) * appui * a;
		VERTEX += (NORMAL * souffle + ballant) * max(COLOR.g - 0.55, 0.0) / 0.45;
		// la mèche se tourne toujours vers nous, et ne devient jamais plus fine qu'un pixel
		vec3 oeil = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX); // le chat n'est jamais agrandi : pas besoin d'inverser
		vec3 vers = oeil - VERTEX;
		float dist = length(vers);
		vec3 c = normalize(cross(TANGENT, vers));
		float px = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float l = COLOR.b * 0.003 * (1.0 + 1.6 * dresse * (1.0 - epi)) * mix(finesse, 1.5 - 1.1 * a, seul);
		l *= mix(1.0, 0.40, blanc);
#ifdef COULEURS
		v_ph = vec4(textureLod(robe_couleur, UV2, 1.0).rgb, 0.0); // la couleur qu'il a à son pied
#else
		v_ph = textureLod(peau_photo, UV2, 1.0) * vec4(1.0, 1.0, 1.0, photo);
#endif
		// chaque mèche est faite de poils fins (voir fragment)
		float mini = px * mix(1.6, 1.2, max(seul, blanc));
		v_c.z = clamp(l / mini, 0.0, 1.0);
		v_c.z *= mix(1.0, smoothstep(0.20, 0.55, v_c.z), seul); // de loin, un poil seul s'efface au lieu de scintiller
		float u = fract(UV.x);
		// de face, on laisse voir la peinture du dessous ; la mèche ne sort que là où le corps tourne
		float face = dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
		float sort = (1.0 - smoothstep(0.10, 0.45, face)) * smoothstep(-0.75, -0.45, face);
		sort = COLOR.g > 0.01 && COLOR.g < 0.5 ? 1.0 : sort; // les poils clairs de l'oreille et du menton restent
		sort *= COLOR.g > 0.01 ? 1.0 : 1.0 - seul; // un poil isolé ferait une rayure dans le dessin
		sort = mix(sort, max(sort, 1.0 - smoothstep(0.50, 0.80, face)) * smoothstep(0.05, 0.45, dresse), epi);
		v_c.z *= sort * (1.0 - blanc * v_ph.a); // le duvet des oreilles est déjà sur ses photos
		VERTEX += c * (u - 0.5) * max(l, mini) * step(0.02, sort);
		v_sens = (MODEL_MATRIX * vec4(couche(NORMAL, TANGENT, (v_ph.g - 0.5) * PI * v_ph.a, mix(COUCHE + (COLOR.r - 0.5) * 0.6, (v_ph.r - 0.5) * PI, v_ph.a)), 0.0)).xyz;
		// sa longueur dit si la mèche est au bord du corps (1) ou couchée sur lui (presque 0) : là, elle prend la lumière de la robe,
		// sinon quelques brins trop clairs feraient de la neige sur son dos
		v_cote = (MODEL_MATRIX * vec4(c, 0.0)).xyz * mix(1.0, 0.12, smoothstep(0.06, 0.26, face) * (1.0 - blanc) * (1.0 - epi * dresse));
		v_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
		v_c.xy = vec2(COLOR.r, COLOR.g < 0.5 ? COLOR.g / 0.45 : 0.0);
		v_uv = vec3(u, a, seul);
		v_c.w = mix(0.30, 1.0, smoothstep(0.20, 0.90, max(COLOR.a, epi))) * mix(0.10, 1.0, smoothstep(0.02, 0.40, max(COLOR.a, epi))) * sous_la_tete(monde) * entre_cuisses(monde) * sous_la_queue(monde) * pres_du_sol(monde, MODEL_MATRIX[3].y);
		v_jour = vec3(soleil_ici(monde, TIME) * ombre_du_corps(monde, vers_soleil), 1.0, 1.0);
		v_cache = cache_ici(monde, normalize(v_n));
		vec3 sonde = place_sonde(monde);
		v_sr = textureLod(sondes_r, sonde, 0.0);
		v_sv = textureLod(sondes_v, sonde, 0.0);
		v_sb = textureLod(sondes_b, sonde, 0.0);
		v_vitres = vec4(reflet_vitres(monde, normalize(v_sens), normalize(v_n), normalize(CAMERA_POSITION_WORLD - monde), 0.0, 0.24, vitres_vues(monde)), noir);
	}
}

void fragment() {
	// la touche : large au pied, un peu ventrue, deux ou trois pointes au bout
	float a = v_uv.y;
	float x = abs(v_uv.x - 0.5) * 2.0;
	float dents = 0.5 + 0.5 * cos((v_uv.x + v_c.r) * TAU * (2.0 + floor(v_c.r * 1.99)));
	float bout = 1.0 - 0.34 * dents * smoothstep(0.35, 1.0, a);
	float forme = min((1.0 - x) * 1.0 - 0.62 * a * a, bout - a);
	float net = max(fwidth(forme), 0.02);
	// de vrais poils : huit fils par mèche, chacun sa longueur et sa courbe
	float fil = (v_uv.x + 0.35 * a * (v_c.r - 0.5)) * 8.0;
	float hasard = fract(sin(floor(fil) * 12.9898 + v_c.r * 78.233) * 43758.5453);
	float reste = 1.0 - a / (0.30 + 0.62 * hasard);
	float poil = (0.62 * sqrt(max(reste, 0.0)) - abs(fract(fil) - 0.5) * 2.0) / max(2.0 * fwidth(fil), 0.05);
	mediump float vrai = (1.0 - v_uv.z) * step(v_c.g, 0.01);
	ALPHA = mix(mix(clamp(forme / net + 0.5, 0.0, 1.0), clamp(poil + 0.5, 0.0, 1.0) * step(0.0, reste), vrai), 1.0 - smoothstep(0.35, 1.0, a) * 0.8, v_uv.z) * smoothstep(0.0, 0.10, a) * v_c.z;
	ALPHA_SCISSOR_THRESHOLD = 0.10;
	f_piece = vec3(0.0);
	f_n = vec3(0.0);
	f_vu = vec3(0.0);
	f_valeur = 0.0;
	if (ALPHA > 0.099) { // entre les poils, rien à éclairer
		mediump vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
		mediump vec3 n = normalize(v_n);
		if (dot(n, v) < 0.0) n = normalize(n - v * dot(n, v) * 1.2);
		n = normalize(n + v_cote * ((v_uv.x - 0.5) * 0.45 + (v_c.r - 0.5) * 0.5));
		f_n = n;
		f_valeur = mix(0.30, clamp(mix(v_c.r, hasard, vrai) * 0.8 + 0.25 * a, 0.0, 1.0), length(v_cote));
		mediump float o = mix(0.30, 1.0, v_c.w) * v_vitres.w;
		mediump vec3 vitres = v_vitres.rgb;
#ifdef COULEURS
		o = mix(o, sqrt(o), blancheur(v_ph.rgb));
		f_piece = poil_colore(n, v, normalize(v_sens), f_valeur, v_ph.rgb, vitres);
		f_piece = mix(f_piece, clarte(n) * mix(vec3(0.10, 0.085, 0.078), vec3(0.40, 0.37, 0.34), a) * (0.7 + 0.6 * v_c.r), min(v_c.g * 2.0, 1.0)) * o;
#else
		f_piece = poil_dans_la_piece(n, v, normalize(v_sens), f_valeur, TEINTE, 0.0, vitres);
		// les poils clairs de l'oreille et du menton : gris, un peu translucides
		f_piece = mix(f_piece, clarte(n) * mix(vec3(0.016, 0.0125, 0.012), vec3(0.026, 0.024, 0.023), a) * (0.7 + 0.6 * v_c.r), min(v_c.g * 2.0, 1.0)) * o;
#endif
		f_vu = avant_ecran(f_piece);
	}
	ALBEDO = vec3(1.0);
	EMISSION = f_vu;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		if (ATTENUATION * v_jour.x > 0.0 && (v_c.g > 0.0 || dot(f_n, vers_soleil) > -0.06)) {
			mediump vec3 v = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
			mediump vec3 l = vers_soleil;
#ifdef COULEURS
			mediump vec3 c = poil_colore_au_soleil(f_n, v, l, normalize(v_sens), f_valeur, v_ph.rgb, 0.24);
#else
			mediump vec3 c = poil_au_soleil(f_n, v, l, normalize(v_sens), f_valeur, TEINTE, 0.0, 0.24);
			c /= 1.0 + dot(c, vec3(0.3, 0.5, 0.2)) * 1.6; // une pointe au soleil brille, elle ne devient pas blanche
#endif
			c += SOLEIL_DIRECT * 0.004 * v_c.g;
			c *= ATTENUATION * v_jour.x * v_vitres.w * mix(0.12, 1.0, smoothstep(0.55, 0.95, v_c.w)) * mix(0.40, 1.0, length(v_cote));
			DIFFUSE_LIGHT += max(avant_ecran(f_piece + c) - f_vu, vec3(0.0));
		}
	}
}
