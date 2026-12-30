shader_type canvas_item;
// Une fenêtre n'est pas un point : l'ombre est nette là où la patte touche le sol, et s'adoucit avec la distance. On cherche d'abord ce qui
// bouche la lumière autour de ce point, puis on adoucit d'autant (une seule petite image, relue partout dans la pièce).
// R l'ombre de la fenêtre ou de la lampe, V ce que son corps cache du reste de la pièce, B le contact ; rangée du bas : R son reflet.
render_mode unshaded, blend_disabled;
uniform sampler2D plats : filter_linear, repeat_disable; // colonnes : les deux carreaux ; rangées : lumière, dessus, reflet
uniform float taille = 1.7; // un carreau (m)
uniform vec4 corps[10]; // le corps de chacun, en boules, vu depuis le milieu de son carreau, au-dessus de ce qui le porte ; w : leur rayon
const vec2 ROND[12] = vec2[](vec2(0.2041, 0.0000), vec2(-0.2607, 0.2388), vec2(0.0399, -0.4547), vec2(0.3286, 0.4286), vec2(-0.6030, -0.1067), vec2(0.5712, -0.3634), vec2(-0.1911, 0.7107), vec2(-0.3644, -0.7016), vec2(0.7906, 0.2887), vec2(-0.8224, 0.3395), vec2(0.3965, -0.8472), vec2(0.2930, 0.9341)); // douze points en spirale dans un rond
vec3 lit(vec2 q, float col, float rang) {
	vec2 dans = step(abs(q - 0.5), vec2(0.497));
	return textureLod(plats, (vec2(col, rang) + clamp(q, 0.002, 0.998)) / vec2(2.0, 3.0), 0.0).rgb * dans.x * dans.y;
}
void fragment() {
	vec2 t = UV * 2.0;
	float col = floor(t.x);
	vec2 q = fract(t);
	if (t.y > 1.0) {
		vec2 somme = vec2(0.0);
		float large = 0.010 + 0.05 * lit(q, col, 2.0).b;
		for (int i = 0; i < 12; i++) somme += lit(q + ROND[i] * large / taille, col, 2.0).gb;
		COLOR = vec4(somme.x / 12.0, 0.0, 0.0, 1.0);
	} else {
		// là où il n'y a rien autour, rien à calculer : la moitié de l'image s'arrête à ces douze lectures
		float ombre = 0.0;
		vec2 trouve = vec2(0.0);
		for (int i = 0; i < 12; i++) trouve += lit(q + ROND[i] * 0.13 / taille, col, 0.0).rg;
		if (trouve.y > 0.0) {
			float large = clamp(trouve.x / trouve.y, 0.008, 0.16) / taille;
			for (int i = 0; i < 12; i++) ombre += lit(q + ROND[i] * large, col, 0.0).g + lit(q - ROND[i].yx * large * 0.92, col, 0.0).g;
			ombre /= 24.0;
		}
		// ce que son corps cache du plafond et des murs : cinq boules, sans rien relire, donc sans aucune tache
		float reste = 1.0;
		for (int i = 0; i < 5; i++) {
			vec4 c = corps[int(col) * 5 + i];
			vec2 e = (q - 0.5) * taille - c.xz;
			float h = max(c.y, 0.02);
			float k = inversesqrt(dot(e, e) + h * h);
			reste *= 1.0 - min(c.w * c.w * h * k * k * k, 1.0);
		}
		float dessous = 1.0 - reste;
		// et tout contre lui, là où ses pattes et son ventre touchent
		float touche = 0.0;
		if (dessous > 0.03) {
			for (int i = 0; i < 12; i++) {
				vec2 c = lit(q + ROND[i] * 0.040 / taille, col, 1.0).gb;
				touche += c.x * smoothstep(0.060, 0.004, c.y / max(c.x, 0.01));
			}
		}
		COLOR = vec4(ombre, dessous, min(touche / 6.5, 1.0), 1.0);
	}
}
