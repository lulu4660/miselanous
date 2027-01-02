// Les verts d'un peintre : une seule couleur choisie donne l'ombre bleutée, le ton juste et la lumière dorée.
mediump vec3 vert_sombre(mediump vec3 c) { return c * vec3(0.19, 0.30, 0.52) + vec3(0.0, 0.004, 0.016); }
mediump vec3 vert_clair(mediump vec3 c) { return c * vec3(1.30, 1.28, 0.78) + vec3(0.17, 0.105, 0.0) * dot(c, vec3(0.9, 1.6, 0.9)); }
mediump vec3 vert_peint(mediump vec3 c, mediump float ton) {
	return mix(mix(vert_sombre(c), c, smoothstep(0.05, 0.50, ton)), vert_clair(c), smoothstep(0.45, 0.95, ton) * 0.85);
}
