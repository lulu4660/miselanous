// Lumière lancée par rayons dans Blender (atelier/piece), tous rebonds compris, gardée en racine de (valeur / 4).
// Les rebonds, un peu plus forts et plus bleus que nature : à la gouache, une ombre est une couleur, jamais du noir.
const vec3 REBONDS = vec3(1.42, 1.56, 1.86);
mediump vec3 decode(mediump vec3 c) { return c * c * 4.0 * REBONDS; }

// Le soleil (ou la lune) du moment, réglé par lumieres.gd. La transparence des images dit où il touche ; ici, il bouge avec les feuilles.
global uniform vec3 vers_soleil; // vers lui, longueur 1
global uniform vec3 or_soleil; // sa couleur et sa force : (1, 0.74, 0.42) en fin d'après-midi
mediump vec3 soleil(mediump float a) { return or_soleil * a * a * 2.9; }

// D'un moment de la journée au suivant, deux peintures du jardin se fondent l'une dans l'autre.
global uniform float melange;

global uniform sampler2D feuillage : filter_linear_mipmap, repeat_enable;
global uniform sampler2D coup : filter_linear_mipmap_anisotropic, repeat_enable;

// Les vitres par où le soleil entre en ce moment (scripts/maison/salle.gd), deux nombres à quatre chacune :
// le mur (0 au fond, 1 à gauche, 2 à droite, 3 devant), le milieu, le bas, le haut ; la demi-largeur, les carreaux en large, en haut, le plan du mur.
global uniform vec4 soleil_1a;
global uniform vec4 soleil_1b;
global uniform vec4 soleil_2a;
global uniform vec4 soleil_2b;
global uniform vec4 soleil_3a;
global uniform vec4 soleil_3b;
global uniform vec4 soleil_4a;
global uniform vec4 soleil_4b;
// On remonte le rayon jusqu'à cette vitre : y passe-t-il, entre les petits bois et les branches du dehors ? (0 : il tape dans un mur)
float par_la_vitre(vec3 p, vec4 a, vec4 b, float t) {
	bool face = a.x < 0.5 || a.x > 2.5; // au fond, ou devant
	float loin = face ? (b.w - p.z) / vers_soleil.z : (b.w - p.x) / vers_soleil.x;
	if (loin < -0.01) return 0.0;
	vec3 q = p + vers_soleil * loin;
	float u = (face ? q.x : q.z) - a.y;
	float haut = (a.w - a.z) * 0.5;
	float y = q.y - a.z - haut;
	vec2 dans = smoothstep(vec2(0.03), vec2(-0.03), vec2(abs(u) - b.x, abs(y) - haut));
	if (dans.x * dans.y <= 0.0) return 0.0;
	// l'ombre des petits bois s'adoucit en s'éloignant
	float flou = 0.010 + 0.007 * min(loin, 4.0);
	vec2 c = vec2((u / b.x * 0.5 + 0.5) * b.y, (y / haut * 0.5 + 0.5) * b.z);
	vec2 bois = (0.5 - abs(fract(c) - 0.5)) * vec2(2.0 * b.x / b.y, 2.0 * haut / b.z); // du trait le plus proche, en mètres
	vec2 passe = smoothstep(vec2(0.017 - flou), vec2(0.017 + flou), bois);
	float vent = sin(t * 0.7 + u * 1.3) + 0.5 * sin(t * 1.9 + q.y * 3.0);
	vec2 uv = vec2(u + 1.12 + a.x * 0.7, 2.25 - q.y) / 2.4 + vec2(vent * 0.0042, sin(t * 1.1 + u * 5.0) * 0.0025);
	return dans.x * dans.y * mix(0.12, 1.0, passe.x * passe.y) * textureLod(feuillage, vec2(uv.x, clamp(uv.y, 0.002, 0.998)), 0.0).r;
}
global uniform float plein_air; // 1 dans le jardin : ni murs ni vitres, le soleil est partout où rien ne fait d'ombre
float par_les_vitres(vec3 p, float t) {
	if (plein_air > 0.5) return 1.0;
	float r = 0.0;
	if (soleil_1b.x > 0.0) r += par_la_vitre(p, soleil_1a, soleil_1b, t);
	if (soleil_2b.x > 0.0) r += par_la_vitre(p, soleil_2a, soleil_2b, t);
	if (soleil_3b.x > 0.0) r += par_la_vitre(p, soleil_3a, soleil_3b, t);
	if (soleil_4b.x > 0.0) r += par_la_vitre(p, soleil_4a, soleil_4b, t);
	return min(r, 1.0);
}
// Dehors, au pied de la maison : l'ombre des branches sur l'herbe.
float sous_les_branches(vec3 p, float t) {
	vec2 q = p.xz - vers_soleil.xz * (p.y / max(vers_soleil.y, 0.2));
	return textureLod(feuillage, q / 2.4 + vec2(sin(t * 0.7 + q.x) * 0.004, sin(t * 1.1 + q.y) * 0.003), 0.0).r;
}

