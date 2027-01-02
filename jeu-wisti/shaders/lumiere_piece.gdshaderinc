// Lumière lancée par rayons dans Blender (atelier/piece), tous rebonds compris, gardée en racine de (valeur / 4).
// Les rebonds sont un peu forcés, tous du même gris : la couleur de l'ombre vient de la pièce, pas d'ici.
const vec3 REBONDS = vec3(1.50, 1.52, 1.56);
mediump vec3 decode(mediump vec3 c) { return c * c * 4.0 * REBONDS; }

// Le soleil (ou la lune) du moment, réglé par lumieres.gd. La transparence des images dit où il touche ; ici, il bouge avec les feuilles.
global uniform vec3 vers_soleil; // vers lui, longueur 1
global uniform vec3 or_soleil; // sa couleur et sa force : (1, 0.74, 0.42) en fin d'après-midi
mediump vec3 soleil(mediump float a) { return or_soleil * a * a * 2.9; }

// D'un moment de la journée au suivant, deux peintures du jardin se fondent l'une dans l'autre.
global uniform float melange;

global uniform sampler2D feuillage : filter_linear_mipmap, repeat_enable;
global uniform sampler2D coup : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 temps; // le temps qu'il fait : ciel couvert, pluie, neige qui tombe, neige par terre

