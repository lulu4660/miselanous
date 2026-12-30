// La pièce, vue par un rayon : une boîte percée de vitres, des meubles en boîtes, des lampes. Tout est calculé ici, rien n'est rangé d'avance.
#include "res://shaders/rayons/atlas.gdshaderinc"
uniform sampler2D avant : filter_linear, repeat_disable; // ce que l'on sait déjà de cette pièce : la lumière y rebondit d'une passe à l'autre
uniform float part = 1.0; // ce que cette passe apporte
uniform int passe = 0;
uniform vec4 salle = vec4(-2.4, -2.0, 2.4, 2.6);
uniform float plafond = 2.6;
const int BOITES = 96;
uniform int combien = 0;
uniform vec4 boites[192]; // deux par boîte : milieu et cosinus, demi-tailles et sinus
uniform vec3 teintes[96];
uniform vec3 teinte_sol = vec3(0.5, 0.3, 0.15);
uniform vec3 teinte_plafond = vec3(0.8);
uniform vec3 teinte_murs[4];
uniform vec4 tapis[8]; // ils sont plats : seule leur couleur compte (milieu, demi-tailles)
uniform vec3 teinte_tapis[8];
uniform int tapis_combien = 0;
const int VITRES = 8;
uniform int vitres_combien = 0;
uniform vec4 vitres[16]; // le mur, le milieu, le bas, le haut ; puis la demi-largeur et ce qui passe
const int LAMPES = 16;
uniform int lampes_combien = 0;
uniform vec4 lampes[32]; // où, rayon ; puis couleur, et abat-jour
uniform int lampe_maitre = -1; // la plus forte : le sol et les murs la calculent en direct, avec les vraies ombres des meubles ; on range à part, dans le quatrième nombre, ce qu'elle leur donne
uniform vec3 vers_le_soleil = vec3(-0.40723, 0.46988, -0.78314);
uniform vec3 soleil_vaut = vec3(0.0);
uniform vec3 ciel_haut = vec3(1.75, 2.4, 3.35);
uniform vec3 ciel_bas = vec3(1.2, 1.7, 1.6);
uniform bool plein_air = false; // le jardin : pas de plafond, et le ciel passe au-dessus des clôtures
uniform vec4 clotures = vec4(1.2); // la hauteur de chacune
const vec3 PRES = vec3(0.32, 0.42, 0.20); // au ras des clôtures, on voit les prés d'à côté
const float PI2 = 6.28318530718;

vec2 suite(int i) { return fract(vec2(0.5) + float(i) * vec2(0.7548776662, 0.5698402910)); }
vec3 ciel(vec3 d) { return mix(ciel_bas, ciel_haut, smoothstep(-0.25, 0.30, d.y)); }
vec3 au_dehors(vec3 d) { return mix(PRES * ciel_haut * 0.6, ciel(d), smoothstep(0.0, 0.16, d.y)); }

void repere(vec3 n, out vec3 a, out vec3 b) {
	a = normalize(abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : cross(vec3(0.0, 1.0, 0.0), n));
	b = cross(n, a);
}
vec3 autour_de(vec3 n, vec2 h) { // plus souvent en face
	vec3 a;
	vec3 b;
	repere(n, a, b);
	float r = sqrt(h.x);
	float t = PI2 * h.y;
	return normalize(a * (r * cos(t)) + b * (r * sin(t)) + n * sqrt(max(1.0 - h.x, 0.0)));
}
vec3 partout(vec2 h) {
	float y = 1.0 - 2.0 * h.x;
	float r = sqrt(max(1.0 - y * y, 0.0));
	return vec3(r * cos(PI2 * h.y), y, r * sin(PI2 * h.y));
}

vec3 normale_mur(int k) { return k == 0 ? vec3(0.0, 0.0, 1.0) : k == 1 ? vec3(1.0, 0.0, 0.0) : k == 2 ? vec3(-1.0, 0.0, 0.0) : vec3(0.0, 0.0, -1.0); }
float plan_mur(int k) { return k == 0 ? salle.y : k == 1 ? salle.x : k == 2 ? salle.z : salle.w; }
bool en_travers(int k) { return k == 0 || k == 3; } // ce mur va de gauche à droite

// Par quelle vitre passe ce point du mur k ? Ce qu'elle laisse passer, ou 0.
float vitre_ici(int k, vec3 p) {
	float u = en_travers(k) ? p.x : p.z;
	for (int i = 0; i < vitres_combien; i++) {
		vec4 a = vitres[i * 2];
		vec4 b = vitres[i * 2 + 1];
		if (int(a.x + 0.5) == k && abs(u - a.y) < b.x && p.y > a.z && p.y < a.w) return b.y;
	}
	return 0.0;
}

