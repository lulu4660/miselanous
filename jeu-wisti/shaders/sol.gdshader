shader_type spatial;
// Parquet ciré : clarté de la pièce cuite, rayon de la nuit et ombres de Wisti en direct, reflet des lampes et de la porte.
render_mode cull_back;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D brillant : filter_linear_mipmap, repeat_enable;
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform sampler2D reflet : filter_linear_mipmap, repeat_enable;
varying vec3 v_monde;
varying vec3 v_lampe;
varying float v_cire;
uniform vec3 pattes[8]; // le pied, puis le haut, des quatre pattes

// La pièce est une boîte : on cherche où le reflet touche ses murs, puis on lit la vue prise au milieu du tapis.
vec3 piece_vers(vec3 p, vec3 r, float flou) {
	vec3 mur = mix(vec3(-2.4, 0.0, -2.0), vec3(2.4, 2.6, 2.6), step(vec3(0.0), r));
	vec3 t = (mur - p) / (r + vec3(1e-5));
	float d = min(t.x, min(t.y, t.z));
	vec3 q = normalize(p + r * d - vec3(0.0, 0.36, 0.0));
	vec2 uv = vec2(atan(q.x, -q.z) / TAU, acos(clamp(q.y, -1.0, 1.0)) / PI);
	return decode(textureLod(reflet, uv, flou).rgb);
}

void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 m = vec2(v_monde.x + 2.4, 2.6 - v_monde.z);
	vec2 uv = m * 0.62;
	uv.y = 1.0 - uv.y;
	vec3 bois = texture(couleur, uv).rgb;
	ALBEDO = bois * bois * 0.35 + bois * 0.62; // un bois ciré, plus profond
	vec3 n = texture(relief, uv).rgb * 2.0 - 1.0;
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	float mat_ = texture(brillant, uv).r;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float o = ombre_douce(v_monde);
	float pose = 1.0;
	for (int i = 0; i < 4; i++) { // là où la patte touche, la lumière n'entre plus
		vec3 d = pattes[i] - v_monde;
		pose *= 1.0 - 0.86 * exp(-dot(d.xz, d.xz) / 0.00075) * smoothstep(0.06, 0.022, d.y);
	}
	o *= pose;
	vec4 l = texture(lumiere, vec2(m.x / 4.8, 1.0 - m.y / 4.6));
	IRRADIANCE = vec4(decode(l.rgb) * o * force_reste, 1.0);
	v_lampe = lampe_au_sol(l.a) * mix(0.45, 1.0, o);
	AO_LIGHT_AFFECT = 0.0;
	// le reflet s'étire vers nous, comme sur un vrai parquet
	vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
	float fresnel = 0.035 + 0.75 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 5.0);
	float flou = mix(2.7, 4.5, clamp(mat_ * 1.5, 0.0, 1.0));
	vec3 r = reflect(-vers, normalize(vec3(n.x * 0.10, 1.0, -n.y * 0.10)));
	r.y = max(r.y, 0.01);
	float e = 0.016 + 0.03 * mat_;
	vec3 c = piece_vers(v_monde, r, flou) * 0.40;
	c += piece_vers(v_monde, normalize(r + vec3(0.0, e, 0.0)), flou) * 0.32;
	c += piece_vers(v_monde, normalize(r + vec3(0.0, e * 2.4, 0.0)), flou + 0.7) * 0.28;
	// Wisti s'y reflète en sombre
	for (int i = 0; i < 5; i++) {
		vec3 d = boules[i].xyz - v_monde;
		float k = max(dot(d, r), 0.0);
		float w = boules[i].w;
		c *= mix(0.12, 1.0, smoothstep(w * 0.60, w * 1.10 + k * 0.10, length(d - r * k)));
	}
	for (int i = 0; i < 4; i++) {
		vec3 a = pattes[i] - v_monde;
		vec3 b = pattes[i + 4] - pattes[i];
		// le point de la patte le plus proche du rayon réfléchi
		float br = dot(b, r);
		float t = clamp((dot(a, r) * br - dot(a, b)) / max(dot(b, b) - br * br, 1e-5), 0.0, 1.0);
		vec3 d = a + b * t;
		float k = max(dot(d, r), 0.0);
		c *= mix(0.12, 1.0, smoothstep(0.008, 0.024 + k * 0.10, length(d - r * k)));
	}
	v_cire = pose * fresnel * mix(1.15, 0.45, clamp(mat_ * 1.4, 0.0, 1.0));
	EMISSION = ALBEDO * v_lampe + c * v_cire;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
		DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
		float h = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
		SPECULAR_LIGHT += pow(h, 90.0) * 1.6 * v_cire * nl * ATTENUATION * LIGHT_COLOR;
	} else {
		DIFFUSE_LIGHT -= v_lampe * ombre_lampe(LIGHT, VIEW_MATRIX, ATTENUATION);
	}
}
