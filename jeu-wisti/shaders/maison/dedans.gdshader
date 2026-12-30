shader_type spatial;
// Ce qu'on devine derrière les vitres de la maison : le jour, la pénombre d'une pièce, ses rideaux et le ciel qui se reflète ; le soir, la lampe est allumée.
render_mode unshaded, cull_back;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable;
uniform float clair = 1.4;
uniform float lampe_allumee = 0.0;
uniform vec2 taille = vec2(1.4, 1.3);
varying vec3 v_monde;

void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 vers = normalize(v_monde - CAMERA_POSITION_WORLD);
	vec3 n = vec3(0.0, 0.0, -1.0);
	mediump vec3 g = texture(coup, UV * taille * 1.4).rgb;
	// la pièce est un peu en retrait : son fond glisse quand on bouge
	vec2 m = (UV - 0.5) * taille + vers.xy / max(abs(vers.z), 0.25) * 0.55;
	float sol = -taille.y * 0.5 - 0.1;
	mediump vec3 fond = mix(vec3(0.16, 0.115, 0.085), vec3(0.24, 0.185, 0.14), smoothstep(sol, sol + 2.2, m.y)) * (0.9 + 0.2 * g.b);
	mediump vec3 eclaire = mix(vec3(0.95, 0.46, 0.16), vec3(1.55, 0.98, 0.50), exp(-2.2 * length(m - vec2(0.25, 0.30)))) * (0.92 + 0.16 * g.b);
	mediump vec3 c = mix(fond * jour_dehors * 0.55, eclaire, lampe_allumee);
	float x = abs(UV.x - 0.5) * taille.x; // un voilage de chaque côté
	float bord = taille.x * 0.5 - 0.20 - 0.05 * sin(UV.y * 3.0 + 0.6);
	mediump float pli = 0.5 + 0.5 * sin((x + 0.02 * sin(UV.y * 7.0)) * 95.0);
	mediump vec3 voile = mix(vec3(0.72, 0.66, 0.58), vec3(0.98, 0.94, 0.86), pli);
	c = mix(c, mix(voile * jour_dehors * 0.42, voile * vec3(1.35, 0.92, 0.52), lampe_allumee), smoothstep(bord, bord + 0.02, x));
	vec3 r = reflect(vers, n);
	mediump float k = 1.0 - max(dot(-vers, n), 0.0);
	mediump vec3 vu = textureLod(ciel, place_ciel(vec3(r.x, max(r.y, 0.04), r.z)), 1.5).rgb * clair;
	mediump float trait = smoothstep(0.60, 0.80, sin((UV.x * taille.x + UV.y * taille.y * 0.75) * 7.0 + 0.8)) * 0.5;
	c = mix(c, vu, clamp(0.20 + 0.65 * k * k * k + 0.12 * trait, 0.0, 0.9) * mix(1.0, 0.35, lampe_allumee));
	ALBEDO = c;
}
