shader_type canvas_item;
// La pièce entière vue du milieu : nette (les yeux des chats), un peu floue (le parquet ciré), très floue et sans ses vitres (leur poil).
render_mode unshaded, blend_disabled;
#include "res://shaders/rayons/scene.gdshaderinc"
uniform vec3 milieu = vec3(0.0, 0.36, 0.0);
vec3 vers_ou(vec2 q) { // le contraire de sur_le_tour()
	float a = q.x * PI2;
	float h = q.y * PI;
	return vec3(sin(a) * sin(h), cos(h), -cos(a) * sin(h));
}
vec3 au_loin(vec3 d, float vitre) {
	vec3 c = voit(milieu, d, vitre);
	for (int i = 0; i < lampes_combien; i++) { // les ampoules elles-mêmes
		vec3 v = lampes[i * 2].xyz - milieu;
		float l = length(v);
		float r = max(lampes[i * 2].w, 0.02);
		float a = acos(clamp(dot(d, v / l), -1.0, 1.0));
		c = max(c, lampes[i * 2 + 1].rgb * (vitre * smoothstep(r / l + 0.012, r / l, a) * min(0.30 / r, 8.0)));
	}
	return c;
}
void fragment() {
	vec2 t = FRAGCOORD.xy;
	vec3 c = vec3(0.0);
	if (t.x < 259.0) {
		c = au_loin(vers_ou((t - COIN_TOUR) / TOUR), 1.0);
	} else {
		bool poil = t.x < 297.0;
		vec3 d = poil ? deplie((t - COIN_MURS) / MURS_VUS) : vers_ou((t - COIN_FLOU) / FLOU_VU);
		float large = poil ? 0.10 : 0.012;
		for (int i = 0; i < 6; i++) {
			vec2 h = suite(passe * 6 + i);
			c += min(au_loin(autour_de(d, vec2(h.x * large, h.y)), poil ? 0.0 : 1.0), vec3(6.0)) / 6.0;
		}
	}
	COLOR = ajoute(FRAGCOORD.xy, vec4(c, 1.0));
}
