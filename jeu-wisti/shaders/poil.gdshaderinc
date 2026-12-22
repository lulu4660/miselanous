// Lumière sur un poil noir : la couleur ne compte presque pas, tout est dans le reflet le long du poil.
uniform vec3 racine : source_color = vec3(0.0065, 0.0058, 0.0062);
uniform vec3 pointe : source_color = vec3(0.019, 0.0165, 0.0168);
uniform float brillance = 0.62;
uniform float ambiance = 1.0;

float eclat_poil(vec3 t, vec3 n, vec3 v, vec3 l, float decale, float force) {
	vec3 tt = normalize(t + n * decale);
	float th = dot(tt, normalize(l + v));
	return pow(max(0.0, 1.0 - th * th), force * 0.5);
}

// grandes sources douces (ciel, fenêtre, pièce) : ce sont elles qui dessinent un chat noir
vec3 ciel_poil(vec3 t, vec3 n, vec3 v, float g, mat4 vue) {
	vec3 haut = normalize((vue * vec4(-0.10, 1.0, 0.10, 0.0)).xyz);
	vec3 fen = normalize((vue * vec4(-0.80, 0.55, 0.65, 0.0)).xyz);
	vec3 mur = normalize((vue * vec4(0.95, 0.25, 0.10, 0.0)).xyz);
	float d = (g - 0.5) * 0.22;
	vec3 c = vec3(0.78, 0.89, 1.0) * eclat_poil(t, n, v, haut, d, 96.0) * smoothstep(-0.35, 0.75, dot(n, haut)) * 1.05;
	c += vec3(0.95, 0.97, 1.0) * eclat_poil(t, n, v, fen, d, 110.0) * smoothstep(-0.25, 0.80, dot(n, fen)) * 1.0;
	c += vec3(1.0, 0.90, 0.82) * eclat_poil(t, n, v, mur, d, 22.0) * smoothstep(-0.30, 0.80, dot(n, mur)) * 0.22;
	// clarté de la pièce : garde le dessin des poils et le volume dans les parties à l'ombre
	vec3 piece = normalize(v + haut * 0.55);
	c += vec3(0.86, 0.90, 1.0) * eclat_poil(t, n, v, piece, d, 9.0) * (0.35 + 0.65 * smoothstep(-0.2, 0.9, dot(n, haut))) * 0.42;
	c += vec3(1.0, 0.95, 0.94) * (0.60 + 0.40 * dot(n, haut)) * 0.20;
	return c;
}
