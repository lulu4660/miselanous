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
varying vec4 v_sr; // pente selon x, y, z, puis moyenne (remplis par vertex())
varying vec4 v_sv;
varying vec4 v_sb;
varying vec3 v_jour; // part du soleil, et de ses deux plus grandes vitres, qui arrive jusqu'ici
void lit_la_lumiere(vec3 p, out vec4 r, out vec4 v, out vec4 b) {
	if (dehors > 0.5) {
		vec3 q = (vec3((p.x + 20.0) / 0.8, (p.z + 16.0) / 0.8, 1.56 * log((max(p.y, 0.0) + 0.10) / 0.14)) + 0.5) / vec3(51.0, 41.0, 4.0);
		r = textureLod(sondes_r, q, 0.0);
		v = textureLod(sondes_v, q, 0.0);
		b = textureLod(sondes_b, q, 0.0);
	} else lit_sondes(p, r, v, b);
}
mediump float jour_ici() {
	mediump vec3 c = vec3(v_sr.w, v_sv.w, v_sb.w);
	return dot(c, vec3(0.3, 0.5, 0.2));
}
mediump vec3 clarte(mediump vec3 n) {
	// un peintre éclaircit toujours un peu son sujet dans un coin sombre
	mediump float aide = 2.5 - 1.5 * smoothstep(0.05, 0.42, jour_ici());
	mediump vec4 r = v_sr;
	mediump vec4 g = v_sv;
	mediump vec4 b = v_sb;
	return max(vec3(dot(r.xyz, n) + r.w, dot(g.xyz, n) + g.w, dot(b.xyz, n) + b.w), vec3(0.03)) * REBONDS * aide;
}

uniform float soleil_tete = 0.0; // sa tête est-elle dans le rayon ? (lumieres.gd)

