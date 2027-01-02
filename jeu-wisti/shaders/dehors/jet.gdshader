shader_type spatial;
// Les filets d'eau de la fontaine.
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://shaders/dehors/dehors.gdshaderinc"
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	// l'eau qui tombe s'étire en filets, clairs sur les bords, presque invisibles au milieu
	float chute = UV.y * (1.0 - 0.35 * UV.y);
	float t = texture(coup, vec2(UV.x * 0.16 + UV2.x, chute * 0.10 - TIME * 0.16)).r;
	float u = texture(coup, vec2(UV.x * 0.42 + UV2.x * 3.0, chute * 0.24 - TIME * 0.31)).g;
	float filet = smoothstep(0.46, 0.74, t * 0.6 + u * 0.5);
	float a = (1.0 - pow(x, 4.0)) * (0.10 + 0.24 * x * x + 0.62 * filet) * smoothstep(0.0, 0.04, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	ALBEDO = mix(vec3(0.62, 0.72, 0.78), vec3(1.25, 1.24, 1.18), filet) * (jour_dehors * 0.62 + or_dehors * 0.20 + vec3(0.30, 0.18, 0.08) * reverberes);
	ALPHA = clamp(a, 0.0, 0.85);
}
