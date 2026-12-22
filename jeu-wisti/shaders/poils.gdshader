shader_type spatial;
// Poils en volume, posés un par un : le contour du chat et les poils qui accrochent la lumière.
// TANGENT = sens du poil, NORMAL = peau, UV = (bord, avancée), COLOR = (hasard, poil blanc, largeur).
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;
#include "res://shaders/poil.gdshaderinc"

uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0);
uniform float finesse = 1.0;
uniform sampler2D peau_photo : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform float photo = 0.0;
uniform float photo_clarte = 1.0;

varying vec3 v_sens;
varying vec3 f_sens;
varying vec4 v_c;
varying float v_t;
varying float v_fin;
varying float v_occ;
varying vec4 v_ph;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
	VERTEX -= NORMAL * appui * UV.y * 0.0025;
	// le ruban se tourne toujours vers nous, et ne devient jamais plus fin qu'un pixel
	vec3 oeil = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 c = normalize(cross(TANGENT, oeil - VERTEX));
	float dist = length(oeil - VERTEX);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float l = COLOR.b * 0.0005 * finesse * (1.0 - 0.75 * UV.y);
	float mini = px * 0.50;
	v_fin = clamp(l / mini, 0.30, 1.0);
	VERTEX += c * (UV.x - 0.5) * 2.0 * max(l, mini);
	v_sens = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
	v_c = COLOR;
	v_occ = mix(0.15, 1.0, smoothstep(0.25, 0.95, COLOR.a));
	v_t = UV.y;
	v_ph = textureLod(peau_photo, UV2, 1.5) * vec4(vec3(photo_clarte), photo);
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 t = normalize(v_sens);
	// la pointe s'efface : sans cela, un poil plus fin qu'un pixel paraît trop épais
	ALPHA = v_fin * (1.0 - smoothstep(0.15, 1.0, v_t) * 0.85);
	ALPHA_SCISSOR_THRESHOLD = 0.12;
	NORMAL = n;
	f_sens = t;
	ALBEDO = mix(mix(racine, pointe, v_t) * mix(0.8, 1.5, v_c.r), vec3(0.55, 0.53, 0.50), v_c.g);
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.5, v_t)) * v_occ;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;
	EMISSION = ciel_poil(t, n, VIEW, v_c.r, VIEW_MATRIX) * mix(0.3, 2.0, v_c.r * v_c.r) * 0.060 * ambiance * brillance * v_fin * v_occ * smoothstep(0.0, 0.4, v_t);
	float k = v_ph.a * (1.0 - v_c.g);
	ALBEDO = mix(ALBEDO, v_ph.rgb * 0.5, k);
	EMISSION = mix(EMISSION, v_ph.rgb * 0.70 + EMISSION * 0.12, k);
}

void light() {
	float enrobe = clamp((dot(NORMAL, LIGHT) + 0.40) / 1.40, 0.0, 1.0);
	float tl = dot(f_sens, LIGHT);
	DIFFUSE_LIGHT += sqrt(max(0.0, 1.0 - tl * tl)) * enrobe * ATTENUATION * LIGHT_COLOR / PI;
	float d = (v_c.r - 0.5) * 0.3;
	float net = eclat_poil(f_sens, NORMAL, VIEW, LIGHT, d, 60.0) * 0.026;
	float large = eclat_poil(f_sens, NORMAL, VIEW, LIGHT, d, 12.0) * 0.0040;
	float contre = pow(clamp(0.5 - 0.5 * dot(VIEW, LIGHT), 0.0, 1.0), 2.0) * 0.004;
	SPECULAR_LIGHT += (vec3(0.86, 0.94, 1.06) * net + vec3(1.0, 0.92, 0.86) * (large + contre)) * enrobe * mix(0.3, 1.9, v_c.r) * v_fin * v_occ * (1.0 - 0.75 * v_ph.a) * brillance * ATTENUATION * LIGHT_COLOR;
}
