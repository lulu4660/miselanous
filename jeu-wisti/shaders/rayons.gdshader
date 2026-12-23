shader_type spatial;
// Un voile de brume éclairé par la nuit, qui part de la porte et s'efface en descendant.
// UV.x = avancée dans le rayon, UV.y = hauteur dans la porte.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 couleur = vec3(0.20, 0.42, 0.95);
uniform float force = 0.030;
uniform vec3 chat = vec3(0.0); // le voile s'ouvre autour de Wisti, sinon il le couperait net
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hasard(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	// les petits bois de la porte coupent le rayon
	float h = 0.03 + UV.y * 2.09;
	float bois = smoothstep(0.0, 0.05, min(min(abs(h - 0.62), abs(h - 1.13)), abs(h - 1.64)));
	float fume = 0.55 + 0.9 * bruit(v_monde.xy * vec2(2.2, 3.1) + v_monde.z * 1.7 + vec2(TIME * 0.05, -TIME * 0.03));
	float loin = pow(1.0 - UV.x, 1.4) * smoothstep(0.0, 0.10, UV.x);
	float bord = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	ALBEDO = couleur * force * fume * loin * bord * mix(0.25, 1.0, bois) * smoothstep(0.02, 0.12, v_monde.y) * smoothstep(0.20, 0.62, distance(v_monde, chat));
}
