// Les couleurs et les directions se calculent en demi-précision (mediump) : deux fois plus vite sur un téléphone, et bien assez fin
// pour elles. Les places dans la pièce, elles, gardent toute leur précision.
// Wisti est noir : on ne voit de lui que la lumière que son poil renvoie. Elle est calculée ici, rien n'est peint d'avance.
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"

// La lumière qui arrive de partout, rebonds compris, là où il se trouve : dans la pièce, les sondes que le téléphone vient de lancer
// (rayons/lecture.gdshaderinc) ; dehors, celles du quartier, lancées dans Blender.
global uniform sampler3D sondes_r : filter_linear, repeat_disable;
global uniform sampler3D sondes_v : filter_linear, repeat_disable;
global uniform sampler3D sondes_b : filter_linear, repeat_disable;
varying mediump vec4 v_sr; // pente selon x, y, z, puis moyenne, rebonds compris (remplis par vertex())
varying mediump vec4 v_sv;
varying mediump vec4 v_sb;
varying mediump vec4 v_jour; // part du soleil, puis des deux lumières de la pièce, qui arrive jusqu'ici ; w : le jour qu'il y fait
// Rend le jour qu'il fait en ce point ; r, v et b, la lumière selon la direction, telle que clarte() la lit.
float lit_la_lumiere(vec3 p, out vec4 r, out vec4 v, out vec4 b) {
	if (dehors > 0.5) {
		vec3 q = (vec3((p.x + 20.0) / 0.8, (p.z + 16.0) / 0.8, 1.56 * log((max(p.y, 0.0) + 0.10) / 0.14)) + 0.5) / vec3(51.0, 41.0, 4.0);
		r = textureLod(sondes_r, q, 0.0);
		v = textureLod(sondes_v, q, 0.0);
		b = textureLod(sondes_b, q, 0.0);
	} else lit_sondes(p, r, v, b);
	float ici = dot(vec3(r.w, v.w, b.w), vec3(0.3, 0.5, 0.2));
	float aide = 2.5 - 1.5 * smoothstep(0.05, 0.42, ici); // un peintre éclaircit toujours un peu son sujet dans un coin sombre
	r *= REBONDS.r * aide;
	v *= REBONDS.g * aide;
	b *= REBONDS.b * aide;
	return ici;
}
mediump vec3 clarte(mediump vec3 n) {
	return max(vec3(dot(v_sr.xyz, n) + v_sr.w, dot(v_sv.xyz, n) + v_sv.w, dot(v_sb.xyz, n) + v_sb.w), vec3(0.06));
}

uniform float soleil_tete = 0.0; // sa tête est-elle dans le rayon ? (lumieres.gd)

// La courbe de l'écran (AgX, réglages de lumieres.gd) avale les gris sombres et force les couleurs : on la prend à l'envers,
// pour que chaque nuance de la photo ressorte telle quelle. Mesuré par essais/rampe.gd, à 5 % près.
global uniform float robe_au_noir; // moins de 1 : l'œil s'est ouvert dans la nuit, et la robe doit rester ce qu'elle est
mediump vec3 avant_ecran(mediump vec3 c) {
	mediump float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = max(mix(vec3(l), c, 0.83), vec3(0.0));
	mediump vec3 t = log(max(c, vec3(0.0003)));
	return robe_au_noir * exp(((0.02346 * t + 0.28660) * t + 1.73913) * t + 0.49241);
}

