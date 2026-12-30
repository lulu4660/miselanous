// Un motif et quatre couleurs (atelier/maison/revetements.py) : le rouge dit clair ou foncé, le vert et le bleu laquelle des quatre.
uniform sampler2D recette : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 couleurs[4] : source_color;
uniform float metres = 1.2; // ce que mesure l'image
mediump vec3 peinture(vec2 uv) {
	mediump vec3 r = texture(recette, uv).rgb;
	return mix(mix(couleurs[0], couleurs[1], r.g), mix(couleurs[2], couleurs[3], r.g), r.b) * (2.0 * r.r);
}
