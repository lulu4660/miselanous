shader_type spatial;
// Un mur (ou le plafond) : son papier, la lumière des rayons, le soleil par les vitres.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
uniform int mur = 0; // 4 : le plafond
uniform float hauteur = 0.0; // un motif fait pour toute la hauteur
uniform float brille = 0.0; // carreaux vernis
varying vec3 v_monde;
varying vec3 v_n;
varying mediump vec3 v_soleil;
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	mediump vec3 g = texture(coup, UV * 1.3).rgb;
	vec2 d = g.rg - 0.5;
	vec2 uv = vec2(UV.x, -UV.y);
	mediump vec3 c = peinture(hauteur > 0.0 ? uv / vec2(metres, hauteur) : uv / metres + d * 0.0009) * (0.94 + 0.12 * g.b);
	c *= mix(vec3(0.96, 0.96, 1.0), vec3(1.03, 1.01, 0.97), texture(coup, UV * 0.17).r);
	mediump vec3 jour;
	if (mur == 4) {
		vec4 la = textureLod(clarte_ici, ou_plafond(v_monde, salle_ici), 0.0);
		jour = la.rgb + la.a * lampe_prise.rgb;
	} else {
		vec3 p = v_monde;
		bool face = mur == 0 || mur == 3;
		vec2 q = vec2(face ? p.x : p.z, p.y) + d * 0.016;
		jour = lit_doux(ou_mur(mur, face ? vec3(q.x, q.y, p.z) : vec3(p.x, q.y, q.x), salle_ici));
		if (lampe_prise.w > 0.0) {
			vec2 ou = vec2(face ? (p.x - salle_ici.x) / (salle_ici.z - salle_ici.x) : (p.z - salle_ici.y) / (salle_ici.w - salle_ici.y), p.y / plafond_ici);
			jour *= reste_vague();
			jour += sous_la_lampe(p, v_n, vec2(0.0, 0.5) + (vec2(float(mur & 1), float(mur >> 1)) + clamp(ou, 0.002, 0.998)) * vec2(0.5, 0.25));
		}
	}
	ALBEDO = c;
	mediump float face_a_lui = dot(v_n, vers_soleil);
	v_soleil = face_a_lui > 0.0 ? or_soleil * 2.9 * face_a_lui * par_les_vitres(v_monde) : vec3(0.0);
	EMISSION = c * jour * REBONDS;
	if (brille > 0.0) {
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
		mediump float k = 1.0 - max(dot(vers, v_n), 0.0);
		EMISSION += lit_flou(sur_le_tour(reflect(-vers, v_n))) * brille * (0.05 + 0.5 * k * k * k * k) * (0.6 + 0.8 * g.b);
	}
	mediump float brume = dans_la_brume(v_monde, CAMERA_POSITION_WORLD);
	if (brume > 0.0) {
		ALBEDO *= 1.0 - brume;
		EMISSION = mix(EMISSION, air_dehors.rgb, brume);
	}
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