// ---- La vraie lumière sur un poil ----
// Rien n'est peint : la robe ne donne que la forme du poil (sa pente, son sens, dessus ou dessous ses voisins). Un poil noir est un fil lisse :
// il n'éclaire presque pas par lui-même, il renvoie la lumière qui l'atteint dans un cône autour de son axe (modèle de Marschner,
// premier reflet). Tout ce qui brille vient donc d'une source de la pièce, et glisse sur lui dès qu'il bouge ou que l'on tourne autour.
const vec3 NOIR = vec3(0.0034, 0.0031, 0.0029); // ce que le poil diffuse lui-même
const float GAIN_PIECE = 0.70; // les poils voisins se font de l'ombre
global uniform vec3 ciel_vu; // le ciel vu par les vitres : (6.6, 7.0, 7.4) en fin d'après-midi
global uniform vec4 lampe; // ce que le lampadaire envoie vers lui (rvb) ; w : 1 quand c'est lui qui éclaire la pièce
global uniform vec3 lampe_ou; // où elle est : le lampadaire du salon, ou dehors le réverbère le plus proche
#define SOLEIL_DIRECT (or_soleil * 8.985) // ce que le soleil envoie, face à lui

// Part de la lumière venue de l que des poils de sens t, plantés dans une peau de normale n, renvoient vers v. b : largeur du reflet
// (poils plus ou moins bien rangés).
mediump float reflet_poil(mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump float b) {
	mediump float tv = dot(t, v);
	mediump float tl = dot(t, l);
	mediump float vl = dot(v, l);
	mediump float s = (tl + tv) / b;
	mediump float large = exp(-0.0555556 * s * s);
	mediump float fin = large * large;
	fin *= fin;
	fin *= fin * large; // exp(-0.5 s²)
	mediump float cone = (0.86 * fin + 0.14 * large) / (b * 2.9); // quelques poils partent toujours de travers : le reflet s'éteint en douceur
	mediump float tour = sqrt(clamp(0.5 + 0.5 * (vl - tv * tl) * inversesqrt(max((1.0 - tv * tv) * (1.0 - tl * tl), 1e-3)), 0.0, 1.0)) * 0.25;
	mediump float k = 1.0 - sqrt(clamp(0.5 + 0.5 * vl, 0.0, 1.0));
	mediump float k2 = k * k;
	mediump float fresnel = 0.046 + 0.954 * k2 * k2 * k; // à contre-jour, il renvoie presque tout : le liseré
	return (0.06 + tour) * cone * fresnel * smoothstep(-0.22, 0.60, dot(n, l));
}

