shader_type canvas_item;
// Les sondes : la lumière qui passe en un point de l'air, et d'où elle vient. Ce sont elles qui éclairent les chats et les meubles.
render_mode unshaded, blend_disabled;
#include "res://shaders/rayons/scene.gdshaderinc"
uniform int rayons = 10;
// Une sonde ne reste pas enfermée dans un meuble : elle en sort par le plus court.
vec3 dehors_des_meubles(vec3 p) {
	for (int tour = 0; tour < 2; tour++) {
		for (int i = 0; i < combien; i++) {
			vec4 a = boites[i * 2];
			vec4 b = boites[i * 2 + 1];
			vec3 v = p - a.xyz;
			vec3 q = vec3(v.x * a.w - v.z * b.w, v.y, v.x * b.w + v.z * a.w);
			vec3 e = b.xyz + 0.02 - abs(q);
			if (min(e.x, min(e.y, e.z)) <= 0.0) continue;
			if (e.y < e.x && e.y < e.z && a.y + b.y < plafond - 0.05) q.y = b.y + 0.02;
			else if (e.x < e.z) q.x = sign(q.x) * (b.x + 0.02);
			else q.z = sign(q.z) * (b.z + 0.02);
			p = a.xyz + vec3(q.x * a.w + q.z * b.w, q.y, -q.x * b.w + q.z * a.w);
		}
	}
	return clamp(p, vec3(salle.x + 0.02, 0.01, salle.y + 0.02), vec3(salle.z - 0.02, plafond - 0.02, salle.w - 0.02));
}
void fragment() {
	vec2 t = floor(FRAGCOORD.xy - COIN_SONDES);
	int couleur = int(t.y / SONDES.y);
	vec3 i = vec3(mod(t.x, SONDES.x), mod(t.y, SONDES.y), floor(t.x / SONDES.x));
	vec3 p = dehors_des_meubles(place_de_sonde(i, salle));
	vec3 somme = vec3(0.0);
	mat3 pente = mat3(0.0);
	for (int j = 0; j < rayons; j++) {
		vec3 d = partout(suite(passe * rayons + j));
		vec3 c = voit(p, d, 0.0) / float(rayons);
		somme += c;
		pente += mat3(d * 2.0 * c.r, d * 2.0 * c.g, d * 2.0 * c.b);
	}
	float rien = 0.0;
	directe(p, vec3(0.0), true, somme, pente, rien);
	COLOR = ajoute(FRAGCOORD.xy, vec4(pente[couleur], somme[couleur]));
}
