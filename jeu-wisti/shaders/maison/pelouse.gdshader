shader_type spatial;
// Le pré tout autour de la maison quand on la regarde d'en haut : la bande fleurie du jardin
// peint, posée par rangées qui se fondent l'une dans l'autre.
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D image2 : source_color, filter_linear_mipmap, repeat_disable;
uniform float eclat = 1.5;
uniform vec4 bornes = vec4(-2.4, -2.0, 2.4, 2.6); // la pièce : son ombre se pose autour
global uniform float melange;
varying vec3 v_monde;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 rang(sampler2D im, vec2 p, float lod) {
	float k = floor(p.y);
	float u = p.x / 7.0 + fract(sin(k * 12.9898) * 437.585);
	u = abs(fract(u * 0.5) * 2.0 - 1.0);
	float v = fract(p.y);
	if (mod(k, 2.0) > 0.5) v = 1.0 - v;
	return textureLod(im, vec2(u, mix(0.452, 0.494, v)), lod).rgb;
}

void fragment() {
	vec2 p = v_monde.xz / vec2(1.0, 0.62);
	float lod = clamp(log2(length(fwidth(v_monde.xz)) * 220.0), 0.0, 5.0);
	float w = abs(fract(p.y) * 2.0 - 1.0);
	w = smoothstep(0.15, 0.85, w);
	vec3 c = mix(rang(image, p, lod), rang(image, p + vec2(3.1, 0.5), lod), w);
	if (melange > 0.0)
		c = mix(c, mix(rang(image2, p, lod), rang(image2, p + vec2(3.1, 0.5), lod), w), melange);
	vec2 d = max(max(bornes.xy - v_monde.xz, v_monde.xz - bornes.zw), vec2(0.0));
	ALBEDO = c * eclat * (0.94 - 0.50 * exp(-length(d) * 2.6));
}
