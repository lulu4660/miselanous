shader_type spatial;
// Le nœud de fête : un ruban de satin, qui brille le long de ses plis. UV2.x = 1 : le petit cœur du nœud.
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
uniform vec3 teinte : source_color = vec3(0.70, 0.06, 0.13);
varying vec3 v_monde;
varying vec3 v_n;
void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_monde = monde;
	v_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec4 l_r, l_v, l_b;
	float ici = lit_la_lumiere(monde, l_r, l_v, l_b);
	v_jour = vec4(soleil_ici(monde, TIME), 1.0, 1.0, ici);
	v_sr = l_r;
	v_sv = l_v;
	v_sb = l_b;
}
void fragment() {
	vec3 n = normalize(v_n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	if (dot(n, v) < 0.0) {
		n = -n;
		NORMAL = -NORMAL;
	}
	float bord = min(UV.y, 1.0 - UV.y);
	float ourlet = smoothstep(0.0, 0.05, bord);
	vec3 c = teinte * mix(0.72, 1.0, ourlet) * (0.94 + 0.12 * texture(coup, UV * vec2(3.0, 1.2)).b);
	float k = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec3 satin = mix(c, vec3(1.0, 0.86, 0.82), 0.45);
	ALBEDO = c;
	EMISSION = avant_ecran(c * clarte(n) * mix(0.55, 1.0, ourlet) + satin * clarte(r) * smoothstep(0.1, 0.9, clarte(r).g) * (0.05 + 0.5 * k * k * k));
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float eclat = pow(max(dot(normalize(LIGHT + VIEW), NORMAL), 0.0), 18.0) * 0.45;
		DIFFUSE_LIGHT += or_soleil * 1.7 * v_jour.x * ATTENUATION * (smoothstep(-0.10, 0.85, dot(NORMAL, LIGHT)) + eclat);
	} else {
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