// Les deux lumières les plus fortes, à leur vraie place et à leur vraie taille : deux vitres, une vitre et la lampe, ou le grand ciel
// (scripts/sources.gd). a : son milieu, et sa demi-largeur si elle est ronde ; b : sa demi-largeur (x, z), sa demi-hauteur, 1 si elle
// rayonne de partout (au carré de sa distance, pour le ciel) ; c : ce qu'elle envoie, et sa hauteur vitrée.
global uniform vec4 source_1a;
global uniform vec4 source_1b;
global uniform vec4 source_1c;
global uniform vec4 source_2a;
global uniform vec4 source_2b;
global uniform vec4 source_2c;
// Son propre corps lui cache parfois la fenêtre : tête, cou, poitrine, ventre, bassin (centre monde, rayon).
uniform vec4 corps[5];
uniform int corps_combien = 5; // un nombre que l'ombreur découvre en route : il fait vraiment cinq tours, au lieu de tout tenir à la fois en mémoire
varying mediump vec4 v_cache; // vers où (monde) il ne voit que lui-même, et de combien : son poitrail au-dessus de ses avant-bras, son ventre au-dessus de ses pieds
// Rend v_cache ; vu : ce que son corps laisse passer des deux lumières ; ici : le jour qu'il y fait.
vec4 ce_que_cache(vec3 p, vec3 n, float ici, out vec2 vu) {
	vec3 l1 = normalize(source_1a.xyz - p);
	vec3 l2 = normalize(source_2a.xyz - p);
	vec3 vers = n * 0.001;
	float combien = 0.0;
	vu = vec2(1.0);
	for (int i = 0; i < corps_combien; i++) {
		vec4 c = corps[i];
		vec3 d = c.xyz - p;
		float dd = dot(d, d);
		vec2 b = vec2(dot(d, l1), dot(d, l2));
		vu *= 1.0 - smoothstep(vec2(c.w * 1.15), vec2(c.w * 0.55), sqrt(max(dd - b * b, 0.0))) * smoothstep(vec2(0.0), vec2(c.w * 0.7), b);
		float k = inversesqrt(max(dd, 1e-6));
		float r = c.w * 1.3;
		float w = min(r * r * k * k, 1.0) * smoothstep(r * 0.75, r * 1.05, dd * k) * smoothstep(-0.05, 0.55, dot(n, d) * k);
		vers += d * k * w;
		combien = max(combien, w);
	}
	vu *= mix(vec2(1.0), vec2(smoothstep(0.04, 0.42, ici)), step(vec2(10.0), vec2(source_1b.w, source_2b.w))); // sous un arbre, on voit moins de ciel
	return vec4(normalize(vers), clamp(combien * 2.2, 0.0, 1.0) * 0.92);
}
mediump float cache(mediump vec3 l) { return 1.0 - v_cache.w * smoothstep(-0.25, 0.65, dot(l, v_cache.xyz)); }
// Ce que le poil renvoie de ces deux lumières, calculées ensemble. Une vitre n'est pas un point : vue de près, elle étale le reflet le long
// du poil, d'autant qu'elle est grande dans ce sens-là.
mediump vec3 reflet_sources(vec3 p, mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump float b, mediump vec2 vu) {
	vec3 d1 = source_1a.xyz - p;
	vec3 d2 = source_2a.xyz - p;
	vec2 k = inversesqrt(vec2(dot(d1, d1), dot(d2, d2)));
	mediump vec3 l1 = d1 * k.x;
	mediump vec3 l2 = d2 * k.y;
	mediump float tv = dot(t, v);
	mediump vec2 tl = vec2(dot(t, l1), dot(t, l2));
	mediump vec2 vl = vec2(dot(v, l1), dot(v, l2));
	mediump vec2 nl = vec2(dot(n, l1), dot(n, l2));
	mediump vec2 rond = vec2(source_1a.w, source_2a.w) * k;
	mediump vec2 e = vec2(t.x * source_1b.x + t.z * source_1b.y, t.x * source_2b.x + t.z * source_2b.y) * k;
	mediump vec2 h = vec2(source_1b.z, source_2b.z) * k * t.y;
	mediump vec2 un_sur_b = inversesqrt(b * b + 0.33 * (rond * rond + e * e + h * h));
	mediump vec2 s = (tl + tv) * un_sur_b;
	mediump vec2 large = exp(-0.0555556 * s * s);
	mediump vec2 fin = large * large;
	fin *= fin;
	fin *= fin * large;
	mediump vec2 cone = (0.297 * fin + 0.0483 * large) * un_sur_b;
	mediump vec2 tour = sqrt(clamp(0.5 + 0.5 * (vl - tv * tl) * inversesqrt(max((1.0 - tv * tv) * (1.0 - tl * tl), vec2(1e-3))), 0.0, 1.0)) * 0.25;
	mediump vec2 f = 1.0 - sqrt(clamp(0.5 + 0.5 * vl, 0.0, 1.0));
	mediump vec2 f2 = f * f;
	mediump vec2 c = 1.0 - v_cache.w * smoothstep(-0.25, 0.65, vec2(dot(l1, v_cache.xyz), dot(l2, v_cache.xyz)));
	mediump vec2 force = k * k * (abs(vec2(l1.x * source_1b.y + l1.z * source_1b.x, l2.x * source_2b.y + l2.z * source_2b.x)) * vec2(source_1c.w, source_2c.w) + vec2(source_1b.w, source_2b.w));
	mediump vec2 r = (0.06 + tour) * cone * (0.046 + 0.954 * f2 * f2 * f) * smoothstep(-0.22, 0.60, nl) * vu * c * force;
	return source_1c.rgb * r.x + source_2c.rgb * r.y;
}
// Les murs, le plafond, le tapis au soleil, la lampe : la pièce entière vue par ce poil (sans ses vitres, qui sont comptées à part).
// Un poil renvoie un cône : on suit trois de ses rayons.
uniform vec3 teinte_autour = vec3(1.0); // dehors, l'heure qu'il est
uniform float adapte = 1.0; // la nuit, celui qui regarde s'habitue au peu de lumière : plus de 1
// Tout contre une lampe, l'œil n'a plus besoin de s'habituer.
mediump float voit_dans_le_noir() { return 1.0 + (adapte - 1.0) * (1.0 - smoothstep(0.08, 0.40, v_jour.w)); }
uniform sampler2D murs : filter_linear, repeat_disable; // dehors, le quartier, plié de la même façon (Robe.reflete)
// La pièce sans ses vitres, floue, dans la direction d : pliée sur un octaèdre, elle se lit sans calcul d'angle.
mediump vec3 mur(mediump vec3 d) {
	vec2 q = COIN_MURS + plie(d) * MURS_VUS;
	return dehors > 0.5 ? textureLod(murs, (q - COIN_MURS + 1.0) / (MURS_VUS + 2.0), 0.0).rgb * teinte_autour : textureLod(clarte_ici, q / ATLAS, 0.0).rgb;
}
mediump vec3 reflet_piece(mediump vec3 t, mediump vec3 n, mediump vec3 v) {
	// trois rayons du cône, à -1,35, 0 et 1,35 radian : leurs angles avec v, n et le reste se calculent ensemble
	const mediump vec3 COS = vec3(0.219, 1.0, 0.219);
	const mediump vec3 SIN = vec3(-0.9757, 0.0, 0.9757);
	mediump float tv = dot(t, v);
	mediump float tl = clamp(-tv, -0.97, 0.97);
	mediump float r = sqrt(1.0 - tl * tl);
	mediump vec3 a = v - t * tv + n * 0.02;
	mediump float la = inversesqrt(max(dot(a, a), 1e-4));
	a *= la * r;
	mediump vec3 b = cross(t, a);
	mediump vec3 c = t * tl;
	mediump vec3 vl = tl * tv + dot(a, v) * COS;
	mediump vec3 k = 1.0 - sqrt(clamp(0.5 + 0.5 * vl, 0.0, 1.0));
	mediump vec3 k2 = k * k;
	mediump vec3 nl = dot(n, c) + dot(n, a) * COS + dot(n, b) * SIN;
	mediump vec3 cl = dot(v_cache.xyz, c) + dot(v_cache.xyz, a) * COS + dot(v_cache.xyz, b) * SIN;
	mediump vec3 haut = c.y + a.y * COS + b.y * SIN;
	mediump vec3 w = (0.046 + 0.954 * k2 * k2 * k) * vec3(0.455, 0.51, 0.455) * smoothstep(-0.30, 0.75, nl) * (1.0 - v_cache.w * smoothstep(-0.25, 0.65, cl))
			* (0.34 + 0.66 * smoothstep(-0.85, 0.10, haut)); // vers le bas, son propre corps lui cache le tapis
	mediump vec3 somme = mur(c + a * COS.x + b * SIN.x) * w.x + mur(c + a) * w.y + mur(c + a * COS.z + b * SIN.z) * w.z;
	// dans un coin, la pièce entière est plus sombre qu'en son milieu
	mediump float ici = v_jour.w;
	mediump float aide = 2.5 - 1.5 * smoothstep(0.05, 0.42, ici);
	somme *= REBONDS;
	somme = mix(vec3(dot(somme, vec3(0.3, 0.5, 0.2))), somme, 0.30); // l'œil s'habitue à la couleur d'une pièce : un chat noir y reste noir
	return somme * (aide * clamp(ici * 2.5, 0.15, 2.0) * GAIN_PIECE * mix(0.45, 1.0, r * r)); // un poil vu par la pointe laisse voir le fond sombre de la robe
}
// Dehors, l'œil se règle sur le grand jour : un chat noir y reste noir.
mediump float grand_jour(mediump float k) { return mix(1.0, k, max(dehors, plein_air)); }
// h : place du poil dans la mèche (0 au fond, 1 dessus) ; teinte : couleur du poil (1 = noir neutre) ; vitres : reflet_sources()
mediump vec3 poil_dans_la_piece(mediump vec3 n, mediump vec3 v, mediump vec3 t, mediump float h, mediump vec3 teinte, mediump vec3 vitres) {
	mediump float dessus = exp((h - 0.5) * 1.25); // un poil enfoui voit moins de lumière que celui du dessus
	mediump vec3 c = (NOIR * teinte * clarte(n) * cache(n) + (reflet_piece(t, n, v) + vitres * dessus) * mix(vec3(1.0), teinte, 0.45)) * dessus * grand_jour(0.50) * voit_dans_le_noir();
	// sous une lampe toute proche, le reflet s'arrondit au lieu de percer
	return c / (1.0 + 5.0 * lampe.w * (1.0 - max(dehors, plein_air)) * dot(c, vec3(0.3, 0.5, 0.2)));
}
mediump vec3 poil_au_soleil(mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump vec3 t, mediump float h, mediump vec3 teinte, mediump float b) {
	mediump float dessus = exp((h - 0.5) * 2.4) * smoothstep(-0.05, 0.90, dot(n, l)); // un soleil rasant ne touche que quelques pointes
	mediump vec3 c = SOLEIL_DIRECT * (NOIR / PI * teinte * clamp(dot(n, l), 0.0, 1.0) + reflet_poil(t, n, v, l, b) * mix(vec3(1.0), teinte, 0.45)) * dessus * grand_jour(0.72);
	// le soleil dans le dos de celui qui regarde : l'œil se règle sur lui, et un chat noir y reste noir
	mediump float d = smoothstep(-0.75, 0.25, dot(l, v));
	return c * (1.0 - 0.4 * d) / (1.0 + dot(c, vec3(0.3, 0.5, 0.2)) * 7.0 * d);
}
#ifdef COULEURS
// Un poil blanc n'a presque pas de couleur à lui : la lumière y entre, passe de poil en poil et ressort de partout, douce et sans reflet net.
// Un poil noir de la même robe fait comme ceux de Wisti. robe : ce que le poil diffuse, relevé sur ses photos.
const vec3 BRUN = vec3(1.45, 1.05, 0.80); // son noir tire un peu sur le brun, au soleil
mediump float blancheur(mediump vec3 robe) { return smoothstep(0.015, 0.30, dot(robe, vec3(0.3, 0.5, 0.2))); }
mediump vec3 poil_colore(mediump vec3 n, mediump vec3 v, mediump vec3 t, mediump float h, mediump vec3 robe, mediump vec3 vitres) {
	mediump float w = blancheur(robe);
	mediump float dessus = exp((h - 0.5) * mix(1.25, 0.42, w));
	mediump vec3 eclat = (reflet_piece(t, n, v) + vitres * dessus) * dessus * mix(vec3(0.76, 0.72, 0.66), vec3(0.45), w); // contre du blanc, son noir paraît plus noir
	eclat /= 1.0 + 5.0 * lampe.w * (1.0 - max(dehors, plein_air)) * dot(eclat, vec3(0.3, 0.5, 0.2));
	mediump vec3 k = clarte(n);
	k = mix(k, dot(k, vec3(0.3, 0.5, 0.2)) * vec3(1.03, 1.0, 0.95), 0.86 * w); // l'œil s'habitue à l'orangé des lampes : un poil blanc y reste blanc
	mediump vec3 fond = (NOIR * BRUN + robe) * k * cache(n) * dessus;
	return (eclat + fond) * grand_jour(mix(0.50, 0.92, w)) * mix(voit_dans_le_noir(), 1.0, w);
}
mediump vec3 poil_colore_au_soleil(mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump vec3 t, mediump float h, mediump vec3 robe, mediump float b) {
	mediump float w = blancheur(robe);
	mediump float nl = dot(n, l);
	mediump float dessus = exp((h - 0.5) * mix(2.4, 0.8, w)) * mix(smoothstep(-0.05, 0.90, nl), 1.0, w);
	mediump vec3 c = SOLEIL_DIRECT * ((NOIR * BRUN + robe) / PI * clamp(mix(nl, (nl + 0.25) / 1.25, w), 0.0, 1.0) + reflet_poil(t, n, v, l, b) * mix(vec3(1.08, 1.0, 0.88), vec3(0.45), w)) * dessus * grand_jour(mix(0.72, 0.95, w));
	mediump float d = smoothstep(-0.75, 0.25, dot(l, v)) * (1.0 - w);
	return c * (1.0 - 0.4 * d) / (1.0 + dot(c, vec3(0.3, 0.5, 0.2)) * 7.0 * d);
}
#endif
const vec3 TEINTE = vec3(1.0, 1.0, 0.99); // noir
// Un poil n'est pas collé à la peau. pente : il se couche (moins) ou se redresse (plus) ; tour : il part de côté (radians).
// Sur sa tête, chaque mèche a la sienne, relevée sur ses photos (atelier/photos/8_robe.py) : c'est elle qui accroche la lumière, ou non.
const float COUCHE = -0.314;
mediump vec3 couche(mediump vec3 n, mediump vec3 t, float tour, float pente) {
	mediump vec3 u = t * cos(tour) + cross(n, t) * sin(tour);
	return u * cos(pente) + n * sin(pente);
}