// Le meuble le plus proche sur ce rayon : sa distance, ou loin.
float meuble(vec3 o, vec3 d, float loin, out int lequel, out vec3 n) {
	lequel = -1;
	n = vec3(0.0, 1.0, 0.0);
	for (int i = 0; i < combien; i++) {
		vec4 a = boites[i * 2];
		vec4 b = boites[i * 2 + 1];
		vec3 v = o - a.xyz;
		vec3 p = vec3(v.x * a.w - v.z * b.w, v.y, v.x * b.w + v.z * a.w);
		vec3 r = vec3(d.x * a.w - d.z * b.w, d.y, d.x * b.w + d.z * a.w);
		vec3 s = vec3(r.x < 0.0 ? -1.0 : 1.0, r.y < 0.0 ? -1.0 : 1.0, r.z < 0.0 ? -1.0 : 1.0);
		vec3 q = s / max(abs(r), vec3(1e-6));
		vec3 t1 = (-s * b.xyz - p) * q;
		vec3 t2 = (s * b.xyz - p) * q;
		float entre = max(t1.x, max(t1.y, t1.z));
		float sort = min(t2.x, min(t2.y, t2.z));
		if (entre > 0.0005 && entre < sort && entre < loin) {
			loin = entre;
			lequel = i;
			vec3 e = t1.x >= entre ? vec3(-s.x, 0.0, 0.0) : t1.y >= entre ? vec3(0.0, -s.y, 0.0) : vec3(0.0, 0.0, -s.z);
			n = vec3(e.x * a.w + e.z * b.w, e.y, -e.x * b.w + e.z * a.w);
		}
	}
	return loin;
}
bool passe_t_il(vec3 o, vec3 d, float loin) {
	for (int i = 0; i < combien; i++) {
		vec4 a = boites[i * 2];
		vec4 b = boites[i * 2 + 1];
		vec3 v = o - a.xyz;
		vec3 p = vec3(v.x * a.w - v.z * b.w, v.y, v.x * b.w + v.z * a.w);
		vec3 r = vec3(d.x * a.w - d.z * b.w, d.y, d.x * b.w + d.z * a.w);
		vec3 q = vec3(r.x < 0.0 ? -1.0 : 1.0, r.y < 0.0 ? -1.0 : 1.0, r.z < 0.0 ? -1.0 : 1.0) / max(abs(r), vec3(1e-6));
		vec3 m = p * q;
		vec3 k = abs(q) * b.xyz;
		float entre = max(-m.x - k.x, max(-m.y - k.y, -m.z - k.z));
		float sort = min(-m.x + k.x, min(-m.y + k.y, -m.z + k.z));
		if (entre < sort && sort > 0.002 && entre < loin) return false;
	}
	return true;
}

// Le soleil arrive-t-il ici ? On remonte jusqu'au mur, on regarde s'il y a une vitre, puis si un meuble gêne.
float au_soleil(vec3 p, vec3 n) {
	float c = dot(n, vers_le_soleil);
	if (c <= 0.0 || soleil_vaut.x + soleil_vaut.z < 0.001) return 0.0;
	float tx = (vers_le_soleil.x > 0.0 ? salle.z - p.x : p.x - salle.x) / max(abs(vers_le_soleil.x), 1e-5);
	float tz = (vers_le_soleil.z > 0.0 ? salle.w - p.z : p.z - salle.y) / max(abs(vers_le_soleil.z), 1e-5);
	float t = min(tx, tz);
	int k = tx < tz ? (vers_le_soleil.x > 0.0 ? 2 : 1) : (vers_le_soleil.z > 0.0 ? 3 : 0);
	if (plein_air) return p.y + vers_le_soleil.y * t > clotures[k] && passe_t_il(p + n * 0.004, vers_le_soleil, 30.0) ? c : 0.0;
	float v = vitre_ici(k, p + vers_le_soleil * t);
	if (v <= 0.0) return 0.0;
	return passe_t_il(p + n * 0.004, vers_le_soleil, t) ? c * v : 0.0;
}

// À la première passe on ne sait encore rien : l'image d'avant n'a jamais été dessinée, et contient n'importe quoi,
// parfois des nombres impossibles. En relire un seul brûlerait toute la pièce, pour toujours (essais/test_rayons).
bool rien_encore() { return part > 0.999; }

// Ce que l'on sait déjà de la lumière en un point de la pièce, tourné vers n.
vec3 des_sondes(vec3 p, vec3 n) {
	if (rien_encore()) return vec3(0.0);
	vec2 a;
	vec2 b;
	float k;
	ou_sonde(p, salle, a, b, k);
	vec4 r = mix(textureLod(avant, a, 0.0), textureLod(avant, b, 0.0), k);
	vec2 plus = vec2(0.0, SONDE_SUIVANTE);
	vec4 g = mix(textureLod(avant, a + plus, 0.0), textureLod(avant, b + plus, 0.0), k);
	vec4 l = mix(textureLod(avant, a + plus * 2.0, 0.0), textureLod(avant, b + plus * 2.0, 0.0), k);
	return max(vec3(dot(r.xyz, n) + r.w, dot(g.xyz, n) + g.w, dot(l.xyz, n) + l.w), vec3(0.0));
}

vec3 range(vec2 uv) {
	if (rien_encore()) return vec3(0.0);
	vec4 c = textureLod(avant, uv, 0.0);
	return lampe_maitre < 0 ? c.rgb : c.rgb + lampes[max(lampe_maitre, 0) * 2 + 1].rgb * c.a;
}

