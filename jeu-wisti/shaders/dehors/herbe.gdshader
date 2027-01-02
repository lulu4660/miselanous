shader_type spatial;
// L'herbe et les fleurs : elles ondulent au vent, et s'écartent quand Wisti passe.
// COLOR = lumière de l'endroit (jour, soleil), INSTANCE_CUSTOM = (case de l'image, hasard, taille, en hauteur).
render_mode unshaded, cull_disabled, alpha_to_coverage, shadows_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform float portee = 9.0;
varying mediump vec3 v_jour;
varying mediump vec3 v_soleil;
varying vec4 v_c; // hauteur dans la plante, brin (1) ou fleur (0), loin, variation du pré
void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y;
	float k = INSTANCE_CUSTOM.x;
	float d = distance(pied, CAMERA_POSITION_WORLD);
	float petit = step(INSTANCE_CUSTOM.z, 0.58);
	float reste = mix(1.0, 1.0 - smoothstep(portee * 0.6, portee, d + INSTANCE_CUSTOM.y * 1.5), petit) * smoothstep(0.12, 0.30, d);
	float brins = step(k, 2.5) + step(6.5, k) * step(k, 7.5);
	VERTEX.xz *= mix(1.0, 1.25, brins);
	VERTEX *= reste * vec3(1.0, mix(1.0, 0.72 + 0.56 * fract(INSTANCE_CUSTOM.y * 5.3), brins) * (1.0 - 0.35 * temps.w), 1.0) * step(temps.w * mix(0.72, 0.90, brins) * petit, fract(INSTANCE_CUSTOM.y * 13.7));
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 w = vent(pied, TIME + INSTANCE_CUSTOM.y);
	float souple = h * h * INSTANCE_CUSTOM.z;
	p.xz += (w * 0.055 + (vec2(INSTANCE_CUSTOM.y, fract(INSTANCE_CUSTOM.y * 7.0)) - 0.5) * 0.22) * souple;
	// son corps couche l'herbe
	vec3 ecart = couche(p.xz, corps_1, ombre_1.z);
	float force = ecart.z * smoothstep(0.0, 0.10, p.y - pied.y) * step(pied.y, 0.15);
	p.xz += ecart.xy * force * 0.06;
	p.y -= force * (p.y - pied.y) * 0.5;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	UV = vec2((mod(k, 8.0) + 0.03 + 0.94 * UV.x) / 8.0, (floor(k / 8.0) + 0.012 + 0.98 * UV.y) * 0.5);
	vec3 v = normalize(p - CAMERA_POSITION_WORLD);
	float contre = pow(clamp(dot(v, vers_soleil), 0.0, 1.0), 2.0);
	v_jour = jour(COLOR.rgb) * 1.05 + pres_des_lampes(pied) * 0.8;
	v_soleil = or_dehors * 2.9 * COLOR.a * COLOR.a * (0.40 + 0.38 * contre);
	v_c = vec4(h, brins, d, textureLod(coup, pied.xz * 0.075, 1.0).b);
}
void fragment() {
	mediump vec4 t = texture(image, UV);
	mediump vec3 c = t.rgb * mix(vec3(1.0), mix(vec3(0.70, 0.84, 0.86), vec3(1.16, 1.02, 0.80), v_c.w), v_c.y);
	c *= mix(0.34, 1.0, smoothstep(0.0, 0.42, v_c.x)) * mix(vec3(1.0), vec3(0.76, 0.80, 0.74), v_c.y);
	if (temps.w > 0.0) c = mix(c, vec3(0.66, 0.72, 0.84), temps.w * max(smoothstep(mix(0.16, 0.62, v_c.y), 0.0, v_c.x) * 0.9, 0.30 * v_c.y)); // la neige s'y accroche
	// des brins de hasard : sans eux, le haut des touffes serait taillé droit
	mediump float brin = texture(coup, vec2(UV.x * 5.0 + v_c.w * 3.7, UV.y * 0.35 + v_c.w)).g - 0.5;
	t.a -= v_c.y * smoothstep(0.8, 2.0, v_c.z) * v_c.x * clamp(0.50 * v_c.x - 3.0 * brin, 0.0, 1.0);
	ALBEDO = dans_l_air(c * (v_jour + v_soleil), v_c.z);
	ALPHA = clamp((t.a - 0.42) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
}
