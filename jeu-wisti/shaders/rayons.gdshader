shader_type spatial;
// Un voile d'air doré, qui part de la porte et suit le soleil. Les petits bois et les feuilles y découpent des rayons.
// UV.x = avancée dans le rayon, UV.y = hauteur dans la porte.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform float force = 0.040;
uniform vec3 tete = vec3(0.0, 0.3, 0.0);
uniform vec3 chat = vec3(0.0); // le voile s'ouvre autour de Wisti, sinon il le couperait net
varying vec3 v_monde;
void vertex() { v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// Entre Wisti et nous, l'air s'écarte aussi : un voile posé sur lui grisait son noir et le coupait d'un trait.
float devant_lui(vec3 p, vec3 oeil) {
	vec3 r = p - oeil;
	float d = length(r);
	r /= d;
	vec3 a = chat - oeil;
	vec3 b = tete - oeil;
	float loin = min(length(a - r * dot(a, r)), length(b - r * dot(b, r)));
	return mix(smoothstep(0.16, 0.55, loin), 1.0, smoothstep(0.0, 0.25, d - length(a)));
}
void fragment() {
	float h = 0.03 + UV.y * 2.09;
	float bois = smoothstep(0.0, 0.05, min(min(abs(h - 0.62), abs(h - 1.13)), abs(h - 1.64)));
	float fume = 0.6 + 0.8 * textureLod(coup, v_monde.xy * vec2(0.16, 0.22) + v_monde.z * 0.11 + vec2(TIME * 0.004, -TIME * 0.002), 5.0).r;
	float loin = pow(1.0 - UV.x, 1.2) * smoothstep(0.0, 0.08, UV.x);
	float bord = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	ALBEDO = OR * force * fume * loin * bord * mix(0.25, 1.0, bois) * entre_les_feuilles(v_monde, TIME)
			* smoothstep(0.02, 0.12, v_monde.y) * smoothstep(0.20, 0.62, distance(v_monde, chat)) * devant_lui(v_monde, CAMERA_POSITION_WORLD);
}
