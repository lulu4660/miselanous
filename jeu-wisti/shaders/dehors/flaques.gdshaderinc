// Ce qu'on voit dans une flaque. À inclure après lumiere_piece.gdshaderinc.
// Les ronds que font les gouttes dans une flaque : de combien l'eau se penche.
vec2 ronds(vec2 m) {
	vec2 s = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = m * (5.5 + 4.0 * float(k)) + 0.37 * float(k);
		vec2 c = floor(q);
		float h = fract(sin(dot(c, vec2(127.1, 311.7))) * 437.58);
		float age = TIME * (0.95 + 0.35 * float(k)) + h;
		float t = fract(age);
		h = fract(h * 91.7 + floor(age) * 0.618);
		vec2 d = q - c - 0.5 - (vec2(h, fract(h * 7.7)) - 0.5) * 0.45;
		float l = length(d) + 0.001;
		s += d / l * sin((l - t * 0.42) * 55.0) * smoothstep(0.11, 0.0, abs(l - t * 0.42)) * (1.0 - t);
	}
	return s;
}
global uniform vec2 reflet_1; // où lire le reflet de chacun dans le parquet
global uniform vec2 reflet_2;
// Les chats s'y reflètent en sombre.
mediump float chat_dans_l_eau(vec2 m) {
	vec2 r1 = (m - reflet_1) / CARREAU + 0.5;
	vec2 r2 = (m - reflet_2) / CARREAU + 0.5;
	mediump float lui = 0.0;
	if (ombre_1.z < 0.05 && r1 == clamp(r1, 0.01, 0.99)) lui = textureLod(ombres_ici, (r1 + vec2(0.0, 1.0)) * 0.5, 0.0).r * ombre_1.w;
	if (ombre_2.z < 0.05 && r2 == clamp(r2, 0.01, 0.99)) lui = max(lui, textureLod(ombres_ici, (r2 + 1.0) * 0.5, 0.0).r * ombre_2.w);
	return lui;
}
// Le bas du ciel est bouché par les arbres, les haies et les maisons d'en face : une ligne de cimes, qui change quand on avance.
mediump float cimes(vec3 r, vec2 m) {
	vec2 q = vec2(atan(r.x, -r.z) * 0.16 + (m.x + m.y) * 0.011, 0.37);
	mediump float h = 0.20 + 0.34 * textureLod(coup, q, 4.5).r + 0.10 * (textureLod(coup, q * 5.3, 3.0).g - 0.5);
	return smoothstep(h - 0.035, h + 0.035, r.y);
}
