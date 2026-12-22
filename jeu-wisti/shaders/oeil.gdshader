shader_type spatial;
// Oeil de Wisti : ses vrais iris, une cornée bombée devant, et l'ombre des paupières.
uniform float pupille : hint_range(0.0, 1.0) = 0.35; // 0 fente, 1 ronde
uniform float tache = 0.0; // 0 œil gauche, 1 œil droit (petite tache orange)
uniform float ferme = 0.0;
uniform vec3 axe = vec3(0.0, 0.0, 1.0); // direction de la pupille, monde
uniform vec2 angle = vec2(0.0); // rotation de l'œil dans son orbite
uniform sampler2D iris_photo : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent; // vrais iris : gauche | droit
uniform float photo = 0.0;

float hasard(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = -(UV - 0.5) * 2.0; // x vers la droite de l'écran, y vers le haut, pupille au centre
	float r = length(p);
	float a = atan(p.y, p.x);
	float ri = r / 0.86;
	float cote = 1.0 - 2.0 * tache;
	float fibres = bruit(vec2(a * 14.0, ri * 3.0)) * 0.55 + bruit(vec2(a * 34.0, ri * 6.0)) * 0.45;
	float grain = bruit(p * 13.0) * 0.6 + bruit(p * 29.0 + 7.0) * 0.4;
	vec3 iris = mix(vec3(0.330, 0.240, 0.078), vec3(0.270, 0.158, 0.040), smoothstep(0.35, 0.95, ri));
	iris *= mix(0.86, 1.10, fibres) * mix(0.68, 1.26, grain);
	float mouchete = smoothstep(0.45, 0.80, bruit(p * 7.0 + 3.0) * 0.7 + bruit(p * 17.0) * 0.3) * smoothstep(0.40, 0.90, ri);
	iris = mix(iris, vec3(0.17, 0.085, 0.022), mouchete * 0.45);
	vec3 vrai = texture(iris_photo, vec2(clamp(UV.x, 0.005, 0.995) * 0.5 + 0.5 * tache, UV.y)).rgb;
	iris = mix(iris, vrai * 0.68 * mix(0.74, 1.22, grain) * mix(0.90, 1.08, fibres), photo);
	float o = smoothstep(0.17, 0.09, length((p - vec2(-0.47, 0.27)) * vec2(1.0, 1.35)) + (fibres - 0.5) * 0.09);
	iris = mix(iris, vec3(0.30, 0.095, 0.012), o * tache * 0.75);
	iris *= 1.0 - smoothstep(0.80, 1.0, ri) * 0.95; // anneau sombre au bord
	// pupille
	vec2 q = abs(p) / vec2(mix(0.060, 0.56, pupille), mix(0.36, 0.58, pupille));
	float e = pow(q.x, mix(1.25, 2.0, pupille)) + pow(q.y, mix(1.55, 2.0, pupille));
	float noir = smoothstep(1.0 + 0.09, 1.0 - 0.05, e);
	vec3 c = mix(iris, vec3(0.0015, 0.0022, 0.0030), noir);
	// place du point dans l'ouverture des paupières (même amande que le modèle)
	float az = asin(clamp(p.x, -1.0, 1.0)) * cote + angle.x * cote;
	float el = asin(clamp(p.y, -1.0, 1.0)) + angle.y;
	float x = az * 0.9455 + el * 0.3256 + 0.02;
	float y = -az * 0.3256 + el * 0.9455;
	float t = x / 0.9425;
	float haut = 0.576 - ferme * 0.84;
	float bord_haut = haut * pow(max(1.0 - pow(abs(t), 2.7), 0.0), 0.571) - y;
	float bord_bas = y + (0.593 - ferme * 0.42) * pow(max(1.0 - pow(abs(t), 2.7), 0.0), 0.571);
	c *= mix(0.22, 1.0, smoothstep(0.0, 0.34, bord_haut)); // ombre de la paupière du haut
	c *= mix(0.40, 1.0, smoothstep(0.0, 0.13, bord_bas));
	c = mix(c, vec3(0.020, 0.012, 0.009), smoothstep(-0.78, -0.95, t + 0.05 * bruit(p * 9.0))); // coin interne
	ALBEDO = c;
	ROUGHNESS = 0.06;
	SPECULAR = 0.10;
	EMISSION = c * 0.16 * (1.0 - noir);
	// cornée : plus bombée que le globe et centrée sur la pupille, le reflet suit donc le regard
	vec3 ax = normalize((VIEW_MATRIX * vec4(axe, 0.0)).xyz);
	vec3 n = normalize(normalize(NORMAL) - ax * 0.55);
	vec3 re = reflect(-VIEW, n);
	vec2 w = (re.xy - vec2(-0.76, 0.60)) / max(re.z + 0.9, 0.25);
	w.x += w.y * 0.35;
	float f = smoothstep(0.30, 0.13, abs(w.x)) * smoothstep(0.26, 0.12, abs(w.y));
	EMISSION += vec3(0.80, 0.88, 1.0) * f * 0.62 * smoothstep(0.02, 0.10, bord_haut);
}
