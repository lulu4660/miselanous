// Wisti à la gouache. Il est noir : une ombre indigo, des reflets posés en touches, et un liseré d'or quand le soleil le prend à revers.
#include "res://shaders/lumiere_piece.gdshaderinc"

// La lumière qui arrive de partout, rebonds compris, là où il se trouve (sondes lancées dans Blender, 19 x 18 x 8 points).
global uniform sampler3D sondes_r : filter_linear, repeat_disable;
global uniform sampler3D sondes_v : filter_linear, repeat_disable;
global uniform sampler3D sondes_b : filter_linear, repeat_disable;
varying vec4 v_sr; // pente selon x, y, z, puis moyenne (remplis par vertex())
varying vec4 v_sv;
varying vec4 v_sb;
varying float v_feuille;
vec3 place_sonde(vec3 p) {
	vec3 i = vec3((p.x + 2.25) * 4.0, (p.z + 1.85) * 4.04762, 3.8 * log((max(p.y, 0.0) + 0.25) / 0.27));
	return (i + 0.5) / vec3(19.0, 18.0, 8.0);
}
vec3 clarte(vec3 n) {
	// un peintre éclaircit toujours un peu son sujet dans un coin sombre
	float jour = v_sr.w * 0.3 + v_sv.w * 0.5 + v_sb.w * 0.2;
	float aide = 1.0 + 1.5 * (1.0 - smoothstep(0.05, 0.42, jour));
	return max(vec3(dot(v_sr.xyz, n) + v_sr.w, dot(v_sv.xyz, n) + v_sv.w, dot(v_sb.xyz, n) + v_sb.w), vec3(0.03)) * REBONDS * aide;
}

const vec3 SOMBRE = vec3(0.0066, 0.0058, 0.0074); // noir, à peine bleuté
const vec3 BRUN = vec3(0.0215, 0.0172, 0.0164); // son brun, dès qu'il y a du jour
uniform float soleil_tete = 0.0; // sa tête est-elle dans le rayon ? (lumieres.gd)

// Une touche n'est posée que là où il y a assez de lumière pour elle : plus il y en a, plus elles se rejoignent.
float touche(float lumiere, float seuil) { return smoothstep(seuil - 0.28, seuil + 0.28, lumiere); }

// k : hasards de la touche (travers, long, valeur) ; n, v : monde ; robe : sa vraie couleur, si la photo la donne.
vec3 poil_dans_la_piece(vec3 n, vec3 v, float valeur, vec4 robe) {
	vec3 e = clarte(n);
	float nv = clamp(dot(n, v), 0.0, 1.0);
	float l = dot(e, vec3(0.3, 0.5, 0.2));
	vec3 base = mix(SOMBRE, BRUN, clamp(l * 0.9 + (valeur - 0.5) * 0.9, 0.0, 1.0));
	float lue = dot(robe.rgb, vec3(0.3, 0.5, 0.2)); // ses vrais reflets, un peu appuyés : front et chanfrein lustrés, orbites très noires
	base = mix(base, robe.rgb * vec3(2.05, 1.92, 1.96) * clamp(lue / 0.0125, 0.30, 2.2) * (0.86 + 0.28 * valeur), robe.a);
	// le poil couché brille : il renvoie la pièce, surtout là où le corps tourne
	vec3 r = clarte(normalize(reflect(-v, n) + n * 0.35));
	float fuite = pow(1.0 - nv, 2.2);
	float dose = clamp(dot(r, vec3(0.3, 0.5, 0.2)) * (0.34 + 0.95 * fuite), 0.0, 1.0);
	vec3 lustre = r * mix(vec3(0.0200, 0.0180, 0.0205), vec3(0.062, 0.054, 0.060), fuite) * touche(dose, 1.0 - valeur);
	return (e * base * 1.05 + lustre) * mix(1.0, 0.42, smoothstep(0.05, -0.75, n.y)); // le dessous du menton et du ventre reste noir
}

// Le soleil sur lui. nl : face au soleil ; rend la lumière à ajouter.
vec3 poil_au_soleil(vec3 n, vec3 v, vec3 l, vec3 t, float valeur, vec3 robe, float part) {
	float nl = dot(n, l);
	float pris = smoothstep(0.0, 0.16, nl + (valeur - 0.5) * 0.22);
	vec3 c = mix(vec3(0.024, 0.0158, 0.0135), robe * 1.25, part) * (0.55 + 0.90 * valeur) * pris * (0.45 + 0.55 * clamp(nl, 0.0, 1.0));
	float th = dot(t, normalize(l + v));
	c += vec3(0.046, 0.032, 0.026) * pow(max(0.0, 1.0 - th * th), 22.0) * pris * touche(valeur, 0.55) * (1.0 - 0.5 * part);
	// à contre-jour, le bord de son corps s'allume
	float bord = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0) * smoothstep(0.35, -0.75, dot(v, l)) * mix(0.60, 0.40, part);
	c += vec3(0.72, 0.58, 0.46) * bord * smoothstep(-0.30, 0.15, nl) * (0.55 + 0.9 * valeur);
	return c;
}

// Sa tête fait de l'ombre à son cou et à son poitrail (centre monde, w = rayon).
uniform vec4 tete_monde = vec4(0.0, -9.0, 0.0, 0.05);
float sous_la_tete(vec3 monde) {
	vec3 d = tete_monde.xyz - monde;
	float l = length(d) + 0.0001;
	float q = tete_monde.w / l;
	float dehors = smoothstep(0.066, 0.084, l); // l'ombre tombe sur le cou, pas sur la mâchoire elle-même
	return 1.0 - clamp(d.y / l * 1.25, 0.0, 1.0) * clamp(q * q, 0.0, 1.0) * mix(0.25, 0.75, dehors);
}

// Son cou, juste sous les joues et derrière elles : noir comme elles, pour que la tête s'y fonde sans ligne nette.
float col(vec3 monde) {
	vec3 d = tete_monde.xyz - monde;
	float l = length(d) + 0.0001;
	return 1.0 - 0.62 * smoothstep(-0.25, 0.45, d.y / l) * smoothstep(0.062, 0.088, l) * (1.0 - smoothstep(0.095, 0.175, l));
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
