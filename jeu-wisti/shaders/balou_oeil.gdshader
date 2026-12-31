shader_type spatial;
// L'œil de Balou : ambre brun, pupille ronde, et le ciel qui brille dedans.
render_mode ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
uniform float pupille = 0.42; // sa part de l'iris
uniform float ferme = 0.0; // 1 : il dort, la paupière est descendue
varying vec3 v_oeil;
varying vec3 v_monde;

void vertex() {
	v_oeil = NORMAL;
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 r, v, b;
	float ici = lit_la_lumiere(v_monde, r, v, b);
	v_jour = vec4(soleil_ici(v_monde, TIME), 1.0, 1.0, ici);
	v_sr = r;
	v_sv = v;
	v_sb = b;
}

void fragment() {
	vec3 s = normalize(v_oeil); // z : là où il regarde
	float r = acos(clamp(s.z, -1.0, 1.0)) / 0.98; // 1 : le bord de l'iris
	float a = atan(s.y, s.x);
	float fibre = sin(a * 23.0 + 3.0 * sin(a * 5.0)) * 0.5 + 0.5;
	vec3 c = mix(vec3(0.082, 0.031, 0.010), vec3(0.034, 0.013, 0.005), smoothstep(0.35, 0.95, r)) * (0.75 + 0.5 * fibre);
	c *= 1.0 + 0.5 * smoothstep(0.2, -0.7, s.y) * (1.0 - smoothstep(0.7, 1.0, r)); // la lumière ressort en bas de l'iris
	float net = fwidth(r) + 0.02;
	c = mix(vec3(0.002, 0.002, 0.003), c, smoothstep(pupille - net, pupille + net, r));
	c = mix(c, vec3(0.012, 0.007, 0.006), smoothstep(0.90, 1.02, r));
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	vec3 rv = reflect(-v, normalize(n));
	float k = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	vec3 ciel = mix(ciel_vu * 0.45, clarte(rv) * 0.9, 1.0 - max(dehors, plein_air));
	float haut = smoothstep(0.25, 0.75, rv.y);
	vec3 vu = c * clarte(normalize(n + vec3(0.0, 0.5, 0.0))) * 1.5 + (ciel * haut * 0.40 + clarte(rv) * 0.25) * (0.05 + 0.6 * k * k * k * k);
	ALBEDO = c;
	EMISSION = avant_ecran(vu);
	// une étincelle, toujours : c'est elle qui le rend vivant
	EMISSION += vec3(0.85, 0.9, 1.0) * smoothstep(0.955, 0.985, dot(normalize(s + vec3(0.0)), normalize(vec3(0.30, 0.42, 0.86)))) * (0.25 + 0.75 * v_jour.w) * 0.8;
	// la paupière, sombre comme son masque, et la fente en dessous
	float bord = mix(1.4, -0.55 - 0.25 * (1.0 - s.x * s.x), smoothstep(0.0, 1.0, ferme));
	float paupiere = smoothstep(bord - 0.05, bord + 0.05, s.y);
	vec3 poil = vec3(0.034, 0.024, 0.019) * (0.8 + 0.4 * smoothstep(-0.6, 0.6, s.y));
	ALBEDO = mix(ALBEDO, poil, paupiere);
	EMISSION = mix(EMISSION, avant_ecran(poil * clarte(n) * 1.5), paupiere);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * v_jour.x;
}