// Le soleil tel qu'il sort des fenêtres, entre les petits bois et les branches : une petite image vue par lui (scripts/maison/rais.gd).
// Ses rayons sont parallèles : pour savoir s'il arrive en p, une seule lecture suffit. Ce que les meubles et les chats lui cachent vient en
// plus, de la carte d'ombre du moteur (ATTENUATION).
global uniform sampler2D rais_ici : filter_linear, repeat_disable;
global uniform vec4 rais_a;
global uniform vec4 rais_b;
global uniform float plein_air; // 1 dans le jardin : ni murs ni vitres, le soleil est partout où rien ne fait d'ombre
mediump float par_les_vitres(vec3 p) {
	vec4 q = vec4(p, 1.0);
	return max(textureLod(rais_ici, vec2(dot(q, rais_a), dot(q, rais_b)), 0.0).r, plein_air);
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
	if (dehors < 0.5) return par_les_vitres(p);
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

// L'ombre des chats sur ce qu'ils ont sous les pattes, projetée en direct à partir de leur vrai corps (scripts/ombres.gd) : un carreau de sol
// pour chacun. Rend ce qui reste de lumière : de la fenêtre ou de la lampe, du reste de la pièce, et au contact.
global uniform sampler2D ombres_ici : filter_linear, repeat_disable;
global uniform vec4 ombre_1; // le milieu de son carreau (x, z), la hauteur de ce qui le porte, et sa force
global uniform vec4 ombre_2;
const float CARREAU = 1.7; // (m)
mediump vec3 ombre_des_chats(vec3 p) {
	vec2 a = (p.xz - ombre_1.xy) / CARREAU;
	vec2 b = (p.xz - ombre_2.xy) / CARREAU;
	bool un = dot(a, a) + step(0.06, abs(p.y - ombre_1.z)) * 9.0 < dot(b, b) + step(0.06, abs(p.y - ombre_2.z)) * 9.0;
	vec2 q = un ? a : b;
	vec4 o = un ? ombre_1 : ombre_2;
	float bord = max(abs(q.x), abs(q.y));
	if (bord > 0.49 || abs(p.y - o.z) > 0.06) return vec3(1.0);
	mediump vec3 s = textureLod(ombres_ici, (q + vec2(un ? 0.5 : 1.5, 0.5)) * 0.5, 0.0).rgb;
	return 1.0 - s * vec3(0.90, 0.85, 0.92) * o.w * smoothstep(0.49, 0.42, bord);
}

global uniform vec4 corps_1; // du bassin aux épaules de chaque chat (x, z, x, z)
global uniform vec4 corps_2;
// Un chat passe : l'herbe s'écarte et se couche sous son corps. De combien, et de quel côté.
vec3 couche(vec2 p, vec4 c, float ou) {
	vec2 ab = c.zw - c.xy;
	vec2 e = p - c.xy - ab * clamp(dot(p - c.xy, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	float l = length(e) + 0.001;
	return vec3(e / l, step(abs(ou), 0.3) * smoothstep(0.18, 0.045, l));
}

// Il frôle une feuille ou un rideau : de combien ça s'écarte (x, z), à cette hauteur.
vec2 frole(vec3 p) {
	vec3 a = couche(p.xz, corps_1, 0.0) * smoothstep(0.52, 0.26, abs(p.y - ombre_1.z));
	vec3 b = couche(p.xz, corps_2, 0.0) * smoothstep(0.52, 0.26, abs(p.y - ombre_2.z));
	return a.xy * a.z + b.xy * b.z;
}

// Là où un chat ou un meuble cache la lumière, il en reste un peu : celle qui a rebondi ailleurs.
// Sous un ciel gris, dehors, cette ombre s'efface presque.
mediump vec3 ombre_peinte(mediump float o) { return mix(mix(vec3(0.25, 0.25, 0.28), vec3(0.66, 0.68, 0.72), temps.x * max(plein_air, dehors)), vec3(1.0), o); }
// Au contact, c'est presque noir.
mediump vec3 creux(mediump float c) { return mix(vec3(0.07, 0.07, 0.075), vec3(1.0), c); }
// Ce que la neige recouvre : ce qui regarde le ciel, par plaques d'abord. dessus : 1 à plat, 0 contre un mur.
mediump vec3 sous_la_neige(mediump vec3 c, mediump float dessus, vec2 m) {
	if (temps.w <= 0.0) return c;
	mediump float t = texture(coup, m * 0.33).b;
	mediump float creux_doux = textureLod(coup, m * 0.11 + 0.37, 2.0).r;
	mediump float k = smoothstep(0.25, 0.70, dessus) * smoothstep(0.55, 0.95, temps.w * 1.55 - t * 0.55);
	return mix(c, mix(vec3(0.70, 0.75, 0.85), vec3(0.82, 0.84, 0.88), smoothstep(0.25, 0.70, creux_doux + 0.25 * (t - 0.5))), k);
}
// Sur les feuilles, elle tient en petits paquets, là-haut seulement ; ton : la peinture de la feuille, qui garde son volume.
mediump vec3 feuille_enneigee(mediump vec3 c, mediump float dessus, mediump float ton) {
	mediump float k = temps.w * smoothstep(0.62, 0.86, dessus * 0.62 + ton * 0.52);
	return mix(c, mix(vec3(0.34, 0.42, 0.60), vec3(0.80, 0.83, 0.90), smoothstep(0.25, 0.9, ton)), k * 0.94);
}
global uniform vec4 air_dehors; // au loin, tout se fond dans l'air ; w : son épaisseur
global uniform vec4 air_du_temps; // brouillard, vent, éclair, givre
mediump float voile_d_air(float d) { return air_dehors.w * (1.0 - exp(-pow(max(d - mix(7.0, 0.8, air_du_temps.x), 0.0) / mix(36.0, 7.5, min(air_du_temps.x * 1.25, 1.0)), 1.3))); }
// Sous le ciel, le brouillard noie aussi ce qui est tout près ; par beau temps, rien à faire.
mediump float dans_la_brume(vec3 ou, vec3 oeil) {
	if (air_du_temps.x <= 0.0 || max(plein_air, dehors) < 0.5) return 0.0;
	return voile_d_air(distance(ou, oeil));
}
// Il a gelé : tout ce qui regarde le ciel blanchit un peu, par paillettes.
mediump vec3 givree(mediump vec3 c, mediump float dessus, mediump float grain) { return mix(c, vec3(0.62, 0.70, 0.80), air_du_temps.w * dessus * (0.22 + 0.45 * smoothstep(0.45, 0.8, grain))); }
// La pluie fonce la pierre, la terre et le bois.
mediump vec3 mouille(mediump vec3 c) { return c * mix(1.0, 0.62, temps.y); }
