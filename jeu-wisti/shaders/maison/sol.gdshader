shader_type spatial;
// Le sol d'une pièce, et les tapis : de vraies matières, éclairées par les rayons lancés en direct ; le soleil et l'ombre des chats y tombent, et s'il est ciré,
// la pièce s'y reflète.
render_mode cull_back, ambient_light_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/dehors/nues.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
#include "res://shaders/reel.gdshaderinc"
#include "res://shaders/dehors/terrain.gdshaderinc"
#include "res://shaders/dehors/flaques.gdshaderinc"
uniform sampler2D poses : filter_linear_mipmap, repeat_disable; // là où un meuble touche le sol
uniform float cire = 1.0; // combien il brille
uniform bool tapis = false;
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable; // au jardin : ce que les flaques reflètent
uniform float clair = 1.0;
uniform vec4 clotures = vec4(1.0); // leur hauteur, mur par mur (m)
uniform vec3 teintes_clotures[4] : source_color;
uniform float herbeux = 0.0; // 1 : de l'herbe, que la pluie ne fait presque pas briller
varying vec3 v_monde;
varying mediump vec3 v_soleil;
varying mediump vec3 v_eclat;
varying mediump vec4 v_cote; // d'où vient la lumière de la pièce, ici

// La pièce est une boîte : on cherche où le reflet touche ses murs, puis on lit la vue prise en son milieu.
mediump vec3 piece_vers(vec3 p, vec3 r, bool net) {
	vec3 mur = mix(vec3(salle_ici.x, 0.0, salle_ici.y), vec3(salle_ici.z, plafond_ici, salle_ici.w), step(vec3(0.0), r));
	vec3 t = (mur - p) / (r + vec3(1e-5));
	float d = min(t.x, min(t.y, t.z));
	vec3 q = normalize(p + r * d - vec3((salle_ici.x + salle_ici.z) * 0.5, 0.36, (salle_ici.y + salle_ici.w) * 0.5));
	return net ? lit_tour(sur_le_tour(q)) : lit_flou(sur_le_tour(q));
}

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 r;
	vec4 v;
	vec4 b;
	lit_sondes(v_monde + vec3(0.0, 0.10, 0.0), r, v, b);
	v_cote = (r * 0.3 + v * 0.5 + b * 0.2) * vec4(vec3(1.25), 1.0);
	NORMAL = vers_soleil; // ainsi le moteur ne décale pas l'ombre : elle part de la patte
}