// Sa tête fait de l'ombre à son cou et à son poitrail (centre monde, w = rayon).
uniform vec4 tete_monde = vec4(0.0, -9.0, 0.0, 0.05);
float sous_la_tete(vec3 monde) {
	vec3 d = tete_monde.xyz - monde;
	float l = length(d) + 0.0001;
	float q = tete_monde.w / l;
	float loin = smoothstep(0.066, 0.084, l); // l'ombre tombe sur le cou, pas sur la mâchoire elle-même
	return 1.0 - clamp(d.y / l * 1.25, 0.0, 1.0) * clamp(q * q, 0.0, 1.0) * mix(0.25, 0.75, loin);
}

// Entre ses cuisses, quand il est assis, la lumière n'entre pas (axe genoux -> talons, monde ; w = force).
uniform vec4 creux_haut = vec4(0.0, -9.0, 0.0, 0.0);
uniform vec3 creux_bas = vec3(0.0, -9.0, 0.0);
uniform float taille = 1.0; // la sienne : un chaton est plus petit, et tout ce qui se mesure autour de lui aussi
float entre_cuisses(vec3 monde) {
	vec3 d = creux_bas - creux_haut.xyz;
	float t = clamp(dot(monde - creux_haut.xyz, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
	float e = distance(monde, creux_haut.xyz + d * t) / taille;
	return 1.0 - creux_haut.w * 0.90 * (1.0 - smoothstep(0.034, 0.066, e));
}

// Sous la base de la queue, le pli reste dans l'ombre même quand la queue part sur le côté.
uniform vec3 queue_monde = vec3(0.0, -9.0, 0.0);
float sous_la_queue(vec3 monde) {
	return mix(0.30, 1.0, smoothstep(0.012, 0.036, distance(monde, queue_monde) / taille));
}
// Près du sol, son corps se cache à lui-même la lumière de la pièce.
float pres_du_sol(vec3 monde, float sol) { return mix(0.55, 1.0, smoothstep(0.0, 0.10, (monde.y - sol) / taille)); }
