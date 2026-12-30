// Les verts d'un peintre : une seule couleur choisie donne l'ombre bleutée, le ton juste et la lumière dorée.
mediump vec3 vert_sombre(mediump vec3 c) { return c * vec3(0.24, 0.32, 0.55) + vec3(0.0, 0.004, 0.014); }
mediump vec3 vert_clair(mediump vec3 c) { return c * vec3(1.75, 1.62, 1.35) + vec3(0.24, 0.135, 0.02) * dot(c, vec3(0.9, 1.6, 0.9)); }
mediump vec3 vert_peint(mediump vec3 c, mediump float ton) {
	return mix(mix(vert_sombre(c), c, smoothstep(0.05, 0.50, ton)), vert_clair(c), smoothstep(0.45, 0.95, ton) * 0.85);
}
