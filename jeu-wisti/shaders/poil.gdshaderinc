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

// La pièce autour de lui (decor/salle.png, floutée d'avance) : à gauche nette, à droite très douce.
uniform sampler2D salle : filter_linear, repeat_disable, hint_default_black;
vec3 vers_salle(vec3 d, float doux) {
	d /= abs(d.x) + abs(d.y) + abs(d.z);
	vec2 p = d.y >= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	p = clamp(p * 0.5 + 0.5, 0.01, 0.99);
	vec3 c = textureLod(salle, vec2((p.x + doux) * 0.5, p.y), 0.0).rgb;
	return c * c * 8.0;
}

// Un poil est un cylindre brillant : il renvoie la pièce autour de son axe.
// C'est ce reflet, et presque rien d'autre, qui dessine un chat noir.
vec3 ciel_poil(vec3 t, vec3 n, vec3 v, float g, mat4 inv_vue) {
	vec3 rond = v - t * dot(t, v);
	rond /= max(length(rond), 0.05);
	vec3 m = normalize(mix(rond, n, 0.60) + t * (g - 0.5) * 0.45);
	vec3 r = mat3(inv_vue) * reflect(-v, m);
	vec3 large = mat3(inv_vue) * normalize(n + m * 0.6);
	float rasant = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 net = vers_salle(r, 0.0) * mix(0.55, 1.0, smoothstep(-0.7, 0.2, r.y)); // vers le bas, son corps cache le sol
	vec3 c = net * (0.35 + 0.9 * dot(net, vec3(0.3, 0.5, 0.2))) * (0.66 + 0.75 * rasant);
	c += vers_salle(large, 1.0) * 0.20;
	// un poil noir ne garde qu'une partie de la couleur de la pièce
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, 0.45) * vec3(0.95, 0.98, 1.05);
	return c;
}

// Sa tête fait de l'ombre à son cou et à son poitrail (centre monde, w = rayon).
uniform vec4 tete_monde = vec4(0.0, -9.0, 0.0, 0.05);
float sous_la_tete(vec3 monde) {
	vec3 d = tete_monde.xyz - monde;
	float l = length(d) + 0.0001;
	float q = tete_monde.w / l;
	return 1.0 - clamp(d.y / l * 1.25, 0.0, 1.0) * clamp(q * q, 0.0, 1.0) * 0.85;
}

// Entre ses cuisses, quand il est assis, la lumière n'entre pas (axe genoux -> talons, monde ; w = force).
uniform vec4 creux_haut = vec4(0.0, -9.0, 0.0, 0.0);
uniform vec3 creux_bas = vec3(0.0, -9.0, 0.0);
float entre_cuisses(vec3 monde) {
	vec3 d = creux_bas - creux_haut.xyz;
	float t = clamp(dot(monde - creux_haut.xyz, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
	float e = distance(monde, creux_haut.xyz + d * t);
	return 1.0 - creux_haut.w * 0.88 * (1.0 - smoothstep(0.034, 0.066, e));
}
