shader_type spatial;
// L'eau de l'étang et de la fontaine : le ciel s'y reflète, des rides la parcourent ; dans l'étang, trois poissons.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D rides : filter_linear_mipmap, repeat_enable;
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform vec4 poissons[3]; // x, z, cap, vitesse de nage ; hors de l'étang : aucun
uniform float clair = 1.05; // le ciel, vu dans l'eau
uniform float remous = 1.0;
uniform vec3 fond : source_color = vec3(0.10, 0.27, 0.27);
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 m = v_monde.xz;
	vec3 a = texture(rides, m * 0.45 + vec2(TIME * 0.013, TIME * 0.008)).rgb;
	vec3 b = texture(rides, m * 0.31 - vec2(TIME * 0.009, -TIME * 0.012)).rgb;
	vec2 onde = (vec2(a.r - b.g, a.g - b.r)) * 0.075 * remous;
	vec3 v = normalize(v_monde - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(vec3(onde.x, 1.0, onde.y)));
	r.y = max(r.y, 0.03);
	vec4 l = texture(lumiere, (m - COIN) / ETENDUE);
	vec3 c = fond * (0.75 + 0.5 * a.b);
	for (int i = 0; i < 3; i++) {
		vec2 q = m + onde * 0.35 - poissons[i].xy;
		float s = sin(poissons[i].z);
		float k = cos(poissons[i].z);
		vec2 u = vec2(q.x * k - q.y * s, q.x * s + q.y * k); // u.y : vers l'avant
		u.x += sin(u.y * 16.0 - TIME * 7.0 * poissons[i].w) * 0.018 * smoothstep(0.10, -0.20, u.y);
		float corps = length(vec2(u.x / 0.045, (u.y - 0.02) / 0.15)) - 1.0;
		float queue = max(abs(u.x) - 0.012 - 0.35 * max(-0.10 - u.y, 0.0), max(u.y + 0.10, -0.21 - u.y));
		float dedans = max(smoothstep(0.18, -0.10, corps), smoothstep(0.008, -0.004, queue));
		vec3 robe = mix(vec3(0.92, 0.30, 0.07), vec3(0.95, 0.86, 0.74), smoothstep(0.45, 0.55, textureLod(coup, u * 2.6 + float(i) * 0.37, 2.0).g));
		c = mix(c, robe * 0.8, dedans * 0.85);
	}
	c *= jour(l.rgb) * 1.6 + plein_soleil(l.a) * 0.45 + 0.074 * jour_dehors + pres_des_lampes(v_monde);
	float f = 0.07 + 0.70 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 3.2);
	vec3 haut = textureLod(ciel, place_ciel(normalize(r)), 1.0).rgb * clair;
	c = mix(c, mix(haut, air_dehors.rgb * 1.25, temps.x * 0.85), f); // sous les nuages, elle est grise comme eux
	if (reverberes > 0.0) { // chaque réverbère se reflète en longue traînée
		for (int i = 0; i < 5; i++) {
			vec3 q = REVERBERES[i] - v_monde;
			c += FLAMME * reverberes * 2.2 * pow(max(dot(r, normalize(q)), 0.0), 260.0);
		}
	}
	float eclat = smoothstep(0.62, 0.95, a.r * 0.6 + b.r * 0.6) * (0.25 + 0.75 * l.a);
	ALBEDO = c + or_dehors * eclat * 0.60 * remous;
}
