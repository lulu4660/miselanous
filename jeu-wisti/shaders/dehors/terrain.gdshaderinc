// Ce qu'il y a par terre dehors, vu de dessus (scripts/maison/terrain.gd) : en rouge, là où l'herbe pousse ; en vert, les creux où l'eau reste.
global uniform sampler2D terrain_ici : filter_linear, repeat_disable;
global uniform vec4 terrain_cadre; // le coin (x, z), puis un sur la taille
global uniform float flaque; // 0 : tout est sec ; 1 : il vient de pleuvoir à verse
vec4 terrain(vec2 m) {
	vec2 q = (m - terrain_cadre.xy) * terrain_cadre.zw;
	vec4 t = textureLod(terrain_ici, clamp(q, 0.005, 0.995), 0.0);
	return q == clamp(q, 0.0, 1.0) ? t : q.y > 1.0 ? vec4(t.r, 0.0, 0.0, 0.0) : vec4(0.0); // sous la maison, quand la vue recule
}
// Combien d'eau ici : l'eau monte du fond du creux vers ses bords. grain : deux hasards, pour un bord qui n'est jamais rond.
mediump float eau_ici(float creux, mediump vec2 grain) {
	return smoothstep(0.0, 0.07, creux + (grain.x - 0.5) * 0.30 + (grain.y - 0.5) * 0.14 - 1.0 + 0.86 * flaque);
}
