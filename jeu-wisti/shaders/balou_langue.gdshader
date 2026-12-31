shader_type spatial;
// La langue de Balou : large, rose, elle passe par-dessus ses dents et pend quand il halète.
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
uniform float sortie = 0.0;
varying vec2 v_uv;
varying vec3 v_monde;

void vertex() {
	v_uv = UV;
	float s = UV.y;
	float l = mix(0.074, 0.135, sortie);
	float tombe = mix(0.05, 2.0, sortie); // passé les dents, elle plie
	vec2 p = vec2(0.0);
	float a = 0.0;
	for (int i = 0; i < 8; i++) {
		float q = s * (float(i) + 0.5) / 8.0;
		a = tombe * smoothstep(0.42, 0.80, q);
		p += vec2(cos(a), -sin(a)) * l * s / 8.0;
	}
	float large = mix(0.0105, mix(0.0105, 0.0190, sortie), smoothstep(0.2, 0.75, s)) * sqrt(max(1.0 - pow(s, 7.0), 0.0));
	vec3 haut = vec3(0.0, cos(a), sin(a));
	VERTEX = vec3(UV.x * large, p.y, p.x) + haut * (UV.x * UV.x * 0.003 - 0.001);
	NORMAL = normalize(haut - vec3(UV.x * 0.5, 0.0, 0.0));
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 r, v, b;
	float ici = lit_la_lumiere(v_monde, r, v, b);
	v_jour = vec4(soleil_ici(v_monde, TIME), 1.0, 1.0, ici);
	v_sr = r;
	v_sv = v;
	v_sb = b;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	vec3 c = vec3(0.52, 0.155, 0.150) * mix(0.72, 1.0, smoothstep(0.0, 0.10, abs(v_uv.x))) * mix(0.45, 1.05, smoothstep(0.1, 0.6, v_uv.y));
	vec3 rv = reflect(-v, n);
	ALBEDO = c;
	EMISSION = avant_ecran(c * clarte(n) + clarte(rv) * 0.05 * smoothstep(0.2, 0.9, rv.y));
}

void light() { DIFFUSE_LIGHT += (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * 0.8 + 0.2) * ATTENUATION * LIGHT_COLOR / PI * v_jour.x; }
