shader_type spatial;
// Les fenêtres : un peu de rideau, la pièce sombre derrière, et le ciel peint qui s'y reflète.
render_mode unshaded, cull_back, shadows_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform float clair = 1.2; // le ciel, vu dans la vitre
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_monde;
varying vec3 v_n;
varying mediump vec4 v_jour;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = NORMAL; v_jour = CUSTOM0; }
void fragment() {
	vec3 v = normalize(v_monde - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(v_n));
	r.y = abs(r.y) + 0.12;
	mediump vec3 c = textureLod(ciel, place_ciel(normalize(r)), 1.5).rgb;
	mediump float g = texture(coup, v_monde.xy * 1.3 + v_monde.z).b;
	float x = abs(UV.x - 0.5) * 2.0;
	mediump float rideau = smoothstep(0.42, 0.50, x + 0.18 * (UV.y - 0.5) + 0.06 * (g - 0.5));
	mediump vec3 dedans = mix(vec3(0.055, 0.060, 0.080), vec3(0.62, 0.50, 0.38) * (0.75 + 0.25 * sin(x * 42.0)), rideau * 0.8);
	mediump float f = 0.24 + 0.55 * pow(1.0 - abs(dot(v, v_n)), 3.0);
	mediump vec3 l = jour(v_jour.rgb) + plein_soleil(v_jour.a) * 0.5;
	// la nuit, deux fenêtres sur trois sont allumées (COLOR.r) : on y voit le rideau et la lumière chaude de la pièce
	mediump vec3 chez_eux = vec3(1.0, 0.54, 0.17) * mix(1.5, 0.80, rideau) * (0.86 + 0.14 * sin(x * 42.0) * rideau) * mix(1.12, 0.72, UV.y) * step(0.5, COLOR.r) * reverberes;
	ALBEDO = dans_l_air(dedans * l * (0.9 + 0.2 * g) + chez_eux + c * f * clair, distance(v_monde, CAMERA_POSITION_WORLD));
}
