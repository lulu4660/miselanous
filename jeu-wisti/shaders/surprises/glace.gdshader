shader_type spatial;
// Le vrai reflet de Wisti, le temps d'une scène : ce que verrait une caméra de l'autre côté de la glace, posé sur le miroir du meuble. Ailleurs qu'où il se reflète, on voit le miroir d'avant.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D image : source_color, filter_linear, repeat_disable;
uniform int glace = 1; // la couleur du meuble qui est un miroir
uniform float force = 0.0;
uniform vec3 eclat; // où brille son clin d'œil
uniform float brille = 0.0;
varying float v_zone;
varying vec3 v_monde;
void vertex() {
	v_zone = COLOR.r;
	VERTEX += NORMAL * 0.0012;
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (int(v_zone * 8.0) != glace) discard;
	vec4 t = texture(image, vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y));
	vec3 c = t.a > 0.004 ? t.rgb / t.a : vec3(0.0);
	float a = smoothstep(0.05, 0.75, t.a) * force;
	c = mix(c, vec3(0.62, 0.74, 0.76), 0.012); // la glace a sa propre teinte
	vec3 d = v_monde - eclat;
	vec2 q = abs(vec2(dot(d, INV_VIEW_MATRIX[0].xyz), dot(d, INV_VIEW_MATRIX[1].xyz))) / (0.052 * max(brille, 0.001));
	float etoile = brille > 0.0 ? smoothstep(1.0, 0.25, sqrt(q.x) + sqrt(q.y)) + 0.7 * smoothstep(0.32, 0.0, length(q)) : 0.0;
	etoile = min(etoile, 1.0) * smoothstep(0.0, 0.3, brille);
	ALBEDO = mix(c, vec3(1.0, 0.95, 0.78) * 1.6, etoile);
	ALPHA = max(a, etoile);
}
