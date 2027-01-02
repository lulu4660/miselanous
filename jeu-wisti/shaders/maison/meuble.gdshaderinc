#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/reel.gdshaderinc"
uniform sampler2DArray matieres : filter_linear_mipmap_anisotropic, repeat_enable; // une photo par matière (atelier/reel/reelles.py) : pentes, clarté, rugosité
const vec2 PAS[12] = vec2[](vec2(1.0), vec2(1.0, 1.6), vec2(3.333), vec2(1.667), vec2(2.857), vec2(1.0), vec2(1.0), vec2(3.333), vec2(1.0), vec2(1.0), vec2(1.1, 1.7), vec2(1.25)); // combien de fois par mètre
uniform vec4 zones[8]; // couleur, et matière : 0 peint, 1 bois, 2 tissu, 3 métal, 4 osier, 5 pierre, 6 verni, 7 peluche, 8 miroir, 9 eau, 10 écorce, 11 vieille peinture (motif 5 : avec ses poissons)
uniform vec4 finis[8]; // brillant ; ce qu'il éclaire quand la lampe est allumée ; motif (0 aucun, 1 rayures, 2 carreaux, 3 pois, 4 chevrons) ; couleur du motif (zone)
uniform float allume = 0.0; // 1 : la lampe est allumée
uniform float choisi = 0.0; // on est en train de le déplacer : 1 il va là, -1 il ne tient pas
#ifdef IMAGE
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // sa peinture ; la transparence dit ce qui change de couleur
uniform vec4 teinte = vec4(1.0, 1.0, 1.0, 0.0);
#endif
#ifdef REGARD
uniform sampler2D yeux : source_color, filter_linear_mipmap, repeat_disable; // ses iris, à leur place quand il regarde devant lui
uniform vec2 regard = vec2(0.0); // de combien ils bougent
uniform float clin = 0.0;

// La transparence de l'image dit où est le blanc de l'œil : un iris n'en sort jamais.
mediump vec3 ses_yeux(mediump vec4 peint, vec2 ou) {
	mediump vec4 iris = texture(yeux, ou - regard);
	mediump vec3 c = mix(peint.rgb, iris.rgb, iris.a * peint.a);
	if (clin > 0.0) { // l'œil gauche fermé : la paupière, et le trait des cils
		vec2 q = (ou - vec2(0.4276, 0.408)) / vec2(0.040, 0.034);
		c = mix(c, vec3(0.90, 0.56, 0.37), smoothstep(1.06, 0.94, length(q)));
		mediump float trait = abs(q.y - 0.15 + 0.62 * (1.0 - q.x * q.x) - 0.35);
		c = mix(c, vec3(0.03, 0.012, 0.01), smoothstep(0.19, 0.10, trait) * smoothstep(1.0, 0.9, abs(q.x)));
	}
	return c;
}
#endif
varying vec3 v_monde;
varying vec3 v_n;
varying vec3 v_peint; // zone, creux, arête
varying vec2 v_ici; // vu du dessus, dans son repère
varying mediump vec3 v_soleil;
varying mediump vec3 v_eclat;

mediump float motif(vec2 m, float quoi) {
	if (quoi < 1.5) return smoothstep(-0.12, 0.12, sin(m.y * 52.0));
	if (quoi < 2.5) return 0.5 * (step(0.0, sin(m.x * 42.0)) + step(0.0, sin(m.y * 42.0)));
	if (quoi < 3.5) {
		vec2 c = m * 11.0;
		c.x += 0.5 * mod(floor(c.y), 2.0);
		return smoothstep(0.24, 0.20, length(fract(c) - 0.5));
	}
	return smoothstep(-0.1, 0.1, sin((m.y + abs(fract(m.x * 5.0) - 0.5) * 0.2) * 60.0));
}

