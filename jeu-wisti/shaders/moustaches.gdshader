shader_type spatial;
// Moustaches : un ruban toujours tourné vers nous, aux bords lissés. Plus fin qu'un pixel, il s'assombrit au lieu de se casser
// en pointillés. Il est dessiné avec les objets pleins : sinon, le flou du fond l'efface. NORMAL = sens du poil, UV = (bord, avancée), UV2 = (demi-largeur en mm, blancheur).
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, alpha_to_coverage;
uniform vec3 couleur : source_color = vec3(0.25, 0.242, 0.23);
varying float v_plein;
varying float v_clair;
varying float v_bord; // part du ruban occupée par le fondu des bords
varying vec3 v_sens;
void vertex() {
	vec3 oeil = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX); // le chat n'est jamais agrandi : pas besoin d'inverser
	vec3 vers = oeil - VERTEX;
	float px = 2.0 * length(vers) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float demi = max(UV2.x * 0.001, 0.00004);
	float large = max(demi, px * 0.5) + px * 0.5; // un pixel de fondu de chaque côté
	v_bord = px / large;
	v_plein = clamp(demi * 2.0 / px, 0.0, 1.0);
	v_clair = UV2.y;
	VERTEX += normalize(cross(NORMAL, vers)) * (UV.x * 2.0 - 1.0) * large;
	v_sens = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = normalize(vers);
}
void fragment() {
	float d = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALPHA = clamp(d / max(v_bord, 0.001), 0.0, 1.0) * mix(0.14, 1.0, v_plein * v_clair) * (1.0 - smoothstep(0.88, 1.0, UV.y));
	ALPHA_SCISSOR_THRESHOLD = 0.10;
	ALBEDO = couleur * mix(0.45, 1.0, smoothstep(0.0, 0.15, UV.y)) * mix(0.30, 1.0, v_plein) * v_clair; // plus sombre à la racine, dans le poil
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * 0.10;
}
void light() {
	float tl = dot(v_sens, LIGHT);
	DIFFUSE_LIGHT += sqrt(max(0.0, 1.0 - tl * tl)) * (LIGHT_IS_DIRECTIONAL ? 1.4 : 7.0) * ATTENUATION * LIGHT_COLOR / PI;
}
