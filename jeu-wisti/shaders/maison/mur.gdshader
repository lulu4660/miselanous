shader_type spatial;
// Un mur (ou le plafond) : son papier, la lumière des rayons, le soleil par les vitres.
render_mode cull_back, ambient_light_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
#include "res://shaders/reel.gdshaderinc"
uniform int mur = 0; // 4 : le plafond
uniform float hauteur = 0.0; // un motif fait pour toute la hauteur
uniform float brille = 0.0; // carreaux vernis
varying vec3 v_monde;
varying vec3 v_n;
varying mediump vec3 v_soleil;
varying mediump vec3 v_eclat;
varying mediump vec4 v_cote; // d'où vient la lumière de la pièce, ici
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 r;
	vec4 v;
	vec4 b;
	lit_sondes(v_monde + v_n * 0.15, r, v, b);
	v_cote = (r * 0.3 + v * 0.5 + b * 0.2) * vec4(vec3(1.25), 1.0);
}
void fragment() {
	vec2 uv = vec2(UV.x, -UV.y) / (hauteur > 0.0 ? vec2(metres, hauteur) : vec2(metres));
	mediump vec3 creuse = texture(relief, uv * pas_relief).rgb;
	mediump float rugueux = mix(0.80, creuse.b, propre);
	mediump vec3 c = peinture(uv) * mix(creuse.b * 2.0, 1.0, propre) * mix(0.96, 1.04, texture(coup, UV * 0.17).r);
	vec3 n = releve(v_n, v_monde, uv, creuse.rg * 2.0 - 1.0);
	mediump vec3 jour;
	if (mur == 4) {
		vec4 la = textureLod(clarte_ici, ou_plafond(v_monde, salle_ici), 0.0);
		jour = la.rgb + la.a * lampe_prise.rgb;
	} else {
		vec3 p = v_monde;
		bool face = mur == 0 || mur == 3;
		vec2 q = vec2(face ? p.x : p.z, p.y);
		jour = lit_doux(ou_mur(mur, face ? vec3(q.x, q.y, p.z) : vec3(p.x, q.y, q.x), salle_ici));
		if (lampe_prise.w > 0.0) {
			vec2 ou = vec2(face ? (p.x - salle_ici.x) / (salle_ici.z - salle_ici.x) : (p.z - salle_ici.y) / (salle_ici.w - salle_ici.y), p.y / plafond_ici);
			jour *= reste_vague();
			jour += sous_la_lampe(p, n, vec2(0.0, 0.5) + (vec2(float(mur & 1), float(mur >> 1)) + clamp(ou, 0.002, 0.998)) * vec2(0.5, 0.25));
		}
	}
	jour *= penche(v_cote, n, v_n);
	ALBEDO = c;
	vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
	v_soleil = dot(v_n, vers_soleil) > 0.0 ? or_soleil * 2.9 * par_les_vitres(v_monde) : vec3(0.0);
	v_eclat = v_soleil * eclat(n, vers, vers_soleil, rugueux);
	v_soleil *= max(dot(n, vers_soleil), 0.0);
	EMISSION = c * jour * REBONDS;
	if (lampe_prise.w > 0.0) {
		vec3 l = lampe_la.xyz - v_monde;
		float l2 = dot(l, l);
		EMISSION += lampe_prise.rgb * REBONDS * 1.75 * eclat(n, vers, l * inversesqrt(l2), max(rugueux, 0.22)) / (l2 + 0.05);
	}
	if (brille > 0.0) {
		mediump float k = 1.0 - max(dot(vers, n), 0.0);
		vec2 q = sur_le_tour(reflect(-vers, n));
		EMISSION += mix(lit_flou(q), lit_tour(q), 0.45) * brille * (0.05 + 0.85 * k * k * k * k) * (1.0 - rugueux);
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
