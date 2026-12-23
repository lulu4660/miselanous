// Lumière sur un poil noir : la couleur ne compte presque pas, tout est dans le reflet le long du poil.
uniform vec3 racine : source_color = vec3(0.0110, 0.0082, 0.0078);
uniform vec3 pointe : source_color = vec3(0.042, 0.0290, 0.0245);
uniform float brillance = 0.85;
uniform float ambiance = 1.5;
uniform vec3 lueur = vec3(1.02, 0.76, 0.68); // la clarté du soir sur la vraie photo de son poil

// Le soir, c'est le bord éclairé qui dessine un chat noir : bleu du côté de la porte, ambre du côté de la lampe.
uniform float poil_nuit = 4.6;
uniform float poil_lampe = 26.0;
// Le dessus des pattes et du dos reçoit les deux d'aplomb : un poil noir y reste noir, il ne grise pas.
vec3 clarte(bool nuit, vec3 couleur, vec3 n, mat4 vue) {
	float dessus = dot(n, normalize(vue[1].xyz));
	return couleur * (nuit ? poil_nuit : poil_lampe) * mix(1.0, 0.34, smoothstep(0.10, 0.85, dessus));
}
uniform float clair = 1.0; // sur le fauteuil ou le buffet, la pièce est plus sombre qu'au milieu du tapis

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
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, 0.40) * vec3(1.03, 0.97, 0.93);
	c *= 1.0 / (1.0 + 0.35 * dot(c, vec3(0.3, 0.5, 0.2))) * mix(1.0, 0.72, smoothstep(0.55, 1.0, (mat3(inv_vue) * n).y)); // le dessus des pattes reste noir sous la fenêtre
	return c;
}

// Le velours : les milliers de pointes de poils accrochent la lumière douce de la pièce, surtout là où le corps fuit.
// C'est lui qui montre les volumes, avec le brun chaud de ses poils.
uniform float velours = 0.084;
vec3 duvet(vec3 n, vec3 v, mat4 inv_vue) {
	vec3 m = mat3(inv_vue) * n;
	float nv = clamp(dot(n, v), 0.0, 1.0);
	vec3 c = vers_salle(normalize(m + vec3(0.0, 0.35, 0.0)), 1.0);
	c = mix(vec3(dot(c, vec3(0.3, 0.5, 0.2))), c, 0.35);
	return c * vec3(1.0, 0.77, 0.68) * (0.30 + 1.10 * pow(1.0 - nv, 1.6)) * mix(0.30, 1.0, smoothstep(-0.85, 0.15, m.y)) * velours;
}

// Sa tête fait de l'ombre à son cou et à son poitrail (centre monde, w = rayon).
uniform vec4 tete_monde = vec4(0.0, -9.0, 0.0, 0.05);
float sous_la_tete(vec3 monde) {
	vec3 d = tete_monde.xyz - monde;
	float l = length(d) + 0.0001;
	float q = tete_monde.w / l;
	return 1.0 - clamp(d.y / l * 1.25, 0.0, 1.0) * clamp(q * q, 0.0, 1.0) * 0.85;
}

// Du visage au poitrail, la clarté du poil change peu à peu : pas de masque autour de la tête.
float autour_du_visage(vec3 monde) {
	return mix(0.50, 1.0, smoothstep(1.15, 3.0, distance(monde, tete_monde.xyz) / tete_monde.w));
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

// Sous la base de la queue, le pli reste dans l'ombre même quand la queue part sur le côté.
uniform vec3 queue_monde = vec3(0.0, -9.0, 0.0);
float sous_la_queue(vec3 monde) {
	return mix(0.22, 1.0, smoothstep(0.012, 0.036, distance(monde, queue_monde)));
}
