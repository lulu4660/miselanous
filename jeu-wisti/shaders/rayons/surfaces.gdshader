shader_type canvas_item;
// Le sol, les murs, le plafond : en chaque point, le ciel par les vitres, les lampes, et ce que renvoie toute la pièce.
render_mode unshaded, blend_disabled;
#include "res://shaders/rayons/scene.gdshaderinc"
uniform int rayons = 8;
void fragment() {
	vec2 t = floor(FRAGCOORD.xy);
	vec3 p;
	vec3 n;
	vec2 large = salle.zw - salle.xy;
	float pas = pas_de(salle);
	if (t.x < 149.0) {
		vec2 q = clamp((t + 0.5 - COIN_SOL) * pas, vec2(0.004), large - 0.004);
		p = vec3(salle.x + q.x, 0.004, salle.y + q.y);
		n = vec3(0.0, 1.0, 0.0);
	} else if (t.x >= 450.0) {
		vec2 q = clamp((t + 0.5 - COIN_PLAFOND) * pas * 4.0, vec2(0.01), large - 0.01);
		p = vec3(salle.x + q.x, plafond - 0.004, salle.y + q.y);
		n = vec3(0.0, -1.0, 0.0);
	} else {
		int k = (t.x >= 300.0 ? 1 : 0) + (t.y >= 55.0 ? 2 : 0);
		vec2 q = (t + 0.5 - coin_mur(k)) * pas;
		q = clamp(q, vec2(0.004), vec2((en_travers(k) ? large.x : large.y) - 0.004, plafond - 0.004));
		n = normale_mur(k);
		p = en_travers(k) ? vec3(salle.x + q.x, q.y, plan_mur(k)) : vec3(plan_mur(k), q.y, salle.y + q.x);
		p += n * 0.004;
	}
	vec3 somme = vec3(0.0);
	for (int i = 0; i < rayons; i++) somme += voit(p, autour_de(n, suite(passe * rayons + i)), 0.0);
	somme /= float(rayons);
	mat3 rien = mat3(0.0);
	float maitre = 0.0;
	directe(p, n, false, somme, rien, maitre);
	COLOR = ajoute(FRAGCOORD.xy, vec4(min(somme, vec3(20.0)), min(maitre, 20.0)));
}
