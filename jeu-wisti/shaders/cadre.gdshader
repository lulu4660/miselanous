shader_type canvas_item;
// La pièce, dans son écran aux coins ronds : le grain du papier, et des bords à peine plus denses, comme une aquarelle qui sèche.
render_mode unshaded;
uniform vec2 taille = vec2(1080.0, 1400.0);
uniform vec2 vu = vec2(1080.0, 1400.0); // la part de l'image qui n'est pas sous un panneau
uniform float rayon = 34.0;
uniform float coins = 0.16;
uniform float papier = 0.045;
uniform vec3 lueur = vec3(0.0); // un feu d'artifice : toute la pièce en prend la couleur, un instant
uniform sampler2D grain : filter_linear, repeat_enable; // un hasard par carreau (atelier/interface_grain.py)
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	return textureLod(grain, (i + f * f * (3.0 - 2.0 * f) + 0.5) / vec2(544.0, 800.0), 0.0).r;
}
void fragment() {
	vec2 d = UV * taille / vu - vec2(0.5, 0.48);
	vec3 v = mix(vec3(1.0), vec3(1.0 - coins, 1.0 - coins * 1.1, 1.0 - coins * 0.8), smoothstep(0.34, 0.86, length(d * vec2(0.92, 1.0))));
	vec2 p = UV * taille;
	float g = bruit(p * 0.5) * 0.6 + bruit(p * 0.22 + 7.0) * 0.4;
	vec2 b = max(abs(p - taille * 0.5) - taille * 0.5 + rayon, vec2(0.0));
	COLOR = vec4(texture(TEXTURE, UV).rgb * (1.0 + lueur) * v * (1.0 - papier * g), 1.0 - smoothstep(-0.8, 0.8, length(b) - rayon));
}
