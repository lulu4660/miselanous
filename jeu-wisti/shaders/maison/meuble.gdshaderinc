#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
uniform sampler2D matieres : filter_linear_mipmap_anisotropic, repeat_enable; // fil du bois, trame du tissu, osier, pierre
uniform sampler2D ecorce : filter_linear_mipmap_anisotropic, repeat_enable; // relief, sa pente, taches, écailles de peinture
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
	mediump float relief = 1.0;
#ifdef IMAGE
	mediump vec4 peint = texture(image, UV2 + (g.rg - 0.5) * 0.0016);
#ifdef REGARD
	peint = vec4(ses_yeux(peint, UV2 + (g.rg - 0.5) * 0.0016), 0.0);
#endif
	c = mix(peint.rgb, teinte.rgb * dot(peint.rgb, vec3(0.45, 0.75, 0.30)), teinte.a * peint.a) * (0.92 + 0.16 * g.b);
#else
	int matiere = int(couleur.a + 0.5);
	if (fini.z > 0.5 && matiere != 9) c = mix(c, zones[clamp(int(fini.w + 0.5), 0, 7)].rgb, motif(UV, fini.z));
	if (matiere == 1) { // le fil du bois suit la planche
		mediump float fil = texture(matieres, UV * vec2(0.55, 1.9)).r - 0.5;
		c *= 1.0 + 0.42 * fil + 0.24 * (g.b - 0.5);
		c *= mix(vec3(0.95, 0.93, 0.93), vec3(1.05, 1.03, 0.97), g.r);
	} else if (matiere == 2) {
		mediump float trame = texture(matieres, UV * 7.0).g - 0.5;
		c *= 1.0 + 0.20 * trame + 0.26 * (g.b - 0.5);
	} else if (matiere == 4) {
		mediump float tresse = texture(matieres, UV * 4.2).b;
		relief = mix(0.42, 1.0, smoothstep(0.08, 0.55, tresse));
		c *= mix(vec3(0.62, 0.52, 0.46), vec3(1.08), smoothstep(0.1, 0.8, tresse)) * (0.9 + 0.2 * g.b);
	} else if (matiere == 5) {
		mediump float nuage = texture(matieres, UV * 0.9).a - 0.5;
		c *= 1.0 + 0.30 * nuage + 0.12 * (g.b - 0.5);
	} else if (matiere == 7) {
		mediump float poil = texture(coup, UV * vec2(7.0, 3.5)).b;
		c *= 0.78 + 0.44 * poil;
	} else if (matiere == 9) { // l'eau : de lentes rides, et le fond qui se devine
		vec2 m = v_ici;
		mediump vec2 r1 = texture(coup, m * 0.55 + vec2(TIME * 0.011, TIME * 0.007)).rg;
		mediump vec2 r2 = texture(coup, m * 0.83 - vec2(TIME * 0.009, -TIME * 0.012)).gr;
		n = normalize(n + vec3(r1.x + r2.x - 1.0, 0.0, r1.y + r2.y - 1.0) * 0.17);
		mediump float ride = r1.x + r2.y;
		if (fini.z > 4.5) c = poissons(c, m + (r1 - 0.5) * 0.02);
		c = c * (0.72 + 0.5 * ride) + smoothstep(1.16, 1.30, ride) * vec3(0.20, 0.26, 0.26);
	} else if (matiere == 10) { // l'écorce : de longues plaques, des crevasses entre elles, et la mousse qui grimpe du pied
		mediump vec4 e = texture(ecorce, UV * vec2(1.25, 2.1));
		c = mix(c, vec3(dot(c, vec3(0.34, 0.46, 0.20))) * vec3(1.03, 1.0, 0.95), 0.38);
		c *= mix(0.30, 1.28, e.r) * (0.90 + 0.20 * g.b);
		n = normalize(n + cross(vec3(0.0, 1.0, 0.0), n) * (e.g - 0.5) * 2.0);
		mediump float mousse = smoothstep(0.62, 0.86, e.b * 0.62 + 0.46 * smoothstep(0.9, 0.0, v_monde.y) + 0.10 * (e.r - 0.5) - 0.12 * n.x);
		c = mix(c, vec3(0.125, 0.170, 0.042) * (0.45 + 0.9 * e.r), mousse * 0.72);
	} else if (matiere == 11) { // du bois peint il y a longtemps : le fil se devine, la peinture s'écaille, le pied verdit
		mediump float fil = texture(matieres, UV * vec2(0.55, 1.9)).r - 0.5;
		mediump vec4 e = texture(ecorce, UV * vec2(1.4, 2.6) + v_monde.xz * 0.37);
		c *= 0.97 + 0.26 * fil + 0.10 * (g.b - 0.5);
		mediump float ecaille = e.a + 0.035 * v_peint.b + 0.075 * smoothstep(0.40, 0.0, v_monde.y) + 0.03 * (g.g - 0.5);
		c *= 1.0 - 0.22 * smoothstep(0.955, 0.985, ecaille); // l'épaisseur de la peinture, autour
		c = mix(c, vec3(0.265, 0.190, 0.125) * (1.0 + 1.1 * fil), smoothstep(0.985, 0.995, ecaille));
		mediump float vert = smoothstep(0.30, 0.0, v_monde.y - 0.22 * (e.b - 0.5));
		c = mix(c, c * vec3(0.56, 0.64, 0.40), vert * 0.75);
	} else c *= 0.90 + 0.20 * g.b;
	// dehors, la terre remonte un peu sur tout ce qui est posé
	if (plein_air > 0.5 && matiere != 9) c *= mix(vec3(0.50, 0.50, 0.42), vec3(1.0), smoothstep(0.0, 0.07 + 0.05 * g.r, v_monde.y));
	// une arête accroche la lumière : le peintre y passe un filet clair, un peu tremblé
	c *= 1.0 + 0.22 * v_peint.b * smoothstep(0.25, 0.75, g.g + 0.25);
