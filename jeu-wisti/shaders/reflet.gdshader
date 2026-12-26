shader_type spatial;
// La tache de lumière d'un petit miroir : claire au milieu, le bord un peu flou et irisé, jamais tout à fait immobile.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
uniform float force = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	// un miroir de poche n'est pas parfaitement plat : le rond ondule
	float r = length(p) * (1.0 + 0.045 * sin(a * 3.0 + TIME * 1.7) + 0.03 * sin(a * 5.0 - TIME * 2.3) + 0.02 * sin(a * 9.0 + 1.0));
	vec3 bord = vec3(smoothstep(0.70, 0.46, r), smoothstep(0.67, 0.46, r), smoothstep(0.63, 0.45, r));
	float veine = 0.86 + 0.14 * sin(p.x * 9.0 + 2.0 * sin(p.y * 6.0 + TIME * 1.3));
	// de la vraie lumière : elle s'ajoute ; mais sur un tapis déjà clair, c'est sa couleur d'or qui la fait voir
	vec3 coeur = mix(vec3(1.0, 0.70, 0.22), vec3(1.0, 0.95, 0.72), smoothstep(0.62, 0.30, r)) * bord * veine;
	vec3 halo = vec3(1.0, 0.72, 0.30) * 0.16 * pow(max(1.0 - r, 0.0), 1.3);
	ALBEDO = (coeur + halo) * force;
	ALPHA = clamp(bord.g * 0.72 + pow(max(1.0 - r, 0.0), 1.3) * 0.10, 0.0, 1.0) * force;
}
