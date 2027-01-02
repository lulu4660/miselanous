// Le vert choisi au catalogue, ramené à ce que renvoie une vraie feuille : plus sombre, moins citron. h : un hasard, aucune branche n'a le même.
mediump vec3 vert_vrai(mediump vec3 c, mediump float h) {
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.88) * 0.60;
	return c * mix(vec3(0.80, 0.92, 0.95), vec3(1.22, 1.08, 0.90), h);
}
// Les verts : une seule couleur choisie donne la feuille à l'ombre, son ton juste, et celle que le jour traverse.
mediump vec3 vert_sombre(mediump vec3 c) { return c * vec3(0.17, 0.20, 0.19); }
mediump vec3 vert_clair(mediump vec3 c) { return c * vec3(1.62, 1.52, 1.30) + vec3(0.035, 0.030, 0.008); }
mediump vec3 vert_peint(mediump vec3 c, mediump float ton) {
	return mix(mix(vert_sombre(c), c, smoothstep(0.02, 0.52, ton)), vert_clair(c), smoothstep(0.45, 0.95, ton) * 0.85);
}
// Chaque feuille a sa nuance (n : bleutée à jaunie) ; celles du dessus, lustrées, prennent un peu la clarté du ciel.
mediump vec3 vert_feuille(mediump vec3 c, mediump float ton, mediump float n) {
	return vert_peint(c * mix(vec3(0.66, 0.86, 1.12), vec3(1.42, 1.14, 0.78), n), ton) + vec3(0.050, 0.056, 0.060) * smoothstep(0.62, 1.0, ton);
}
