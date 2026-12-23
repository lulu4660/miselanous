shader_type spatial;
// La lueur d'une lampe dans l'air de la pièce : un rond très doux, toujours tourné vers nous.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 couleur = vec3(0.6, 0.3, 0.1);
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 vers = normalize(CAMERA_POSITION_WORLD - centre);
	vec3 cote = normalize(cross(vec3(0.0, 1.0, 0.0), vers));
	vec3 haut = cross(vers, cote);
	VERTEX = cote * VERTEX.x + haut * VERTEX.y + vers * 0.16; // un peu devant la lampe
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float l = max(1.0 - r, 0.0);
	ALBEDO = couleur * (l * l * 0.16 + l * l * l * l * 0.45 + pow(l, 12.0) * 0.9);
}
