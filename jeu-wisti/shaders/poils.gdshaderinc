// Les mèches du contour : elles dépassent là où le corps tourne, sous la même vraie lumière que le reste (chat_peint.gdshaderinc).
// TANGENT = sens du poil, NORMAL = peau, UV = (case + travers, avancée), UV2 = place sur la peau,
// COLOR = (hasard de la mèche, V, largeur / 3 mm, creux du corps), V < 0.5 : blancheur ; V > 0.5 : flanc soulevé par le souffle.
// UV.x = case + 8 × (de combien la mèche se dresse, sur 15) ; + 128 : un poil de la crête, caché tant qu'elle est couchée (COLOR.a = longueur / 3 cm).
render_mode cull_disabled, shadows_disabled, alpha_to_coverage, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"

uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0);
uniform vec3 sens_caresse = vec3(0.0);
uniform float finesse = 1.0; // largeur des mèches
#ifdef COULEURS
uniform vec3 duvet_teinte = vec3(1.0); // celui des oreilles, chez les chats du refuge
#endif
uniform float densite = 1.0; // de loin, il ne reste qu'une mèche sur quatre, plus large : à l'écran, la même fourrure (Robe.recule)
uniform float souffle = 0.0;
uniform float crete = 0.0; // 1 : tout ému, le poil du dos et de la queue se dresse
uniform vec3 ballant = vec3(0.0);
#ifdef COULEURS
uniform sampler2D robe_couleur : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
#else
uniform sampler2D peau_photo : filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform float photo = 0.0;
#endif

varying mediump vec4 v_c; // hasard, blancheur, finesse à l'écran, sens : de combien elle est au bord du corps
varying mediump vec3 v_uv; // travers, avancée, un poil seul
// Une mèche fait un ou deux points de large : sa lumière se calcule une fois pour toutes à ses coins.
varying mediump vec3 v_piece; // ce que la pièce lui donne, pour un poil du milieu
varying mediump vec3 v_or; // et le soleil
varying mediump vec3 v_clair; // ce que diffuse un poil clair de l'oreille ou du menton, à sa pointe
varying mediump vec3 f_piece;
varying mediump vec3 f_vu;
varying mediump float f_valeur;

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
		v_c = vec4(0.0);
		v_uv = vec3(0.0);
		v_piece = vec3(0.0);
		v_or = vec3(0.0);
		v_clair = vec3(0.0);
		v_sr = vec4(0.0);
		v_sv = vec4(0.0);
		v_sb = vec4(0.0);
		v_jour = vec4(0.0);
		v_cache = vec4(0.0);
	} else {
		vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz) / taille);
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
		// chacune a son rang, tiré de son hasard (essais/fait_paliers.gd) : celles qui s'en vont s'amincissent d'abord, rien ne saute
		float rang = fract(floor(COLOR.r * 255.0 + 0.5) / 255.0 * 7.13) * (1.0 - blanc) * (1.0 - epi);
		l *= clamp((densite * 1.1 - rang) * 14.0, 0.0, 1.0) * mix(inversesqrt(densite), 1.0, max(blanc, epi));
#ifdef COULEURS
		vec4 ph = vec4(textureLod(robe_couleur, UV2, 1.0).rgb, 0.0); // la couleur qu'il a à son pied
#else
		vec4 ph = textureLod(peau_photo, UV2, 1.0) * vec4(1.0, 1.0, 1.0, photo);
#endif
		// chaque mèche est faite de poils fins (voir fragment)
		float mini = px * mix(1.6, 1.2, max(seul, blanc));
		float fine = clamp(l / mini, 0.0, 1.0);
		fine *= mix(1.0, smoothstep(0.20, 0.55, fine), seul); // de loin, un poil seul s'efface au lieu de scintiller
		float u = fract(UV.x);
		// de face, on laisse voir la peinture du dessous ; la mèche ne sort que là où le corps tourne
		float face = dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
		float sort = (1.0 - smoothstep(0.10, 0.45, face)) * smoothstep(-0.75, -0.45, face);
		sort = COLOR.g > 0.01 && COLOR.g < 0.5 ? 1.0 : sort; // les poils clairs de l'oreille et du menton restent
		sort *= COLOR.g > 0.01 ? 1.0 : 1.0 - seul; // un poil isolé ferait une rayure dans le dessin
		sort = mix(sort, max(sort, 1.0 - smoothstep(0.50, 0.80, face)) * smoothstep(0.05, 0.45, dresse), epi);
		fine *= sort * (1.0 - blanc * ph.a); // le duvet des oreilles est déjà sur ses photos
		VERTEX += c * (u - 0.5) * max(l, mini) * step(0.02, sort);
		mediump vec3 t = normalize((MODEL_MATRIX * vec4(couche(NORMAL, TANGENT, (ph.g - 0.5) * PI * ph.a, mix(COUCHE + (COLOR.r - 0.5) * 0.6, (ph.r - 0.5) * PI, ph.a)), 0.0)).xyz);
		// au bord du corps (1) ou couchée sur lui (presque 0) : là, elle prend la lumière de la robe,
		// sinon quelques brins trop clairs feraient de la neige sur son dos
		float bord = mix(1.0, 0.12, smoothstep(0.06, 0.26, face) * (1.0 - blanc) * (1.0 - epi * dresse));
		v_c = vec4(COLOR.r, COLOR.g < 0.5 ? COLOR.g / 0.45 : 0.0, fine, bord);
		v_uv = vec3(u, a, seul);
		float creuse = mix(0.30, 1.0, smoothstep(0.20, 0.90, max(COLOR.a, epi))) * mix(0.10, 1.0, smoothstep(0.02, 0.40, max(COLOR.a, epi))) * sous_la_tete(monde) * entre_cuisses(monde) * sous_la_queue(monde) * pres_du_sol(monde, MODEL_MATRIX[3].y);
		mediump vec3 v = normalize(CAMERA_POSITION_WORLD - monde);
		mediump vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec4 l_r, l_v, l_b;
		float ici = lit_la_lumiere(monde, l_r, l_v, l_b);
		vec2 vu;
		v_cache = ce_que_cache(monde, n, ici, vu);
		v_jour = vec4(soleil_ici(monde, TIME), vu, ici);
		v_sr = l_r;
		v_sv = l_v;
		v_sb = l_b;
		if (dot(n, v) < 0.0) n = normalize(n - v * dot(n, v) * 1.2);
		n = normalize(n + (MODEL_MATRIX * vec4(c, 0.0)).xyz * bord * ((u - 0.5) * 0.45 + (COLOR.r - 0.5) * 0.5));
		mediump vec3 vitres = reflet_sources(monde, t, n, v, 0.24, vu);
		mediump float o = mix(0.30, 1.0, creuse);