// La courbe de l'écran (AgX, réglages de lumieres.gd) avale les gris sombres et force les couleurs : on la prend à l'envers,
// pour que chaque nuance de la photo ressorte telle quelle. Mesuré sur une rampe de gris, à 5 % près.
mediump vec3 avant_ecran(mediump vec3 c) {
	mediump float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = max(mix(vec3(l), c, 0.78), vec3(0.0));
	mediump vec3 t = log(max(c, vec3(0.0003)));
	return exp(((0.00522 * t + 0.09789) * t + 1.24701) * t + 0.03228);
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

// Part de la lumière venue de l que des poils de sens t, plantés dans une peau de normale n, renvoient vers v.
// ecart : les écailles du poil décalent le reflet vers la racine ; b : largeur du reflet (poils plus ou moins bien rangés).
// tv, tl, vl, nl : produits des mêmes vecteurs, tous de longueur 1.
mediump float eclat_poil(mediump float tv, mediump float tl, mediump float vl, mediump float nl, mediump float ecart, mediump float b) {
	mediump float s = (tl + tv - ecart) / b;
	mediump float large = exp(-0.0555556 * s * s);
	mediump float fin = large * large;
	fin *= fin;
	fin *= fin * large; // exp(-0.5 s²)
	mediump float cone = (0.86 * fin + 0.14 * large) / (b * 2.9); // quelques poils partent toujours de travers : le reflet s'éteint en douceur
	mediump float tour = sqrt(clamp(0.5 + 0.5 * (vl - tv * tl) * inversesqrt(max((1.0 - tv * tv) * (1.0 - tl * tl), 1e-4)), 0.0, 1.0)) * 0.25;
	mediump float k = 1.0 - sqrt(clamp(0.5 + 0.5 * vl, 0.0, 1.0));
	mediump float k2 = k * k;
	mediump float fresnel = 0.046 + 0.954 * k2 * k2 * k; // à contre-jour, il renvoie presque tout : le liseré
	return (0.06 + tour) * cone * fresnel * smoothstep(-0.22, 0.60, nl);
}
mediump float reflet_poil(mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump float ecart, mediump float b) {
	return eclat_poil(dot(t, v), dot(t, l), dot(v, l), dot(n, l), ecart, b);
}
// Un morceau de vitre, vu de là (d : jusqu'à lui). Reste à multiplier par sa taille et par le recul de la vitre.
mediump float carreau(mediump vec3 d, mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump float tv, mediump float ecart, mediump float b) {
	mediump float k = inversesqrt(dot(d, d));
	return eclat_poil(tv, dot(t, d) * k, dot(v, d) * k, dot(n, d) * k, ecart, b) * k * k * k;
}
// Son propre corps lui cache parfois la fenêtre : tête, cou, poitrine, ventre, bassin (centre monde, rayon).
uniform vec4 corps[5];
float ombre_du_corps(vec3 p, vec3 l) {
	float jour = 1.0;
	for (int i = 0; i < 5; i++) {
		vec3 d = corps[i].xyz - p;
		float r = corps[i].w;
		float b = dot(d, l);
		float h = sqrt(max(dot(d, d) - b * b, 0.0));
		jour *= 1.0 - smoothstep(r * 1.15, r * 0.55, h) * smoothstep(0.0, r * 0.7, b);
	}
	return jour;
}
// Son poitrail au-dessus de ses avant-bras, son ventre au-dessus de ses pieds : de ce côté-là, ils ne voient que du noir.
varying vec4 v_cache; // vers où (monde), et de combien
vec4 cache_ici(vec3 p, vec3 n) {
	vec3 vers = vec3(0.0);
	float combien = 0.0;
	for (int i = 0; i < 5; i++) {
		vec3 d = corps[i].xyz - p;
		float l = max(length(d), 0.001);
		float r = corps[i].w * 1.3;
		float w = min(r * r / (l * l), 1.0) * smoothstep(r * 0.75, r * 1.05, l) * smoothstep(-0.05, 0.55, dot(n, d / l));
		vers += d / l * w;
		combien = max(combien, w);
	}
	return vec4(normalize(vers + n * 0.001), combien);
}
mediump float cache(mediump vec3 l) { return 1.0 - 0.92 * clamp(v_cache.w * 2.2, 0.0, 1.0) * smoothstep(-0.25, 0.65, dot(l, v_cache.xyz)); }
// Les deux plus grandes vitres de la pièce, à leur vraie place et à leur vraie taille : dix morceaux de ciel (mêmes nombres que soleil_1a, soleil_1b).
// vu : ce que son propre corps en laisse voir (vitres_vues, aux points de la maille : cela varie doucement).
global uniform vec4 vitre_1a;
global uniform vec4 vitre_1b;
global uniform vec4 vitre_2a;
global uniform vec4 vitre_2b;
bool en_face(vec4 a) { return a.x < 0.5 || a.x > 2.5; } // au fond ou devant ; sinon, à gauche ou à droite
vec3 milieu_de(vec4 a, vec4 b) {
	float y = (a.z + a.w) * 0.5;
	return en_face(a) ? vec3(a.y, y, b.w) : vec3(b.w, y, a.y);
}
const vec3 COTE_CLAIR = vec3(-0.396, 0.660, -0.638);
vec2 vitres_vues(vec3 p) {
	if (dehors + plein_air > 0.5) return vec2(ombre_du_corps(p, COTE_CLAIR), lampe.w > 0.5 ? ombre_du_corps(p, normalize(lampe_ou - p)) : 1.0);
	float une = vitre_1b.x > 0.0 ? ombre_du_corps(p, normalize(milieu_de(vitre_1a, vitre_1b) - p)) : 0.0;
	if (lampe.w > 0.5) return vec2(une, ombre_du_corps(p, normalize(lampe_ou - p)));
	return vec2(une, vitre_2b.x > 0.0 ? ombre_du_corps(p, normalize(milieu_de(vitre_2a, vitre_2b) - p)) : 0.0);
}
mediump vec3 reflet_vitres(vec3 p, mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump float ecart, mediump float b, mediump vec2 vu) {
	mediump float tv = dot(t, v);
	if (dehors + plein_air > 0.5) { // dehors, le grand ciel : très clair du côté du soleil, bleu ailleurs
		mediump float ouvert = smoothstep(0.04, 0.42, jour_ici());
		mediump vec3 clair = vec3(2.9, 2.6, 2.2) * reflet_poil(t, n, v, COTE_CLAIR, ecart, b * 1.5) * vu.x;
		mediump vec3 bleu = vec3(1.25, 1.5, 1.8) * (reflet_poil(t, n, v, vec3(0.640, 0.704, -0.307), ecart, b * 1.7) + reflet_poil(t, n, v, vec3(-0.707, 0.606, 0.364), ecart, b * 1.7) + reflet_poil(t, n, v, vec3(0.305, 0.711, 0.634), ecart, b * 1.7));
		mediump vec3 ciel = (clair + bleu) * ouvert * ciel_vu / vec3(6.6, 7.0, 7.4);
		if (lampe.w > 0.5) {
			vec3 d = lampe_ou - p;
			float k = inversesqrt(dot(d, d));
			mediump vec3 l = d * k;
			ciel += lampe.rgb * (k * k) * eclat_poil(tv, dot(t, l), dot(v, l), dot(n, l), ecart, b) * vu.y;
		}
		return ciel;
	}
	mediump float somme = 0.0;
	mediump vec3 chaud = vec3(0.0);
	mediump vec3 dp = milieu_de(vitre_1a, vitre_1b) - p;
	if (lampe.w > 0.5) { // la lampe : une seule source, chaude, que chaque poil renvoie dans son sens
		vec3 d = lampe_ou - p;
		float k = inversesqrt(dot(d, d));
		mediump vec3 l = d * k;
		chaud = lampe.rgb * (k * k) * eclat_poil(tv, dot(t, l), dot(v, l), dot(n, l), ecart, b) * cache(l) * vu.y;
		if (ciel_vu.y < 0.7) return chaud + (vu.x > 0.0 ? ciel_vu * 0.10 * reflet_poil(t, n, v, normalize(dp), ecart, b * 1.3) * vu.x : vec3(0.0));
	}
	// Un poil tourné de l'autre côté n'en reçoit rien : on le voit d'un coup pour toute la vitre (son centre, puis de combien elle déborde),
	// et rien ne se calcule. Presque toujours, c'est le cas d'une des deux.
	mediump float lointain = length(dp);
	if (vu.x > 0.0 && dot(n, dp) > -0.22 * lointain - vitre_1b.x - 0.20) {
		mediump float h = (vitre_1a.w - vitre_1a.z) * 0.5;
		mediump vec3 e = (en_face(vitre_1a) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)) * vitre_1b.x * 0.528;
		mediump vec3 y = vec3(0.0, h * 0.622, 0.0);
		mediump float porte = carreau(dp - e - y, t, n, v, tv, ecart, b) + carreau(dp - e, t, n, v, tv, ecart, b) + carreau(dp - e + y, t, n, v, tv, ecart, b)
				+ carreau(dp + e - y, t, n, v, tv, ecart, b) + carreau(dp + e, t, n, v, tv, ecart, b) + carreau(dp + e + y, t, n, v, tv, ecart, b);
		somme = vu.x * cache(dp / lointain) * 0.605 * vitre_1b.x * h * abs(en_face(vitre_1a) ? dp.z : dp.x) * porte;
	}
	mediump float fenetre = vitre_2b.x > 0.0 ? (lampe.w > 0.5 ? vu.x : vu.y) : 0.0;
	if (fenetre > 0.0) {
		mediump vec3 df = milieu_de(vitre_2a, vitre_2b) - p;
		lointain = length(df);
		if (dot(n, df) > -0.22 * lointain - vitre_2b.x + 0.09) {
			mediump float h = (vitre_2a.w - vitre_2a.z) * 0.5;
			mediump vec3 e = (en_face(vitre_2a) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)) * vitre_2b.x * 0.521;
			mediump vec3 y = vec3(0.0, h * 0.507, 0.0);
			mediump float carreaux = carreau(df - e - y, t, n, v, tv, ecart, b) + carreau(df + e - y, t, n, v, tv, ecart, b)
					+ carreau(df - e + y, t, n, v, tv, ecart, b) + carreau(df + e + y, t, n, v, tv, ecart, b);
			somme += fenetre * cache(df / lointain) * 1.03 * vitre_2b.x * h * abs(en_face(vitre_2a) ? df.z : df.x) * carreaux;
		}
	}
	return ciel_vu * somme + chaud;
}
// Les murs, le plafond, le tapis au soleil, la lampe : la pièce entière vue par ce poil (sans ses vitres, qui sont comptées à part).
// Un poil renvoie un cône : on suit trois de ses rayons.
uniform vec3 teinte_autour = vec3(1.0); // dehors, l'heure qu'il est
uniform float adapte = 1.0; // la nuit, celui qui regarde s'habitue au peu de lumière : plus de 1
// Tout contre une lampe, l'œil n'a plus besoin de s'habituer.
mediump float voit_dans_le_noir() { return 1.0 + (adapte - 1.0) * (1.0 - smoothstep(0.08, 0.40, jour_ici())); }
uniform sampler2D murs : filter_linear_mipmap, repeat_enable;
mediump vec3 mur(vec3 d) {
	vec2 q = sur_le_tour(d);
	return dehors > 0.5 ? textureLod(murs, q + vec2(0.5, 0.0), 3.6).rgb * teinte_autour : lit_murs(q);
}
mediump vec3 reflet_piece(mediump vec3 t, mediump vec3 n, mediump vec3 v, mediump float ecart) {
	mediump float tv = dot(t, v);
	mediump float tl = clamp(ecart - tv, -0.97, 0.97);
	mediump float r = sqrt(1.0 - tl * tl);
	mediump vec3 a = normalize(v - t * tv + n * 0.02);
	mediump vec3 b = cross(t, a);
	mediump vec3 somme = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float phi = float(i - 1) * 1.35;
		mediump vec3 l = t * tl + (a * cos(phi) + b * sin(phi)) * r;
		mediump float k = 1.0 - sqrt(clamp(0.5 + 0.5 * dot(l, v), 0.0, 1.0));
		mediump float k2 = k * k;
		somme += mur(l) * (0.046 + 0.954 * k2 * k2 * k) * (0.26 + 0.25 * cos(phi * 0.5)) * smoothstep(-0.30, 0.75, dot(n, l)) * cache(l) * mix(0.34, 1.0, smoothstep(-0.85, 0.10, l.y)); // vers le bas, son propre corps lui cache le tapis
	}
	// dans un coin, la pièce entière est plus sombre qu'en son milieu
	mediump float ici = jour_ici();
	mediump float aide = 2.5 - 1.5 * smoothstep(0.05, 0.42, ici);
	somme *= REBONDS;
	somme = mix(vec3(dot(somme, vec3(0.3, 0.5, 0.2))), somme, 0.30); // l'œil s'habitue à la couleur d'une pièce : un chat noir y reste noir
	return somme * aide * clamp(ici / 0.40, 0.15, 2.0) * GAIN_PIECE * mix(0.45, 1.0, r * r); // un poil vu par la pointe laisse voir le fond sombre de la robe
}
// Dehors, l'œil se règle sur le grand jour : un chat noir y reste noir.
mediump float grand_jour(mediump float k) { return mix(1.0, k, max(dehors, plein_air)); }
// h : place du poil dans la mèche (0 au fond, 1 dessus) ; teinte : couleur du poil (1 = noir neutre) ; vitres : reflet_vitres()
mediump vec3 poil_dans_la_piece(mediump vec3 n, mediump vec3 v, mediump vec3 t, mediump float h, mediump vec3 teinte, mediump float ecart, mediump vec3 vitres) {
	mediump float dessus = exp((h - 0.5) * 1.25); // un poil enfoui voit moins de lumière que celui du dessus
	mediump vec3 c = (NOIR * teinte * clarte(n) * cache(n) + (reflet_piece(t, n, v, ecart) + vitres * dessus) * mix(vec3(1.0), teinte, 0.45)) * dessus * grand_jour(0.50) * voit_dans_le_noir();
	// sous une lampe toute proche, le reflet s'arrondit au lieu de percer
	return c / (1.0 + 5.0 * lampe.w * (1.0 - max(dehors, plein_air)) * dot(c, vec3(0.3, 0.5, 0.2)));
}
mediump vec3 poil_au_soleil(mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump vec3 t, mediump float h, mediump vec3 teinte, mediump float ecart, mediump float b) {
	mediump float dessus = exp((h - 0.5) * 2.4) * smoothstep(-0.05, 0.90, dot(n, l)); // un soleil rasant ne touche que quelques pointes
	mediump vec3 c = SOLEIL_DIRECT * (NOIR / PI * teinte * clamp(dot(n, l), 0.0, 1.0) + reflet_poil(t, n, v, l, ecart, b) * mix(vec3(1.0), teinte, 0.45)) * dessus * grand_jour(0.72);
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
	mediump vec3 eclat = (reflet_piece(t, n, v, 0.0) + vitres * dessus) * dessus * mix(vec3(0.76, 0.72, 0.66), vec3(0.45), w); // contre du blanc, son noir paraît plus noir
	eclat /= 1.0 + 5.0 * lampe.w * (1.0 - max(dehors, plein_air)) * dot(eclat, vec3(0.3, 0.5, 0.2));
	mediump vec3 fond = (NOIR * BRUN + robe) * clarte(n) * cache(n) * dessus;
	return (eclat + fond) * grand_jour(mix(0.50, 0.92, w)) * mix(voit_dans_le_noir(), 1.0, w);
}
mediump vec3 poil_colore_au_soleil(mediump vec3 n, mediump vec3 v, mediump vec3 l, mediump vec3 t, mediump float h, mediump vec3 robe, mediump float b) {
	mediump float w = blancheur(robe);
	mediump float nl = dot(n, l);
	mediump float dessus = exp((h - 0.5) * mix(2.4, 0.8, w)) * mix(smoothstep(-0.05, 0.90, nl), 1.0, w);
	mediump vec3 c = SOLEIL_DIRECT * ((NOIR * BRUN + robe) / PI * clamp(mix(nl, (nl + 0.25) / 1.25, w), 0.0, 1.0) + reflet_poil(t, n, v, l, 0.0, b) * mix(vec3(1.08, 1.0, 0.88), vec3(0.45), w)) * dessus * grand_jour(mix(0.72, 0.95, w));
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
float entre_cuisses(vec3 monde) {
	vec3 d = creux_bas - creux_haut.xyz;
	float t = clamp(dot(monde - creux_haut.xyz, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
	float e = distance(monde, creux_haut.xyz + d * t);
	return 1.0 - creux_haut.w * 0.90 * (1.0 - smoothstep(0.034, 0.066, e));
}

// Sous la base de la queue, le pli reste dans l'ombre même quand la queue part sur le côté.
uniform vec3 queue_monde = vec3(0.0, -9.0, 0.0);
float sous_la_queue(vec3 monde) {
	return mix(0.30, 1.0, smoothstep(0.012, 0.036, distance(monde, queue_monde)));
}
// Près du sol, son corps se cache à lui-même la lumière de la pièce.
float pres_du_sol(vec3 monde, float sol) { return mix(0.55, 1.0, smoothstep(0.0, 0.10, monde.y - sol)); }
