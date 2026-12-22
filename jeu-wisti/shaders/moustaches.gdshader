shader_type spatial;
// Moustaches : jamais plus fines qu'un pixel, sinon elles se cassent en pointillés ; de loin, elles s'assombrissent.
render_mode cull_disabled;
uniform vec3 couleur : source_color = vec3(0.62, 0.60, 0.57);
varying float v_fin;
void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX += NORMAL * max(px * 0.78 - 0.00016, 0.0);
	v_fin = clamp(0.0006 / px, 0.60, 1.0);
}
void fragment() {
	ALBEDO = couleur * v_fin;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
