shader_type canvas_item;
// Le ciel de l'intro : trois couleurs, l'astre et son halo, les étoiles, et un peu de grain comme sur du papier.
render_mode unshaded;
uniform vec2 taille = vec2(1080.0, 2410.0);
uniform vec3 haut : source_color = vec3(0.35, 0.63, 0.88);
uniform vec3 milieu : source_color = vec3(0.65, 0.83, 0.95);
uniform vec3 bas : source_color = vec3(0.89, 0.95, 0.94);
uniform vec3 halo : source_color = vec3(1.0, 0.95, 0.8);
uniform vec2 astre = vec2(0.72, 0.30); // où il est, en parts de l'écran
uniform float etoiles = 0.0;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float y = UV.y / 0.62;
	vec3 c = mix(haut, milieu, smoothstep(0.0, 0.58, y));
	c = mix(c, bas, smoothstep(0.5, 1.0, y));
	vec2 p = UV * taille;
	float d = length(p - astre * taille) / taille.x;
	c = mix(c, halo, 0.55 * exp(-d * d * 14.0) + 0.25 * exp(-d * 3.2));
	if (etoiles > 0.0) {
		vec2 g = p / 58.0;
		vec2 n = floor(g);
		float h = hasard(n);
		vec2 la = fract(g) - 0.5 - 0.35 * (vec2(hasard(n + 3.1), hasard(n + 7.7)) * 2.0 - 1.0);
		float brille = 0.65 + 0.35 * sin(TIME * (0.8 + 2.0 * h) + h * 40.0);
		float t = step(0.62, h) * smoothstep(0.075 * h, 0.0, length(la)) * brille;
		c += vec3(1.0, 0.95, 0.85) * t * etoiles * smoothstep(1.0, 0.45, y);
	}
	c += (hasard(floor(p / 2.0)) - 0.5) * 0.012;
	COLOR = vec4(c, 1.0);
}
