shader_type spatial;
// Un voile d'air doré, qui part de la porte et suit le soleil. Les petits bois et les feuilles y découpent des rayons.
// UV.x = avancée dans le rayon, UV.y = hauteur dans la porte.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform float force = 0.040;
uniform float bord = 0.08; // de combien il naît en fondu
uniform vec3 tete[2];
uniform vec3 chat[2]; // le voile s'ouvre autour de chacun d'eux, sinon il le couperait net
varying vec3 v_monde;
varying float v_air; // tout ce qui varie doucement : calculé aux points de la grille (lumieres.gd)
// Entre un chat et nous, l'air s'écarte aussi : un voile posé sur lui grisait son noir et le coupait d'un trait.
float devant_lui(vec3 p, vec3 oeil, int c) {
	vec3 r = p - oeil;
	float d = length(r);
	r /= d;
	vec3 a = chat[c] - oeil;
	vec3 b = tete[c] - oeil;
	float loin = min(length(a - r * dot(a, r)), length(b - r * dot(b, r)));
	return mix(smoothstep(0.16, 0.55, loin), 1.0, smoothstep(0.0, 0.25, d - length(a)));
}
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fume = 0.6 + 0.8 * textureLod(coup, v_monde.xy * vec2(0.16, 0.22) + v_monde.z * 0.11 + vec2(TIME * 0.004, -TIME * 0.002), 5.0).r;
	v_air = fume * pow(1.0 - UV.x, 1.2);
}
void fragment() {
	float ici = v_air * smoothstep(0.0, bord, UV.x) * smoothstep(0.0, bord, UV.y) * smoothstep(1.0, 1.0 - bord, UV.y) * smoothstep(0.02, 0.12, v_monde.y)
			* smoothstep(0.20, 0.62, min(distance(v_monde, chat[0]), distance(v_monde, chat[1])));
	ici *= ici > 0.004 ? devant_lui(v_monde, CAMERA_POSITION_WORLD, 0) * devant_lui(v_monde, CAMERA_POSITION_WORLD, 1) : 0.0;
	if (ici > 0.004) ici *= mix(0.06, 1.0, par_les_vitres(v_monde)); // les petits bois et les feuilles y découpent des rayons
	ALBEDO = or_soleil * force * ici;
}
