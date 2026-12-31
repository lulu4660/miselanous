shader_type spatial;
// Les prés autour du jardin, jusqu'à l'horizon : la même herbe que la nôtre, sous le grand ciel, qui se fond au loin dans l'air.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/recette.gdshaderinc"
varying vec3 v_monde;
varying mediump vec3 v_clarte;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vers_soleil;
	vec4 r;
	vec4 v;
	vec4 b;
	lit_sondes(vec3((salle_ici.x + salle_ici.z) * 0.5, 2.6, (salle_ici.y + salle_ici.w) * 0.5), r, v, b);
	v_clarte = max(vec3(r.y + r.w, v.y + v.w, b.y + b.w), vec3(0.0)) * REBONDS;
}

void fragment() {
	vec2 m = v_monde.xz;
	float loin = distance(v_monde, CAMERA_POSITION_WORLD);
	mediump vec3 g = texture(coup, m * 1.9).rgb;
	mediump vec3 c = peinture(m / metres + (g.rg - 0.5) * 0.0011) * (0.93 + 0.14 * g.b);
	// de près le gazon, au loin de grandes bandes de prés
	mediump float bande = texture(coup, m * vec2(0.012, 0.031)).b;
	c *= mix(vec3(0.93, 0.94, 1.0), vec3(1.05, 1.02, 0.97), texture(coup, m * 0.23).r);
	c = mix(c, c * mix(vec3(0.72, 0.86, 0.80), vec3(1.42, 1.18, 0.86), bande), smoothstep(3.0, 14.0, loin));
	c = sous_la_neige(givree(c, 1.0, g.b), 1.0, m);
	mediump float voile = voile_d_air(loin);
	ALBEDO = c * (1.0 - voile);
	EMISSION = mix(c * v_clarte, air_dehors.rgb, voile);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += or_soleil * 2.9 * max(vers_soleil.y, 0.0) * ATTENUATION;
}