uniform float souple = 0.0; // une plante : d'ici jusqu'en haut, elle plie quand un chat la frôle (m)
void vertex() {
	if (souple > 0.0) {
		vec2 w = frole((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.06 * smoothstep(souple, souple + 0.16, VERTEX.y);
		VERTEX += vec3(w.x, 0.0, w.y) * mat3(MODEL_MATRIX);
	}
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_peint = COLOR.rgb;
	v_ici = VERTEX.xz;
}

// Trois poissons rouges qui tournent sans se presser.
mediump vec3 poissons(mediump vec3 eau, vec2 p) {
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float t = TIME * (0.22 + 0.05 * k) * (i == 1 ? -1.0 : 1.0) + k * 2.1;
		vec2 r = vec2(0.20 + 0.10 * k, 0.12 + 0.07 * k);
		vec2 la = vec2(cos(t) * r.x, sin(t * 1.0) * r.y) + 0.03 * vec2(sin(TIME * 0.5 + k), cos(TIME * 0.4 + k * 2.0));
		vec2 d = normalize(vec2(-sin(t) * r.x, cos(t) * r.y)) * (i == 1 ? -1.0 : 1.0);
		vec2 q = p - la;
		q = vec2(dot(q, d), dot(q, vec2(-d.y, d.x)));
		q.y += sin(TIME * 5.0 + k * 2.0 + q.x * 38.0) * 0.007 * smoothstep(0.03, -0.09, q.x);
		float corps = length(q / vec2(0.062, 0.021));
		float queue = max(abs(q.x + 0.075) / 0.026, abs(q.y) / max(0.004 + (-0.052 - q.x) * 0.55, 0.0001));
		mediump float la_dessus = max(smoothstep(1.12, 0.86, corps), smoothstep(1.15, 0.8, queue));
		mediump vec3 robe = mix(vec3(0.95, 0.32, 0.06), vec3(1.0, 0.90, 0.78), smoothstep(0.45, 0.60, texture(coup, q * 5.0 + k * 0.3).r + (i == 2 ? 0.2 : -0.05)));
		eau = mix(eau, robe * 0.80, la_dessus * 0.78);
	}
	return eau;
}

void fragment() {
	vec3 n = normalize(v_n);
	int z = clamp(int(v_peint.r * 8.0), 0, 7); // au ras d'un bord, la carte calcule aussi des points à côté : jamais hors de la liste
	mediump vec4 couleur = zones[z];
	mediump vec4 fini = finis[z];
	mediump float brillant = fini.x;
	mediump vec3 c = couleur.rgb;
	mediump vec3 g = texture(coup, UV * 2.6 + float(z) * 0.37).rgb;
	mediump float creuse = v_peint.g;
#ifdef IMAGE
	const int matiere = 0;
	vec2 ou = UV * 0.9 + 0.37;
#ifdef REGARD
	mediump vec4 peint = vec4(ses_yeux(texture(image, UV2), UV2), 0.0);
#else
	mediump vec4 peint = texture(image, UV2);
#endif
	c = mix(peint.rgb, teinte.rgb * dot(peint.rgb, vec3(0.45, 0.75, 0.30)), teinte.a * peint.a);
#else
	int matiere = clamp(int(couleur.a + 0.5), 0, 11);
	if (fini.z > 0.5 && matiere != 9) c = mix(c, zones[clamp(int(fini.w + 0.5), 0, 7)].rgb, motif(UV, fini.z));
	vec2 ou = UV * PAS[matiere] + vec2(0.37, 0.61) * float(z);
#endif
	mediump vec4 photo = texture(matieres, vec3(ou, float(matiere)));
	mediump vec2 pente = photo.rg * 2.0 - 1.0;
	mediump float rugueux = photo.a;
#ifndef IMAGE
	if (matiere == 9) { // l'eau : de lentes rides, et le fond qui se devine
		vec2 m = v_ici;
		mediump vec2 r1 = texture(coup, m * 0.55 + vec2(TIME * 0.011, TIME * 0.007)).rg;
		mediump vec2 r2 = texture(coup, m * 0.83 - vec2(TIME * 0.009, -TIME * 0.012)).gr;
		n = normalize(n + vec3(r1.x + r2.x - 1.0, 0.0, r1.y + r2.y - 1.0) * 0.17);
		if (fini.z > 4.5) c = poissons(c, m + (r1 - 0.5) * 0.02);
		rugueux = 0.07;
	} else if (matiere == 10) { // l'écorce, et la mousse qui grimpe du pied
		c = mix(c, vec3(dot(c, vec3(0.34, 0.46, 0.20))) * vec3(1.03, 1.0, 0.95), 0.72) * photo.b * 1.7;
		mediump float mousse = smoothstep(0.55, 0.85, 0.62 * g.r + 0.46 * smoothstep(0.9, 0.0, v_monde.y) + 0.20 * (photo.b - 0.5) - 0.12 * n.x);
		c = mix(c, vec3(0.085, 0.110, 0.030) * (0.4 + 1.1 * photo.b), mousse * 0.75);
		n = releve(n, v_monde, ou, pente * (1.0 - 0.5 * mousse));
	} else if (matiere == 11) { // du bois peint il y a longtemps : la peinture s'écaille, le pied verdit
		mediump float ecaille = photo.b * smoothstep(0.46, 0.84, g.r * 0.72 + 0.26 * smoothstep(0.40, 0.0, v_monde.y) + 0.10 * v_peint.b);
		c = mix(c * (0.93 + 0.12 * g.b), vec3(0.235, 0.180, 0.130) * (0.7 + 0.6 * g.g), ecaille);
		mediump float vert = smoothstep(0.30, 0.0, v_monde.y - 0.22 * (g.g - 0.5));
		c *= mix(vec3(1.0), vec3(0.60, 0.66, 0.44), vert * 0.75);
		n = releve(n, v_monde, ou, pente * mix(0.30, 0.85, ecaille));
	} else if (matiere != 8)
#endif
	{
		c *= photo.b * 2.0;
		n = releve(n, v_monde, ou, pente);
		rugueux = clamp(rugueux * mix(1.15, 0.55, brillant), 0.06, 1.0);
	}
#ifndef IMAGE
	// dehors, la terre remonte un peu sur tout ce qui est posé
	if (plein_air > 0.5 && matiere != 9) c *= mix(vec3(0.50, 0.50, 0.42), vec3(1.0), smoothstep(0.0, 0.07 + 0.05 * g.r, v_monde.y));
	c *= 1.0 + 0.10 * v_peint.b * g.g; // une arête s'use la première
#endif
	if (plein_air > 0.5 && temps.w > 0.0) c = sous_la_neige(c, n.y, v_monde.xz);
	mediump vec4 sr;
	mediump vec4 sv;
	mediump vec4 sb;
	lit_sondes(v_monde + n * 0.05, sr, sv, sb);
	mediump vec3 jour = max(vec3(dot(sr.xyz, n) + sr.w, dot(sv.xyz, n) + sv.w, dot(sb.xyz, n) + sb.w), vec3(sr.w, sv.w, sb.w) * 0.22);
	mediump float dessus = smoothstep(0.3, 0.8, n.y);
	mediump vec3 chat = dessus > 0.0 ? mix(vec3(1.0), ombre_des_chats(v_monde), dessus) : vec3(1.0);
	mediump float o = chat.x * chat.y;
	mediump float sol = mix(0.55, 1.0, smoothstep(0.0, 0.05, v_monde.y)); // tout près du sol, la lumière entre moins
	ALBEDO = c;
	EMISSION = c * jour * REBONDS * ombre_peinte(o) * creux(chat.z) * mix(vec3(0.10, 0.10, 0.11), vec3(1.0), pow(creuse, 1.35)) * sol;
	vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
	v_soleil = vec3(0.0);
	v_eclat = vec3(0.0);
	if (dot(v_n, vers_soleil) > 0.0) {
		v_soleil = or_soleil * 2.9 * par_les_vitres(v_monde);
		v_eclat = v_soleil * eclat(n, vers, vers_soleil, rugueux);
		v_soleil *= max(dot(n, vers_soleil), 0.0);
	}
	if (lampe_prise.w > 0.0) { // la lampe fait briller ce qui est lisse
		vec3 l = lampe_la.xyz - v_monde;
		float l2 = dot(l, l);
		EMISSION += lampe_prise.rgb * REBONDS * 1.75 * eclat(n, vers, l * inversesqrt(l2), max(rugueux, 0.16)) / (l2 + 0.05) * creuse;
	}
	if (rugueux < 0.80 || brillant > 0.01) {
		mediump float lisse = clamp(1.0 - rugueux * 1.2, 0.0, 1.0);
		mediump float k = 1.0 - max(dot(vers, n), 0.0);
		mediump float fresnel = 0.04 + 0.96 * lisse * k * k * k * k * k;
#ifndef IMAGE
		if (matiere == 9) fresnel = 0.16 + 0.70 * k * k * k;
#endif
		vec2 q = sur_le_tour(reflect(-vers, n));
		mediump vec3 vu = min(mix(lit_flou(q), lit_tour(q), smoothstep(0.45, 0.85, lisse)), vec3(4.0)) * smoothstep(0.25, 0.9, creuse);
#ifndef IMAGE
		if (matiere == 8) { // un miroir ne montre que la pièce
			ALBEDO = vec3(0.02);
			EMISSION = vu * 1.45 * vec3(0.94, 0.97, 0.96) + jour * 0.03;
		} else if (matiere == 3) EMISSION = mix(EMISSION, vu * c * 1.9, brillant * 0.80) + vu * fresnel * 0.5;
		else
#endif
		EMISSION += vu * fresnel * (0.45 + 1.1 * brillant) * (0.4 + 0.9 * lisse);
	}
	EMISSION += c * fini.y * allume;
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		v_eclat *= 1.0 - brume;
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
	if (choisi != 0.0) EMISSION = mix(EMISSION, choisi > 0.0 ? vec3(0.42, 1.05, 0.50) : vec3(1.4, 0.20, 0.14), 0.22 + 0.10 * sin(TIME * 5.0));
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += v_soleil * ATTENUATION;
		SPECULAR_LIGHT += v_eclat * ATTENUATION;
	}
}
