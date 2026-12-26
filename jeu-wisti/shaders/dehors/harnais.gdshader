shader_type spatial;
// Le harnais, et la laisse : du cuir rouge brique, des coutures crème, des anneaux de laiton. UV2.x = matière (0 cuir, 1 laiton, 2 médaille).
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
varying vec3 v_monde;
varying vec3 v_n;
varying float v_genre;
uniform bool corde = false; // la laisse : un tube tout droit, courbé ici le long de ces points
uniform vec3 fil[50];
const float BOUTS = 47.0;
const float RAYON = 0.0036;
vec3 le_long(float u) {
	float k = clamp(u, 0.0, 0.9999) * BOUTS;
	int i = int(k);
	float t = fract(k);
	vec3 a = fil[i], b = fil[i + 1], c = fil[i + 2], d = fil[i + 3];
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	if (corde) {
		vec3 ici = le_long(VERTEX.x);
		vec3 sens = normalize(le_long(VERTEX.x + 0.003) - le_long(VERTEX.x - 0.003) + vec3(1e-6, 0.0, 0.0));
		vec3 cote = normalize(cross(sens, abs(sens.y) < 0.97 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		NORMAL = cote * VERTEX.y + cross(sens, cote) * VERTEX.z;
		VERTEX = ici + NORMAL * RAYON;
	} else if (UV2.x < 0.5) VERTEX += NORMAL * 0.0030; // le cuir reste au-dessus du poil quand il bouge
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_monde = monde;
	v_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_genre = UV2.x;
	v_jour = vec3(soleil_ici(monde, TIME), 1.0, 1.0);
	vec3 sonde = place_sonde(monde);
	v_sr = textureLod(sondes_r, sonde, 0.0);
	v_sv = textureLod(sondes_v, sonde, 0.0);
	v_sb = textureLod(sondes_b, sonde, 0.0);
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	if (dot(n, v) < 0.0) n = -n;
	vec3 g = texture(coup, UV * vec2(9.0, 0.6)).rgb;
	vec3 c = mix(vec3(0.24, 0.013, 0.010), vec3(0.37, 0.028, 0.017), g.b) * mix(0.62, 1.0, smoothstep(0.0, 0.12, min(UV.y, 1.0 - UV.y)));
	// deux lignes de couture
	float net = fwidth(UV.y) + 0.001;
	float ligne = smoothstep(0.045 + net, 0.045, min(abs(UV.y - 0.20), abs(UV.y - 0.80)));
	float point = smoothstep(0.62, 0.55, abs(fract(UV.x * 210.0) - 0.5) * 2.0);
	if (corde) ligne = 0.0; // la laisse est un simple rond de cuir
	c = mix(c, vec3(0.86, 0.74, 0.55), ligne * mix(point, 0.45, clamp(fwidth(UV.x) * 210.0, 0.0, 1.0)) * smoothstep(0.35, 0.05, net));
	vec3 r = reflect(-v, n);
	float tour = pow(1.0 - max(dot(n, v), 0.0), 4.0);
	vec3 autour = mur(r) * clamp((v_sr.w * 0.3 + v_sv.w * 0.5 + v_sb.w * 0.2) / 0.40, 0.2, 1.8);
	float metal = step(0.5, v_genre);
	vec3 laiton = vec3(0.95, 0.68, 0.28);
	ALBEDO = mix(c, laiton * 0.35, metal);
	EMISSION = mix(c * clarte(n) + autour * (0.03 + 0.25 * tour), laiton * (autour * 1.25 + clarte(n) * 0.18), metal);
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float eclat = pow(max(dot(normalize(LIGHT + VIEW), NORMAL), 0.0), mix(24.0, 70.0, step(0.5, v_genre))) * mix(0.12, 1.6, step(0.5, v_genre));
		DIFFUSE_LIGHT += or_soleil * 2.9 * v_jour.x * ATTENUATION * (smoothstep(-0.05, 0.85, dot(NORMAL, LIGHT)) + eclat);
	}
}