#ifdef COULEURS
		o = mix(o, sqrt(o), blancheur(ph.rgb));
		v_piece = poil_colore(n, v, t, 0.5, ph.rgb, vitres) * o * noir;
		v_clair = clarte(n) * min(mix(vec3(0.10, 0.085, 0.078), vec3(0.40, 0.37, 0.34), a) * duvet_teinte, 0.72) * (0.7 + 0.6 * COLOR.r) * o * noir;
		mediump vec3 or = poil_colore_au_soleil(n, v, vers_soleil, t, 0.5, ph.rgb, 0.24);
#else
		v_piece = poil_dans_la_piece(n, v, t, 0.5, TEINTE, vitres) * o * noir;
		v_clair = clarte(n) * mix(vec3(0.016, 0.0125, 0.012), vec3(0.026, 0.024, 0.023), a) * (0.7 + 0.6 * COLOR.r) * o * noir;
		mediump vec3 or = poil_au_soleil(n, v, vers_soleil, t, 0.5, TEINTE, 0.24);
		or /= 1.0 + dot(or, vec3(0.3, 0.5, 0.2)) * 1.6; // une pointe au soleil brille, elle ne devient pas blanche
#endif
		or *= smoothstep(-0.10, 0.0, dot(n, vers_soleil));
		v_or = (or + SOLEIL_DIRECT * 0.004 * v_c.g) * v_jour.x * noir * mix(0.12, 1.0, smoothstep(0.55, 0.95, creuse)) * mix(0.40, 1.0, bord);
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
	float fil = (v_uv.x + 0.35 * a * (v_c.r - 0.5)) * 8.0 * inversesqrt(densite); // plus large, elle en a davantage
	mediump float hasard = textureLod(coup, vec2(floor(fil) * 0.137, v_c.r * 3.71), 0.0).b;
	float reste = 1.0 - a / (0.30 + 0.62 * hasard);
	float poil = (0.62 * sqrt(max(reste, 0.0)) - abs(fract(fil) - 0.5) * 2.0) / max(2.0 * fwidth(fil), 0.05);
	mediump float vrai = (1.0 - v_uv.z) * step(v_c.g, 0.01);
	ALPHA = mix(mix(clamp(forme / net + 0.5, 0.0, 1.0), clamp(poil + 0.5, 0.0, 1.0) * step(0.0, reste), vrai), 1.0 - smoothstep(0.35, 1.0, a) * 0.8, v_uv.z) * smoothstep(0.0, 0.10, a) * v_c.z;
	ALPHA_SCISSOR_THRESHOLD = 0.10;
	// un poil enfoui voit moins de lumière que celui du dessus
	f_valeur = mix(0.30, clamp(mix(v_c.r, hasard, vrai) * 0.8 + 0.25 * a, 0.0, 1.0), v_c.w) - 0.5;
	f_piece = mix(v_piece * exp(f_valeur * 1.6), v_clair, min(v_c.g * 2.0, 1.0));
	f_vu = avant_ecran(f_piece);
	ALBEDO = vec3(1.0);
	EMISSION = f_vu;
	if (air_du_temps.x > 0.0 && max(plein_air, dehors) > 0.5) EMISSION = mix(EMISSION, air_dehors.rgb, voile_d_air(-VERTEX.z) * 0.42);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += max(avant_ecran(f_piece + v_or * (exp(f_valeur * 2.4) * ATTENUATION)) - f_vu, vec3(0.0));
}
