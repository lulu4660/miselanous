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
