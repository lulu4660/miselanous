shader_type spatial;
// Le sol d'une pièce, et les tapis : peint, éclairé par les rayons lancés en direct ; le soleil et l'ombre des chats y tombent, et s'il est ciré,
// la pièce s'y reflète.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/dehors/nues.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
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
	NORMAL = vers_soleil; // ainsi le moteur ne décale pas l'ombre : elle part de la patte
}

void fragment() {
	vec2 m = v_monde.xz;
	mediump vec3 g = texture(coup, m * 1.9).rgb;
	mediump vec2 d = g.rg - 0.5;
	mediump vec3 c;
	if (tapis) c = peinture(UV + d * 0.0022) * (0.91 + 0.18 * g.b);
	else {
		c = peinture(m / metres + d * 0.0011) * (0.93 + 0.14 * g.b);
		c *= mix(vec3(0.93, 0.94, 1.0), vec3(1.05, 1.02, 0.97), texture(coup, m * 0.23).r); // rien ne se répète jamais pareil
	}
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
	ALBEDO = c;
	v_soleil = or_soleil * 2.9 * max(vers_soleil.y, 0.0) * par_les_vitres(v_monde) * mix(0.6, 1.0, pose) * mix(0.3, 1.0, touche) * (tapis ? mix(0.75, 1.0, o) : 1.0);
	EMISSION = c * jour * ombre_peinte(o * pose) * creux(touche);
	if (lampe_prise.w > 0.0) EMISSION += c * sous_la_lampe(v_monde, vec3(0.0, 1.0, 0.0), (m - salle_ici.xy) / (salle_ici.zw - salle_ici.xy) * vec2(1.0, 0.5)) * REBONDS * ombre_peinte(chat.x * mix(0.55, 1.0, pose)) * creux(touche);
	if (ciree > 0.02) { // le reflet s'étire vers nous, comme sur un vrai parquet
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
		mediump float fresnel = 0.045 + 0.70 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 4.0);
		vec3 r = reflect(-vers, normalize(vec3(d.x * 0.014, 1.0, d.y * 0.014)));
		r.y = max(r.y, 0.01);
		mediump vec3 vu = piece_vers(v_monde, r, true) * 0.45 + piece_vers(v_monde, normalize(r + vec3(0.0, 0.03, 0.0)), false) * 0.33 + piece_vers(v_monde, normalize(r + vec3(0.0, 0.08, 0.0)), false) * 0.22;
		vu *= 1.0 - 0.80 * chat_dans_l_eau(m);
		EMISSION += min(vu, vec3(1.6)) * fresnel * ciree * pose * mix(0.2, 1.0, touche) * mix(0.35, 1.0, o) * (0.75 + 0.5 * g.b);
	}
	if (eau > 0.0) { // une flaque : le ciel, les clôtures et les chats s'y regardent, les gouttes y font des ronds
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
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
	}
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
}

void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
