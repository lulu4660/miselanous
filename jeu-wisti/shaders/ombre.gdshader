shader_type spatial;
// L'ombre douce d'un petit objet, à la gouache : un violet qui se fond dans le sol.
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform float force = 1.0;
global uniform sampler2D coup : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(UV - 0.5) * 2.0 + (texture(coup, v_monde.xz * 5.0).r - 0.5) * 0.12;
	float o = (1.0 - smoothstep(0.15, 1.0, r)) * force;
	ALBEDO = vec3(0.035, 0.022, 0.045);
	ALPHA = o * 0.72;
}
