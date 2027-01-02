// Ce qui fait vrai : le relief des matières photographiées (atelier/reel), et l'éclat du soleil et des lampes sur ce qui brille.

// La normale n penchée par le relief. p : où l'on est ; uv : où on lit la photo ; pente : vers la droite et vers le bas de la photo.
vec3 releve(vec3 n, vec3 p, vec2 uv, mediump vec2 pente) {
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x;
	vec3 s = a * ux.y + b * uy.y;
	float k = sign(dot(px, a)) / sqrt(max(max(dot(t, t), dot(s, s)), 1e-16));
	return normalize(n - (t * pente.x + s * pente.y) * k);
}

// L'éclat d'une lumière de direction l dans une surface plus ou moins rugueuse, vue de v (microfacettes ; 0,04 : ce que renvoie le verre).
mediump float eclat(vec3 n, vec3 v, vec3 l, mediump float rugueux) {
	vec3 h = normalize(v + l);
	float nh = max(dot(n, h), 0.0);
	float lh = max(dot(l, h), 0.0);
	float a2 = max(rugueux * rugueux, 0.006);
	a2 *= a2;
	float d = nh * nh * (a2 - 1.0) + 1.00001;
	return min(0.04 * a2 / (d * d * max(0.1, lh * lh) * (rugueux * 4.0 + 2.0)), 14.0) * max(dot(n, l), 0.0);
}

// Ce qui arrive sur une surface penchée, par rapport à la même à plat. cote : d'où vient surtout la lumière, et sa part vague (w).
mediump float penche(mediump vec4 cote, vec3 n, vec3 plat) {
	return clamp((cote.w + dot(cote.xyz, n)) / max(cote.w + dot(cote.xyz, plat), 0.02), 0.25, 1.9);
}
