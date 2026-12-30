shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D image2 : source_color, filter_linear_mipmap, repeat_disable;
global uniform float melange;
uniform float moitie = 0.0;
uniform bool retourne = false; // vu dans l'autre sens, ce n'est plus le même jardin
uniform float eclat = 1.5; // dehors, il fait bien plus clair
void fragment() {
	// l'herbe et les arbres ondulent à peine
	vec2 uv = UV + vec2(sin(TIME * 0.8 + UV.y * 30.0 + UV.x * 9.0), 0.0) * 0.0011 * smoothstep(0.3, 0.7, UV.y);
	if (retourne) uv.x = 1.0 - uv.x;
	uv.y = (uv.y + moitie) * 0.5;
	vec3 c = texture(image, uv).rgb;
	if (melange > 0.0) c = mix(c, texture(image2, uv).rgb, melange);
	ALBEDO = c * eclat;
}
