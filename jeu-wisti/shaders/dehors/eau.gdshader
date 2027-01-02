shader_type spatial;
// L'eau de l'étang et de la fontaine : le ciel s'y reflète, des rides la parcourent ; dans l'étang, trois poissons.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform vec4 poissons[3]; // x, z, cap, vitesse de nage ; hors de l'étang : aucun
uniform float clair = 1.05; // le ciel, vu dans l'eau
uniform float remous = 1.0;
uniform vec3 fond : source_color = vec3(0.16, 0.25, 0.21);
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 m = v_monde.xz;
	vec2 onde = textureLod(coup, m * 0.47 + vec2(TIME * 0.021, TIME * 0.013), 4.0).rg - 0.5;
	onde += (textureLod(coup, m * 1.25 - vec2(TIME * 0.019, -TIME * 0.027), 4.0).gr - 0.5) * 0.7;
	onde += (textureLod(coup, m * 2.9 + vec2(TIME * 0.05, -TIME * 0.041), 3.0).rg - 0.5) * 0.35;
	onde *= 0.050 * remous;
	vec3 v = normalize(v_monde - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(vec3(onde.x, 1.0, onde.y)));
	r.y = max(r.y, 0.03);
	vec4 l = texture(lumiere, (m - COIN) / ETENDUE);
	vec3 c = fond * (0.62 + 0.5 * texture(coup, m * 0.9 + onde).b);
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
	c = mix(c, textureLod(ciel, place_ciel(normalize(r)), 3.5).rgb * clair, f);
	if (reverberes > 0.0) { // chaque réverbère se reflète en longue traînée
		for (int i = 0; i < 5; i++) {
			vec3 q = REVERBERES[i] - v_monde;
			c += FLAMME * reverberes * 2.2 * pow(max(dot(r, normalize(q)), 0.0), 260.0);
		}
	}
	c += or_dehors * l.a * l.a * (1.0 - temps.x) * (pow(max(dot(r, vers_soleil), 0.0), 420.0) * 14.0 + pow(max(dot(r, vers_soleil), 0.0), 36.0) * 0.35);
	ALBEDO = c;
}
