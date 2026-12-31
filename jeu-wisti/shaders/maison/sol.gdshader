shader_type spatial;
// Le sol d'une pièce, et les tapis : peint, éclairé par les rayons lancés en direct ; le soleil et l'ombre des chats y tombent, et s'il est ciré,
// la pièce s'y reflète.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
uniform sampler2D poses : filter_linear_mipmap, repeat_disable; // là où un meuble touche le sol
uniform float cire = 1.0; // combien il brille
uniform bool tapis = false;
global uniform vec2 reflet_1; // où lire le reflet de chacun dans le parquet
global uniform vec2 reflet_2;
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
	if (plein_air > 0.5) {
		c = sous_la_neige(givree(mouille(c), 1.0, g.b), 1.0, m);
		ciree = max(cire, temps.y * 0.8) * (1.0 - temps.w);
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
		// les chats s'y reflètent en sombre
		vec2 r1 = (m - reflet_1) / CARREAU + 0.5;
		vec2 r2 = (m - reflet_2) / CARREAU + 0.5;
		mediump float lui = 0.0;
		if (ombre_1.z < 0.05 && r1 == clamp(r1, 0.01, 0.99)) lui = textureLod(ombres_ici, (r1 + vec2(0.0, 1.0)) * 0.5, 0.0).r * ombre_1.w;
		if (ombre_2.z < 0.05 && r2 == clamp(r2, 0.01, 0.99)) lui = max(lui, textureLod(ombres_ici, (r2 + 1.0) * 0.5, 0.0).r * ombre_2.w);
		vu *= 1.0 - 0.80 * lui;
		EMISSION += min(vu, vec3(1.6)) * fresnel * ciree * pose * mix(0.2, 1.0, touche) * mix(0.35, 1.0, o) * (0.75 + 0.5 * g.b);
	}
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
}

void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
