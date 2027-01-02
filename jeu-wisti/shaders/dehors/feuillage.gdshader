shader_type spatial;
// Arbres, haies et buissons : des touffes peintes, tournées vers nous, chacune prise dans la vraie lumière de l'endroit où elle pousse.
// VERTEX = cœur de la touffe, UV2 = le coin, COLOR = (jour qui y entre, hasard, espèce), CUSTOM0 = (jour, soleil).
render_mode unshaded, cull_disabled, alpha_to_coverage, shadows_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D image : filter_linear_mipmap, repeat_disable;
varying mediump vec3 v_sombre;
varying mediump vec3 v_moyen;
varying mediump vec3 v_clair;
varying mediump vec3 v_fleur;
varying mediump vec3 v_jour;
varying mediump vec3 v_soleil;
varying mediump float v_face;
varying float v_loin;
const vec3 SOMBRE[8] = vec3[](vec3(0.020, 0.072, 0.048), vec3(0.020, 0.085, 0.045), vec3(0.055, 0.090, 0.030), vec3(0.022, 0.085, 0.036), vec3(0.200, 0.075, 0.110), vec3(0.014, 0.062, 0.046), vec3(0.060, 0.070, 0.110), vec3(0.018, 0.070, 0.036));
const vec3 MOYEN[8] = vec3[](vec3(0.085, 0.235, 0.052), vec3(0.105, 0.285, 0.055), vec3(0.330, 0.300, 0.045), vec3(0.120, 0.300, 0.060), vec3(0.560, 0.250, 0.290), vec3(0.055, 0.195, 0.066), vec3(0.150, 0.270, 0.080), vec3(0.090, 0.250, 0.060));
const vec3 CLAIR[8] = vec3[](vec3(0.400, 0.560, 0.105), vec3(0.440, 0.620, 0.120), vec3(0.820, 0.620, 0.110), vec3(0.460, 0.620, 0.130), vec3(0.920, 0.600, 0.560), vec3(0.260, 0.460, 0.120), vec3(0.480, 0.620, 0.180), vec3(0.420, 0.600, 0.130));
const vec3 FLEUR[8] = vec3[](vec3(1.0), vec3(1.0), vec3(1.0), vec3(0.78, 0.085, 0.045), vec3(0.98, 0.66, 0.70), vec3(1.0), vec3(0.52, 0.36, 0.86), vec3(0.93, 0.40, 0.42));
void vertex() {
	int e = int(COLOR.b * 8.0);
	v_sombre = SOMBRE[e];
	v_moyen = MOYEN[e];
	v_clair = CLAIR[e];
	v_fleur = FLEUR[e];
	vec3 n = normalize(NORMAL);
	vec3 c = VERTEX;
	vec2 w = vent(c, TIME + COLOR.g * 0.8);
	c += vec3(w.x, 0.3 * w.y, w.y) * 0.012 * clamp(c.y, 0.15, 2.2);
	float d = distance(c, CAMERA_POSITION_WORLD);
	float a = (w.x + 0.6 * sin(TIME * 2.3 + COLOR.g * 40.0)) * 0.035;
	vec2 o = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * UV2 * smoothstep(0.30, 0.75, d);
	VERTEX = c + INV_VIEW_MATRIX[0].xyz * o.x + INV_VIEW_MATRIX[1].xyz * o.y;
	vec3 v = normalize(c - CAMERA_POSITION_WORLD);
	float nl = dot(n, vers_soleil);
	float contre = pow(clamp(dot(v, vers_soleil), 0.0, 1.0), 2.0);
	v_face = nl;
	v_jour = (jour(CUSTOM0.rgb) * 0.9 + vec3(0.10, 0.13, 0.17) * jour_dehors / vec3(1.62, 1.66, 1.86)) * mix(0.55, 1.15, COLOR.r);
	v_jour += pres_des_lampes(c) * 0.7;
	v_soleil = or_dehors * 2.9 * CUSTOM0.a * CUSTOM0.a * (0.30 + 0.50 * clamp(nl * 0.7 + 0.3, 0.0, 1.0) + 0.42 * contre) * mix(0.6, 1.0, COLOR.r);
	v_loin = d;
}
void fragment() {
	mediump vec4 t = texture(image, UV);
	mediump float ton = t.r;
	mediump vec3 vert = mix(mix(v_sombre, v_moyen, smoothstep(0.05, 0.50, ton)), v_clair, smoothstep(0.45, 0.95, ton) * 0.85);
	mediump vec3 fleur = v_fleur * (0.55 + 0.55 * ton);
	mediump vec3 c = mix(vert, fleur, smoothstep(0.3, 0.7, t.g));
	if (temps.w > 0.0) c = feuille_enneigee(c, 0.5 + 0.5 * v_face, ton);
	c *= v_jour + v_soleil * smoothstep(0.02, 0.55, ton + 0.22 * v_face);
	ALBEDO = dans_l_air(c, v_loin);
	ALPHA = clamp((t.a - 0.45) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
}
