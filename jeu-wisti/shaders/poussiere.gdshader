shader_type spatial;
// Grains de poussière : visibles seulement quand le soleil les touche.
render_mode blend_add, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled;

void vertex() {
	float t = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * t, 0.0), vec4(INV_VIEW_MATRIX[1].xyz * t, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * t, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0);
	ALPHA = smoothstep(1.0, 0.1, r) * 0.55;
}

void light() {
	// vers le soleil, un grain brille bien plus
	float face = 0.25 + 0.75 * pow(clamp(0.5 - 0.5 * dot(VIEW, LIGHT), 0.0, 1.0), 2.0);
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * face * 0.16;
}