void fragment() {
	vec2 m = v_monde.xz;
	mediump vec3 g = texture(coup, m * 1.9).rgb;
	mediump vec2 d = g.rg - 0.5;
	vec2 uv = tapis ? UV : m / metres;
	mediump vec3 c = peinture(uv);
	mediump vec3 creuse = texture(relief, uv * pas_relief).rgb;
	mediump vec2 pente = creuse.rg * 2.0 - 1.0;
	mediump float rugueux = mix(0.92, creuse.b, propre);
	c *= mix(creuse.b * 2.0, 1.0, propre) * mix(0.93, 1.06, texture(coup, m * 0.23).r); // rien ne se répète jamais pareil
	c *= mix(vec3(1.0), mix(vec3(0.34, 0.40, 0.24), vec3(0.56, 0.60, 0.42), smoothstep(1.2, 5.0, distance(CAMERA_POSITION_WORLD, v_monde))), herbeux); // entre les brins, on voit surtout leur ombre et la terre
	vec3 n = tapis ? releve(vec3(0.0, 1.0, 0.0), v_monde, UV, pente) : normalize(vec3(-pente.x, 1.0, -pente.y));
	mediump float ciree = cire;
	mediump float eau = 0.0;
	if (plein_air > 0.5) {
		c = sous_la_neige(givree(mouille(c), 1.0, g.b), 1.0, m);
		ciree = max(cire, temps.y * mix(0.8, 0.14, herbeux)) * (1.0 - temps.w);
		if (flaque > 0.0) {
			mediump float creux_ici = terrain(m).g;
			eau = eau_ici(creux_ici, g.rg) * (1.0 - temps.w) * (1.0 - air_du_temps.w);
			if (eau > 0.0) { // de loin, vue de biais, l'herbe qui est devant en cache une partie
				float la_bas = smoothstep(2.2, 5.5, distance(CAMERA_POSITION_WORLD, v_monde));
				eau *= 1.0 - la_bas * smoothstep(0.40, 0.56, texture(coup, m * vec2(1.9, 0.9)).g);
			}
			c *= mix(1.0, 0.55, smoothstep(0.0, 0.45, creux_ici - 1.0 + 0.86 * flaque + 0.35)); // tout autour, la terre est trempée
			ciree *= 1.0 - eau;
		}
	}
	mediump vec3 chat = ombre_des_chats(v_monde);
	// sous une lampe, son ombre portée est celle de la lampe : le reste de la pièce ne garde que celle de son corps
	mediump float o = chat.y * mix(chat.x, 1.0, lampe_prise.w * 0.5);
	mediump float touche = chat.z;
	mediump float pose = texture(poses, (m + d * 0.006 - salle_ici.xy) / (salle_ici.zw - salle_ici.xy)).r;
	if (tapis) pose = min(pose * 1.6, 1.0); // il est posé dessus : sa propre ombre ne compte pas
	// sous les plinthes il fait noir
	vec2 bord = min(m - salle_ici.xy, salle_ici.zw - m);
	pose *= mix(0.50, 1.0, smoothstep(-0.002, 0.026 + 0.012 * g.r, min(bord.x, bord.y) - 0.014));
	mediump vec3 jour = lit_doux(ou_sol(v_monde + vec3(d.x, 0.0, d.y) * 0.014, salle_ici)) * REBONDS;
	mediump float w = max(max(couleurs[0].r, couleurs[0].g), couleurs[0].b) - min(min(couleurs[0].r, couleurs[0].g), couleurs[0].b);
	jour = mix(vec3(dot(jour, vec3(0.3, 0.5, 0.2))), jour, mix(0.85, 0.62, smoothstep(0.1, 0.5, w))); // le bleu du ciel sur le bois orange ferait des taches mauves
	jour *= reste_vague();
	jour *= penche(v_cote, n, vec3(0.0, 1.0, 0.0));
	ALBEDO = c;
	vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
	v_soleil = or_soleil * 2.9 * par_les_vitres(v_monde) * mix(0.6, 1.0, pose) * mix(0.3, 1.0, touche) * (tapis ? mix(0.75, 1.0, o) : 1.0);
	rugueux = mix(rugueux, 0.20, temps.y * plein_air * (1.0 - temps.w) * mix(0.9, 0.35, herbeux));
	v_eclat = v_soleil * eclat(n, vers, vers_soleil, rugueux) * (1.0 - herbeux); // entre les brins, aucun reflet
	v_soleil *= max(dot(n, vers_soleil), 0.0);
	EMISSION = c * jour * (1.0 + 0.45 * temps.x * herbeux) * ombre_peinte(o * pose) * creux(touche);
	if (lampe_prise.w > 0.0) EMISSION += c * sous_la_lampe(v_monde, n, (m - salle_ici.xy) / (salle_ici.zw - salle_ici.xy) * vec2(1.0, 0.5)) * REBONDS * ombre_peinte(chat.x * mix(0.55, 1.0, pose)) * creux(touche);
	if (ciree > 0.02) { // ce qui brille renvoie la pièce : net sur du ciré, étalé sur du mat
		mediump float lisse = clamp(1.0 - rugueux * 1.25, 0.0, 1.0);
		mediump float fresnel = 0.04 + 0.80 * lisse * pow(1.0 - clamp(dot(vers, n), 0.0, 1.0), 4.0);
		vec3 r = reflect(-vers, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.55)));
		r.y = max(r.y, 0.01);
		mediump vec3 flou = piece_vers(v_monde, normalize(r + vec3(0.0, 0.05, 0.0)), false);
		mediump vec3 vu = mix(flou, piece_vers(v_monde, r, true), smoothstep(0.25, 0.75, lisse) * 0.65);
		vu *= 1.0 - 0.80 * chat_dans_l_eau(m);
		EMISSION += min(vu, vec3(2.4)) * fresnel * ciree * (0.35 + 0.95 * lisse) * pose * mix(0.2, 1.0, touche) * mix(0.35, 1.0, o);
	}
	if (lampe_prise.w > 0.0) { // et la lampe y fait une tache de lumière
		vec3 l = lampe_la.xyz - v_monde;
		float l2 = dot(l, l);
		EMISSION += lampe_prise.rgb * REBONDS * 1.75 * eclat(n, vers, l * inversesqrt(l2), max(rugueux, 0.22)) / (l2 + 0.05) * o;
	}
	if (eau > 0.0) { // une flaque : le ciel, les clôtures et les chats s'y regardent, les gouttes y font des ronds
		vec2 pente = (texture(coup, m * 0.35 + TIME * vec2(0.012, 0.009)).rg - 0.5) * (0.012 + 0.05 * air_du_temps.y);
		if (temps.y > 0.0) pente += ronds(m) * 0.055 * smoothstep(0.0, 0.3, temps.y);
		vec3 r = normalize(reflect(-vers, normalize(vec3(pente.x, 1.0, pente.y))));
		r.y = max(r.y, 0.01);
		vec2 uv = place_ciel(r);
		mediump vec3 vu = sous_les_nues(textureLod(ciel, uv, 1.0).rgb * clair, r, uv);
		vu = mix(vec3(0.085, 0.120, 0.050) * jour_dehors * 0.62, vu, cimes(r, m));
		// jusqu'à la clôture, dans cette direction-là
		vec2 pas = mix(salle_ici.xy - m, salle_ici.zw - m, step(0.0, r.xz)) / (r.xz + vec2(0.00001));
		float loin = min(pas.x, pas.y);
		int k = pas.x < pas.y ? (r.x > 0.0 ? 2 : 1) : (r.z > 0.0 ? 3 : 0);
		// ses lattes, et l'herbe d'en face entre deux
		float latte = abs(fract((k == 1 || k == 2 ? m.y + r.z * loin : m.x + r.x * loin) * 8.0) - 0.5);
		vec3 planches = mix(teintes_clotures[k], vec3(0.060, 0.085, 0.035), 0.75 * smoothstep(0.30, 0.42, latte));
		vu = mix(planches * (jour * 0.48 + or_soleil * vers_soleil.y * 0.5 * (1.0 - temps.x)), vu, smoothstep(-0.05, 0.05, r.y * loin - clotures[k]));
		mediump float reflete = 0.28 + 0.72 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 2.2);
		vu *= mix(0.35, 1.0, touche) * (1.0 - 0.94 * chat_dans_l_eau(m + pente * 0.5));
		EMISSION = mix(EMISSION, mix(EMISSION * 0.30, min(vu, vec3(2.2)), reflete), eau);
		ALBEDO *= 1.0 - eau * 0.80;
		v_soleil *= 1.0 - 0.6 * eau;
		v_eclat *= 1.0 - eau;
	}
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		v_eclat *= 1.0 - brume;
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += v_soleil * ATTENUATION;
		SPECULAR_LIGHT += v_eclat * ATTENUATION;
	}
}
