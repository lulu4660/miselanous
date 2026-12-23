// Lumière calculée une fois pour toutes dans Blender (atelier/piece), gardée en racine de (valeur / 8).
vec3 decode(vec3 c) { return c * c * 8.0; }

// Le corps de Wisti bouche la lumière autour de lui : quelques boules suffisent (xyz monde, w = rayon).
uniform vec4 boules[5];
float ombre_douce(vec3 p) {
	float o = 1.0;
	for (int i = 0; i < 5; i++) {
		vec3 d = boules[i].xyz - p;
		float l = length(d) + 0.0001;
		float r = boules[i].w;
		o *= 1.0 - clamp(d.y / l, 0.0, 1.0) * clamp(r * r / (l * l), 0.0, 1.0) * 0.85;
	}
	return o;
}

// La lampe derrière le fauteuil : sa lumière au sol est cuite elle aussi (transparence de l'image),
// le jeu ne fait qu'en retirer l'ombre de Wisti.
uniform vec3 axe_lampe = vec3(0.0, -1.0, 0.0); // vers où elle regarde, monde
const vec3 CHAUD = vec3(1.0, 0.52, 0.20);
const float COS_CONE = 0.8988; // 26 degrés, comme dans lumieres.gd
uniform float force_lampe = 3.2;
uniform float force_reste = 0.62;
vec3 lampe_au_sol(float a) { return CHAUD * a * a * 8.0 * force_lampe; }
float ombre_lampe(vec3 l, mat4 vue, float reste) {
	float bord = (1.0 + dot(l, normalize(mat3(vue) * axe_lampe))) / (1.0 - COS_CONE);
	return (1.0 - reste) * (1.0 - smoothstep(0.76, 0.90, bord));
}