// Dehors (scripts/balade/quartier.gd), le soleil passe entre les maisons et les branches : l'image du sol sait où (atelier/quartier).
global uniform float dehors; // 0 dans le salon, 1 en promenade
global uniform sampler2D sol_dehors : filter_linear_mipmap, repeat_disable;
// Part du soleil qui arrive en ce point. On suit le rayon jusqu'au sol, on regarde s'il y est éclairé.
float soleil_ici(vec3 p, float t) {
	if (dehors < 0.5) return par_les_vitres(p, t);
	vec2 q = p.xz - vers_soleil.xz * (max(p.y, 0.0) / vers_soleil.y);
	float a = textureLod(sol_dehors, (q + vec2(20.0, 16.0)) / vec2(40.0, 32.0) + vec2(sin(t * 0.9 + q.x), cos(t * 0.75 + q.y)) * 0.00016, 0.6).a;
	return min(a * a * 2.155, 1.1);
}

// Où lire, sur une image du tour complet, ce qu'il y a dans la direction d (longueur 1) : le tour, et la hauteur.
// Les angles sont calculés au plus court ; l'erreur ne dépasse pas un centième de point de l'image.
vec2 sur_le_tour(vec3 d) {
	vec2 a = abs(d.xz);
	float k = min(a.x, a.y) / max(max(a.x, a.y), 1e-9);
	float s = k * k;
	float t = ((-0.0464964749 * s + 0.15931422) * s - 0.327622764) * s * k + k;
	if (a.x > a.y) t = 0.5 * PI - t;
	if (d.z > 0.0) t = PI - t;
	float y = min(abs(d.y), 1.0);
	float h = sqrt(1.0 - y) * (1.5707288 + y * (-0.2121144 + y * (0.0742610 - 0.0187293 * y)));
	return vec2((d.x < 0.0 ? -t : t) / TAU, (d.y < 0.0 ? PI - h : h) / PI);
}

// Le corps d'un chat bouche la lumière autour de lui : quelques boules suffisent (xyz monde, w = rayon).
// Dans le salon ils sont deux (DEUX_CHATS) : d'abord toutes les boules de l'un, puis celles de l'autre.
#ifdef DEUX_CHATS
#define CHATS 2
#define BOULES 10
#define PATTES 26
#else
#define CHATS 1
#define BOULES 5
#define PATTES 13
#endif
uniform vec4 boules[BOULES];
// Une grande boule contient chacun tout entier : loin d'elle, rien de ce qui suit ne se calcule (l'image reste la même).
uniform vec4 sa_boule[CHATS];
float loin_de_lui(vec3 p, int c) { return distance(p, sa_boule[c].xyz) - sa_boule[c].w; }
// Un rayon parti de p, qui s'élargit de large par mètre (et de plus au départ), peut-il le toucher ?
bool peut_le_toucher(vec3 p, vec3 vers, float large, float plus, int c) {
	vec3 v = sa_boule[c].xyz - p;
	float k = max(dot(v, vers), 0.0);
	vec3 e = v - vers * k;
	float d = sa_boule[c].w * 1.1 + (k + sa_boule[c].w) * large + plus;
	return dot(e, e) < d * d;
}
mediump float ombre_douce(vec3 p) {
	mediump float tout = 1.0;
	for (int c = 0; c < CHATS; c++) {
		mediump float loin = loin_de_lui(p, c);
		if (loin > 1.3) continue;
		mediump float o = 1.0;
		for (int i = c * 5; i < c * 5 + 5; i++) {
			mediump vec3 d = boules[i].xyz - p;
			mediump float l = inversesqrt(max(dot(d, d), 1e-4));
			mediump float r = boules[i].w * l;
			o *= 1.0 - clamp(d.y * l, 0.0, 1.0) * min(r * r, 1.0) * 0.85;
		}
		tout *= mix(o * o * mix(o, 1.0, 0.4), 1.0, smoothstep(0.9, 1.3, loin));
	}
	return tout;
}