// Ce que voit un rayon parti de o vers d. vitre : 1 si l'on veut aussi voir le ciel (sinon il est compté à part).
vec3 voit(vec3 o, vec3 d, float vitre) {
	vec3 coin = vec3(d.x > 0.0 ? salle.z : salle.x, d.y > 0.0 ? (plein_air ? 99.0 : plafond) : 0.0, d.z > 0.0 ? salle.w : salle.y);
	vec3 t = (coin - o) / (d + vec3(1.3e-6));
	float loin = min(t.x, min(t.y, t.z));
	int qui;
	vec3 n;
	loin = meuble(o, d, loin, qui, n);
	vec3 p = o + d * loin;
	vec3 teinte;
	vec3 la;
	if (qui >= 0) {
		teinte = teintes[qui];
		p += n * 0.01;
		la = des_sondes(p + n * 0.06, n);
	} else if (t.y <= loin) {
		if (d.y > 0.0) {
			if (plein_air) return ciel(d);
			n = vec3(0.0, -1.0, 0.0);
			teinte = teinte_plafond;
			la = range(ou_plafond(p, salle));
		} else {
			n = vec3(0.0, 1.0, 0.0);
			teinte = teinte_sol;
			for (int i = 0; i < tapis_combien; i++) {
				vec2 e = abs(p.xz - tapis[i].xy) - tapis[i].zw;
				if (max(e.x, e.y) < 0.0) teinte = teinte_tapis[i];
			}
			la = range(ou_sol(p, salle));
		}
	} else {
		int k = t.x <= loin ? (d.x > 0.0 ? 2 : 1) : (d.z > 0.0 ? 3 : 0);
		if (plein_air && p.y > clotures[k]) return au_dehors(d);
		float v = plein_air ? 0.0 : vitre_ici(k, p);
		if (v > 0.0) return ciel(d) * v * vitre;
		n = normale_mur(k);
		teinte = teinte_murs[k];
		la = range(ou_mur(k, vec3(p.x, min(p.y, plafond), p.z), salle));
	}
	return teinte * (la + soleil_vaut * au_soleil(p, n));
}

// Le ciel par chaque vitre, et chaque lampe : tirés au but, sans hasard. pente : pour une sonde, d'où vient la lumière.
void directe(vec3 p, vec3 n, bool sonde, inout vec3 somme, inout mat3 pente, inout float maitre) {
	const int TIRS = 2;
	for (int i = 0; i < vitres_combien; i++) {
		vec4 a = vitres[i * 2];
		vec4 b = vitres[i * 2 + 1];
		int k = int(a.x + 0.5);
		vec3 m = normale_mur(k);
		float recul = dot(p, m) - (k > 1 ? -plan_mur(k) : plan_mur(k));
		if (recul < 0.002) continue;
		for (int j = 0; j < TIRS; j++) {
			vec2 h = suite(passe * TIRS + j + i * 7);
			float u = a.y + (h.x * 2.0 - 1.0) * b.x;
			float y = mix(a.z, a.w, h.y);
			vec3 q = en_travers(k) ? vec3(u, y, plan_mur(k)) : vec3(plan_mur(k), y, u);
			vec3 d = q - p;
			float l2 = dot(d, d);
			float l = sqrt(l2);
			d /= l;
			float c = sonde ? 0.25 : dot(n, d);
			if (c <= 0.0) continue;
			float aire = 2.0 * b.x * (a.w - a.z);
			float w = c * recul / l * aire / max(l2, 0.02) / (PI2 * 0.5) / float(TIRS);
			if (w < 0.0004 || !passe_t_il(p, d, l - 0.01)) continue;
			vec3 e = ciel(d) * (b.y * w);
			somme += e;
			if (sonde) pente += mat3(d * 2.0 * e.r, d * 2.0 * e.g, d * 2.0 * e.b);
		}
	}
	for (int i = 0; i < lampes_combien; i++) {
		vec4 a = lampes[i * 2];
		vec4 b = lampes[i * 2 + 1];
		vec2 h = suite(passe + i * 5);
		vec3 q = a.xyz + partout(h) * a.w;
		vec3 d = q - p;
		float l2 = dot(d, d);
		float l = sqrt(l2);
		d /= max(l, 1e-4);
		float c = sonde ? 0.25 : dot(n, d);
		if (c <= 0.0) continue;
		// un abat-jour : la lumière sort par le haut et par le bas, et un peu au travers
		float abat = mix(1.0, mix(0.30, 1.0, smoothstep(0.48, 0.80, abs(d.y))), b.w);
		float force = abat * c / (l2 + a.w * a.w);
		vec3 e = b.rgb * force;
		if (max(e.r, max(e.g, e.b)) < 0.0003 || !passe_t_il(p, d, l - a.w)) continue;
		if (i == lampe_maitre && !sonde) {
			maitre += force;
			continue;
		}
		somme += e;
		if (sonde) pente += mat3(d * 2.0 * e.r, d * 2.0 * e.g, d * 2.0 * e.b);
	}
}
vec4 ajoute(vec2 ou, vec4 c) { return rien_encore() ? c : mix(texelFetch(avant, ivec2(ou), 0), c, part); }
