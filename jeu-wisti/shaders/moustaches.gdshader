shader_type spatial;
// Moustaches, sourcils et poils clairs des oreilles : un ruban toujours tourné vers nous, aux bords lissés. Plus fin qu'un pixel, il s'efface
// au lieu de se casser en pointillés. Il est dessiné avec les objets pleins : sinon, le flou du fond l'efface.
// NORMAL = sens du poil, UV = (bord, avancée), UV2 = (demi-largeur en mm, blancheur).
// Sur ses photos : des fils gris argent, sombres à la racine, clairs seulement là où la lumière les prend.
render_mode cull_disabled, shadows_disabled, alpha_to_coverage, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
uniform vec3 couleur = vec3(0.080, 0.081, 0.083);
uniform float duvet = 0.22; // éclat des plus sombres : les poils fins des oreilles
varying float v_plein;
varying float v_clair;
varying float v_bord; // part du ruban occupée par le fondu des bords
varying vec3 v_sens;
void vertex() {
	vec3 oeil = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX); // le chat n'est jamais agrandi : pas besoin d'inverser
	vec3 vers = oeil - VERTEX;
	float px = 2.0 * length(vers) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float demi = max(UV2.x * 0.00040, 0.00004);
	float large = max(demi, px * 0.5) + px * 0.5; // un pixel de fondu de chaque côté
	v_bord = px / large;
	v_plein = clamp(demi * 2.0 / px, 0.0, 1.0);
	v_clair = UV2.y;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_jour = vec3(soleil_ici(monde, TIME), 1.0, 1.0);
	vec3 sonde = place_sonde(monde);
	v_sr = textureLod(sondes_r, sonde, 0.0);
	v_sv = textureLod(sondes_v, sonde, 0.0);
	v_sb = textureLod(sondes_b, sonde, 0.0);
	VERTEX += normalize(cross(NORMAL, vers)) * (UV.x * 2.0 - 1.0) * large;
	v_sens = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = normalize(vers);
}
void fragment() {
	float d = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALPHA = clamp(d / max(v_bord, 0.001), 0.0, 1.0) * mix(0.26, 1.0, v_plein) * (1.0 - smoothstep(0.70, 1.0, UV.y)) * smoothstep(0.03, 0.26, UV.y);
	ALPHA_SCISSOR_THRESHOLD = 0.10;
	vec3 c = couleur * mix(0.45, 1.0, smoothstep(0.05, 0.42, UV.y)) * mix(duvet, 1.0, v_clair); // sombre à la racine, dans le poil
	ALBEDO = c;
	vec3 e = clarte(vec3(0.0, 0.6, 0.4));
	EMISSION = c * 0.92 * mix(vec3(dot(e, vec3(0.3, 0.5, 0.2))), e, 0.12); // gris argent, pas dorées
}
void light() {
	float tl = dot(v_sens, LIGHT);
	DIFFUSE_LIGHT += sqrt(max(0.0, 1.0 - tl * tl)) * 0.7 * ATTENUATION * v_jour.x * mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.5, 0.2))), LIGHT_COLOR, 0.35) / PI;
}
