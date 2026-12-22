shader_type spatial;
// Oeil de Wisti : iris jaune-vert, pupille en fente ou ronde, tache orange dans l'oeil droit.
uniform float pupille : hint_range(0.0, 1.0) = 0.35; // 0 fente, 1 ronde
uniform float tache = 0.0;
uniform float plaisir = 0.0;
uniform sampler2D iris_photo : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent; // vrais iris : gauche | droit
uniform float photo = 0.0;

float hasard(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p = -p; // x vers la droite de l'écran, y vers le haut
	float r = length(p);
	float a = atan(p.y, p.x);
	float ri = r / 0.80;
	float fibres = bruit(vec2(a * 14.0, ri * 3.0)) * 0.55 + bruit(vec2(a * 34.0, ri * 6.0)) * 0.45;
	vec3 dedans = vec3(0.330, 0.240, 0.078);
	vec3 dehors = vec3(0.270, 0.158, 0.040);
	vec3 iris = mix(dedans, dehors, smoothstep(0.35, 0.95, ri));
	float grain = bruit(p * 13.0) * 0.6 + bruit(p * 29.0 + 7.0) * 0.4;
	iris *= mix(0.86, 1.10, fibres) * mix(0.68, 1.26, grain);
	iris = mix(iris, vec3(0.40, 0.30, 0.11), smoothstep(0.25, 0.0, abs(ri - 0.60)) * 0.35);
	float mouchete = smoothstep(0.45, 0.80, bruit(p * 7.0 + 3.0) * 0.7 + bruit(p * 17.0) * 0.3) * smoothstep(0.40, 0.90, ri);
	iris = mix(iris, vec3(0.17, 0.085, 0.022), mouchete * 0.45);
	vec3 vrai = texture(iris_photo, vec2(clamp(UV.x, 0.005, 0.995) * 0.5 + 0.5 * tache, UV.y)).rgb;
	iris = mix(iris, vrai * 0.78, photo);
	float o = smoothstep(0.17, 0.09, length((p - vec2(-0.47, 0.27)) * vec2(1.0, 1.35)) + (fibres - 0.5) * 0.09);
	iris = mix(iris, vec3(0.36, 0.105, 0.012), o * tache * 0.85);
	iris *= 1.0 - smoothstep(0.86, 1.02, ri) * 0.94;
	// pupille
	float l = mix(0.060, 0.56, pupille);
	float h = mix(0.33, 0.58, pupille);
	vec2 q = abs(p) / vec2(l, h);
	float e = pow(q.x, mix(1.25, 2.0, pupille)) + pow(q.y, mix(1.55, 2.0, pupille));
	float noir = smoothstep(1.0 + 0.10, 1.0 - 0.06, e);
	vec3 c = mix(iris, vec3(0.002, 0.003, 0.005), noir);
	c = mix(c, vec3(0.012, 0.009, 0.008), smoothstep(0.99, 1.05, ri));
	// ombre de la paupière supérieure
	c *= mix(1.0, 0.30, smoothstep(0.08, 0.52, p.y));
	c *= mix(0.72, 1.0, smoothstep(-0.65, -0.2, p.y));
	ALBEDO = c;
	ROUGHNESS = 0.05;
	SPECULAR = 0.55;
	// lumière qui traverse l'iris, et reflet de fenêtre
	EMISSION = c * 0.16 * (1.0 - noir);
	vec3 n = normalize(NORMAL);
	vec3 re = reflect(-VIEW, n);
	vec2 w = vec2(re.x + 0.34, re.y - 0.60) / max(re.z + 0.9, 0.2);
	float f = smoothstep(0.20, 0.15, abs(w.x)) * smoothstep(0.24, 0.18, abs(w.y));
	f *= mix(1.0, 0.25, smoothstep(0.02, 0.0, abs(w.x) - 0.004));
	EMISSION += vec3(0.80, 0.88, 1.0) * f * 0.5;
}
