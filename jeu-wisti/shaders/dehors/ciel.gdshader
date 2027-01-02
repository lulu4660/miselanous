shader_type spatial;
// Le ciel peint, tout autour.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/dehors/nues.gdshaderinc"
uniform float clair = 1.55;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_d;
// La nuit, des étoiles qui scintillent : une par carreau, au hasard, pas toutes aussi vives.
mediump float etoiles(vec2 uv) {
	vec2 q = uv * vec2(190.0, 58.0);
	vec2 i = floor(q);
	vec3 h = fract(sin(vec3(dot(i, vec2(12.99, 78.23)), dot(i, vec2(39.35, 11.14)), dot(i, vec2(73.16, 52.24)))) * 43758.5);
	float r = length((q - i - 0.25 - 0.5 * h.xy) * vec2(1.0, 0.72));
	float vif = h.z * h.z;
	vif *= vif * vif * 1.25;
	return vif * (0.7 + 0.3 * sin(TIME * (1.0 + 2.0 * h.x) + 40.0 * h.y)) * (smoothstep(0.060, 0.015, r) * 1.7 + 0.10 * smoothstep(0.20, 0.0, r)) * smoothstep(0.80, 0.55, uv.y);
}
void vertex() { v_d = VERTEX; }
void fragment() {
	vec3 d = normalize(v_d);
	vec2 uv = place_ciel(d);
	vec2 dx = dFdx(uv);
	dx.x -= round(dx.x); // pas de couture au sud
	vec2 dy = dFdy(uv);
	dy.x -= round(dy.x);
	// l'image est agrandie : chaque touche de pinceau emporte un peu de couleur avec elle, et le flou redevient de la peinture
	mediump vec3 g = texture(coup, uv * vec2(44.0, 9.0)).rgb;
	mediump vec3 c = textureGrad(image, uv + (g.rg - 0.5) * vec2(0.0036, 0.016) * smoothstep(0.34, 0.60, jour_dehors.b), dx, dy).rgb * (0.93 + 0.14 * g.b);
	float s = max(dot(d, vers_soleil), 0.0);
	// les étoiles peintes, trop grosses une fois l'image agrandie, s'effacent devant les vraies
	if (jour_dehors.b < 0.5) c = mix(c, min(c, textureLod(image, uv, 4.5).rgb * 1.3), smoothstep(0.5, 0.34, jour_dehors.b) * smoothstep(0.985, 0.95, s));
	c = max(mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 1.45), vec3(0.0)) * clair;
	if (jour_dehors.b < 0.5) c += etoiles(uv) * smoothstep(0.5, 0.34, jour_dehors.b) * smoothstep(0.16, 0.06, c.g) * (1.0 - temps.x);
	c = sous_les_nues(c, d, uv);
	// autour du soleil, l'air s'embrase : un grand halo doré, et des rayons à peine tremblés, comme brossés
	vec3 a = normalize(cross(vec3(0.0, 1.0, 0.0), vers_soleil));
	float tour = atan(dot(d, cross(vers_soleil, a)), dot(d, a)) / TAU;
	mediump float rais = s > 0.5 ? textureLod(coup, vec2(tour * 2.0, 0.13 + TIME * 0.0006), 3.0).r * textureLod(coup, vec2(tour * 5.0, 0.71 - TIME * 0.0009), 2.0).g : 0.0;
	ALBEDO = c + or_dehors * (1.0 - temps.x) * (1.0 - 0.5 * reverberes) * (pow(s, 6.0) * (0.10 + 0.9 * smoothstep(0.20, 0.42, rais) * pow(s, 8.0) * 0.5) + pow(s, 40.0) * 0.55 + pow(s, 900.0) * 3.2);
}