// La source la plus forte de la pièce : la porte vitrée le jour, le lampadaire le soir (xyz, w = sa demi-largeur).
global uniform vec4 source;
// La fenêtre est grande : vue du sol, son corps et ses pattes en cachent un morceau. On lance un cône vers elle.
// (pattes : le pied puis le haut des quatre pattes)
mediump float ombre_fenetre(vec3 p, vec3 pattes[PATTES]) {
	vec3 vers = source.xyz - p;
	float loin = length(vers);
	vers /= loin;
	mediump float large = source.w / loin;
	mediump float o = 1.0;
	for (int c = 0; c < CHATS; c++) {
		if (!peut_le_toucher(p, vers, large, 0.024, c)) continue;
		for (int i = c * 5; i < c * 5 + 5; i++) {
			mediump vec3 v = boules[i].xyz - p;
			mediump float k = max(dot(v, vers), 0.0);
			mediump float r = boules[i].w;
			mediump float flou = k * large + 0.004;
			o *= 1.0 - 0.80 * smoothstep(r + flou, max(r - flou, 0.0), length(v - vers * k)) * min(r * r / (flou * flou), 1.0);
		}
		for (int i = c * 13; i < c * 13 + 4; i++) {
			mediump vec3 a = pattes[i] - p;
			mediump vec3 j = pattes[i + 4] - pattes[i];
			mediump float br = dot(j, vers);
			mediump float t = clamp((dot(a, vers) * br - dot(a, j)) / max(dot(j, j) - br * br, 1e-4), 0.0, 1.0);
			mediump vec3 v = a + j * t;
			mediump float k = max(dot(v, vers), 0.0);
			mediump float flou = k * large + 0.006;
			o *= 1.0 - 0.70 * smoothstep(0.018 + flou, 0.0, length(v - vers * k)) * min(0.024 / flou, 1.0);
		}
	}
	return o;
}

// De p au bout de corde a-b le plus proche.
mediump float jusqu_a(vec3 p, vec3 a, vec3 b) {
	mediump vec3 v = a - p;
	mediump vec3 j = b - a;
	return length(v + j * clamp(-dot(v, j) / max(dot(j, j), 1e-4), 0.0, 1.0));
}

// Là où il touche le sol, la lumière n'entre plus : le noir part du bord de la patte, et s'adoucit en deux centimètres.
mediump float contact(vec3 p, vec3 pattes[PATTES]) {
	mediump float o = 1.0;
	for (int c = 0; c < CHATS; c++) {
		if (loin_de_lui(p, c) > 0.16) continue;
		int n = c * 13;
		for (int i = 0; i < 4; i++) {
			vec3 pli = i < 2 ? pattes[n + i + 11] : pattes[n + i + 4]; // devant, la patte plie au poignet
			mediump float l = jusqu_a(p, pattes[n + i], pli);
			if (i < 2) l = min(l, jusqu_a(p, pli, pattes[n + i + 4]));
			o *= 1.0 - 0.90 * exp(-max(l - 0.0290, 0.0) / 0.0210);
		}
		mediump float queue = min(jusqu_a(p, pattes[n + 8], pattes[n + 9]), jusqu_a(p, pattes[n + 9], pattes[n + 10]));
		o *= 1.0 - 0.80 * exp(-max(queue - 0.0270, 0.0) / 0.0170);
		for (int i = c * 5; i < c * 5 + 3; i++) o *= 1.0 - 0.75 * exp(-max(length(boules[i].xyz - p) - boules[i].w * 1.12, 0.0) / 0.0230);
	}
	return o;
}

// L'ombre d'un peintre a une couleur : là où la lumière manque, un peu de violet reste.
mediump vec3 ombre_peinte(mediump float o) { return mix(vec3(0.30, 0.24, 0.40), vec3(1.0), o); }
// Au contact, c'est presque noir.
mediump vec3 creux(mediump float c) { return mix(vec3(0.13, 0.09, 0.13), vec3(1.0), c); }
