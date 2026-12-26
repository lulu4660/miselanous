shader_type spatial;
// Les filets d'eau de la fontaine.
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D rides : filter_linear_mipmap, repeat_enable;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float t = texture(rides, vec2(UV.x * 0.10 + UV2.x, UV.y * 0.55 - TIME * (0.75 + 0.2 * UV2.x))).r;
	float u = texture(rides, vec2(UV.x * 0.16 + UV2.x * 3.0, UV.y * 0.9 - TIME * 1.1)).g;
	float a = (1.0 - x * x) * (0.28 + 0.75 * max(t, u * 0.7)) * smoothstep(0.0, 0.04, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	ALBEDO = mix(vec3(0.80, 0.98, 1.10), vec3(1.7, 1.6, 1.35), t) * (jour_dehors / vec3(1.62, 1.66, 1.86) + vec3(0.30, 0.18, 0.08) * reverberes);
	ALPHA = clamp(a, 0.0, 0.9);
}