#endif
	if (plein_air > 0.5 && temps.w > 0.0) c = sous_la_neige(c, n.y, v_monde.xz);
	mediump vec4 sr;
	mediump vec4 sv;
	mediump vec4 sb;
	lit_sondes(v_monde + n * 0.05 + (g - 0.5) * 0.05, sr, sv, sb);
	mediump vec3 jour = max(vec3(dot(sr.xyz, n) + sr.w, dot(sv.xyz, n) + sv.w, dot(sb.xyz, n) + sb.w), vec3(sr.w, sv.w, sb.w) * 0.22);
	mediump float dessus = smoothstep(0.3, 0.8, n.y);
	mediump vec3 chat = dessus > 0.0 ? mix(vec3(1.0), ombre_des_chats(v_monde), dessus) : vec3(1.0);
	mediump float o = chat.x * chat.y;
	mediump float sol = mix(0.55, 1.0, smoothstep(0.0, 0.05, v_monde.y)); // tout près du sol, la lumière entre moins
	ALBEDO = c;
	EMISSION = c * jour * REBONDS * ombre_peinte(o) * creux(chat.z) * mix(vec3(0.16, 0.12, 0.17), vec3(1.0), pow(creuse, 1.25)) * relief * sol;
	if (brillant > 0.01) {
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
		mediump float k = 1.0 - max(dot(vers, n), 0.0);
		mediump float fresnel = 0.05 + 0.95 * k * k * k * k * k;
#ifndef IMAGE
		if (matiere == 9) fresnel = 0.16 + 0.70 * k * k * k;
#endif
#ifdef IMAGE
		vec2 q = sur_le_tour(reflect(-vers, normalize(n + (g - 0.5) * 0.05)));
#else
		vec2 q = sur_le_tour(reflect(-vers, normalize(n + (g - 0.5) * (matiere == 8 ? 0.012 : 0.05))));
#endif
		mediump vec3 vu = min(brillant > 0.6 ? lit_tour(q) : lit_flou(q), vec3(3.0)) * smoothstep(0.25, 0.9, creuse);
#ifndef IMAGE
		if (matiere == 8) { // un miroir ne montre que la pièce
			ALBEDO = vec3(0.02);
			mediump float trait = smoothstep(0.55, 0.75, sin((UV.x + UV.y * 0.75) * 11.0 + 0.6)) * (0.6 + 0.6 * g.b); // deux coups de pinceau clairs en travers
			vu = mix(vu, lit_flou(q), 0.45);
			EMISSION = mix(vu * 1.25, jour * REBONDS * 0.85, 0.30) * vec3(0.90, 0.97, 0.96) + (jour + vu) * 0.13 * trait;
		} else if (matiere == 3) EMISSION = mix(EMISSION, vu * c * 1.7, brillant * 0.75) + vu * fresnel * 0.4;
		else
#endif
		EMISSION += vu * fresnel * brillant * 1.6;
	}
	EMISSION += c * fini.y * allume;
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
	if (choisi != 0.0) EMISSION = mix(EMISSION, choisi > 0.0 ? vec3(0.42, 1.05, 0.50) : vec3(1.4, 0.20, 0.14), 0.22 + 0.10 * sin(TIME * 5.0));
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		mediump float l = dot(normalize(v_n), vers_soleil);
		if (l > 0.0) DIFFUSE_LIGHT += or_soleil * 2.9 * l * par_les_vitres(v_monde) * ATTENUATION;
	}
}
