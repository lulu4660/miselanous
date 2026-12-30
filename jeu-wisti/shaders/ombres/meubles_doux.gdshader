shader_type canvas_item;
// Une ampoule sous son abat-jour n'est pas un point : l'ombre du pied de la table est nette contre lui, et fond en s'éloignant. Calculé une
// fois, quand un meuble bouge ; ensuite le sol et les murs n'ont plus qu'à relire.
render_mode unshaded, blend_disabled;
uniform sampler2D plats : filter_linear, repeat_disable;
uniform vec4 places[5];
uniform vec2 tailles[5]; // en mètres
const float TOUR = 2.39996323;
void fragment() {
	int k = UV.y < 0.5 ? 0 : 1 + int(UV.x * 2.0) + 2 * int(UV.y * 4.0 - 2.0);
	vec4 ici = places[k];
	vec2 demi = vec2(0.5) / vec2(textureSize(plats, 0));
	vec2 bas = ici.xy + demi;
	vec2 haut = ici.xy + ici.zw - demi;
	vec2 m = ici.zw / tailles[k];
	vec2 trouve = vec2(0.0);
	for (int i = 0; i < 20; i++) {
		float a = float(i) * TOUR;
		trouve += textureLod(plats, clamp(UV + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 20.0) * 0.20 * m, bas, haut), 0.0).rg;
	}
	float ombre = 0.0;
	if (trouve.y > 0.0) {
		vec2 large = clamp(trouve.x / trouve.y, 0.010, 0.30) * m;
		for (int i = 0; i < 48; i++) {
			float a = float(i) * TOUR;
			ombre += textureLod(plats, clamp(UV + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 48.0) * large, bas, haut), 0.0).g;
		}
	}
	COLOR = vec4(vec3(1.0 - ombre / 48.0), 1.0);
}
