shader_type spatial;
uniform vec3 clair : source_color = vec3(0.93, 0.92, 0.87);
uniform vec3 vert : source_color = vec3(0.66, 0.77, 0.55);
uniform sampler2D brins : filter_linear_mipmap, repeat_enable;
void fragment() {
	float r = fract(UV.x * 4.5);
	float bande = smoothstep(0.0, 0.02, r) * smoothstep(0.52, 0.50, r);
	vec2 t = sin(UV * 900.0);
	ALBEDO = mix(clair, vert, bande) * (0.95 + 0.05 * t.x * t.y);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
