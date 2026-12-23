shader_type spatial;
// La langue de Wisti : rose, humide, râpeuse. Une bande plate qui se courbe vers le bout.
render_mode cull_disabled;

uniform float longueur = 0.03;
uniform float depart = 0.1; // angle à la racine (radians, + vers le haut)
uniform float courbe = 0.0; // de combien le bout est tourné (radians)
uniform float sortie = 0.0;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	float s = UV.y;
	// presque droite à la racine, elle se courbe surtout vers le bout
	// pour toucher son nez, elle sort d'abord tout droit, puis seul le bout remonte
	float force = mix(2.0, 5.0, smoothstep(1.0, 2.0, courbe));
	float base = depart - 0.35 * smoothstep(1.0, 2.0, courbe);
	vec3 milieu = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float q = s * (float(i) + 0.5) / 8.0;
		float b = base + courbe * pow(q, force);
		milieu += vec3(0.0, sin(b), cos(b)) * longueur * s / 8.0;
	}
	float a = base + courbe * pow(s, force);
	vec3 avant = vec3(0.0, sin(a), cos(a));
	vec3 haut = vec3(0.0, cos(a), -sin(a));
	float large = 0.0102 * mix(1.0, 0.86, s) * sqrt(max(0.0, 1.0 - pow(s, 5.0)));
	// creusée au milieu, les bords un peu relevés
	float creux = (UV.x * UV.x - 0.35) * 0.0016 * (1.0 - 0.6 * s);
	VERTEX = milieu + vec3(UV.x * large, 0.0, 0.0) + haut * creux;
	NORMAL = normalize(haut - vec3(UV.x * 0.45, 0.0, 0.0) + avant * smoothstep(0.75, 1.0, s) * 0.5);
}

float grain(vec2 p) { return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5); }

void fragment() {
	vec2 p = vec2(v_uv.x * 13.0, v_uv.y * 42.0);
	p.x += 0.5 * mod(floor(p.y), 2.0);
	float papille = smoothstep(0.75, 0.1, length(fract(p) - 0.5) * 1.6) * mix(0.6, 1.0, grain(p));
	vec3 rose = mix(vec3(0.40, 0.115, 0.115), vec3(0.62, 0.235, 0.225), papille);
	rose *= 1.0 - 0.35 * exp(-pow(v_uv.x / 0.10, 2.0)) * (1.0 - v_uv.y);
	ALBEDO = rose * mix(0.22, 1.0, smoothstep(0.0, 0.6, v_uv.y + sortie * 0.35));
	ROUGHNESS = 0.38;
	SPECULAR = 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
