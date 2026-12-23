shader_type spatial;
// Parquet : clarté de la pièce cuite, soleil et ombre de Wisti en direct, reflet de la pièce.
render_mode cull_back, diffuse_lambert;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D brillant : filter_linear_mipmap, repeat_enable;
uniform sampler2D lumiere : filter_linear, repeat_disable;
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 m = vec2(v_monde.x + 2.4, 2.6 - v_monde.z);
	vec2 uv = m * 0.62;
	uv.y = 1.0 - uv.y;
	ALBEDO = texture(couleur, uv).rgb;
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = clamp(texture(brillant, uv).r * 0.95, 0.40, 1.0); // assez mat pour que le soleil n'y fasse pas une tache blanche
	SPECULAR = 0.17;
	float o = ombre_douce(v_monde);
	IRRADIANCE = vec4(decode(texture(lumiere, vec2(m.x / 4.8, 1.0 - m.y / 4.6)).rgb) * o, 1.0);
	AO = mix(0.4, 1.0, o);
	AO_LIGHT_AFFECT = 0.0;
}
