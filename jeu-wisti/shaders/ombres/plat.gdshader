shader_type spatial;
// L'ombre d'un chat, telle qu'elle tombe vraiment : chaque point de sa silhouette est projeté sur ce qu'il a sous les pattes, dans l'axe
// de la lumière. On garde de combien elle y sera floue, et la hauteur du corps au-dessus (scripts/ombres.gd).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 cadre = vec4(0.0, 0.0, 0.0, 0.6); // le milieu du carreau de sol (x, z), sa hauteur, 1 / sa taille
uniform vec4 d_ou = vec4(0.0, 1.0, 0.0, -1.0); // la fenêtre ou la lampe, et sa demi-largeur ; moins de 0 : tout droit vers le bas ; moins de -1.5 : c'est l'œil, et l'on projette son reflet
uniform vec4 place = vec4(0.0, 0.0, 1.0, 1.0); // où le ranger dans l'image
varying vec3 v; // place dans le carreau, flou
varying float v_h;
void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(VERTEX + NORMAL * 0.004, 1.0)).xyz;
	float h = max(m.y - cadre.z, 0.0);
	vec2 p = m.xz;
	float flou = h;
	if (d_ou.w >= 0.0) {
		float k = h / max(d_ou.y - m.y, 0.05);
		vec2 e = (m.xz - d_ou.xz) * k;
		p += e * min(1.0, 2.5 / max(length(e), 0.0001));
		flou = d_ou.w * k;
	} else if (d_ou.w < -1.5) p = mix(m.xz, d_ou.xz, h / max(h + d_ou.y - cadre.z, 0.05)); // de l'œil à son image sous le sol
	v = vec3((p - cadre.xy) * cadre.w + 0.5, flou);
	v_h = h;
	vec2 uv = place.xy + v.xy * place.zw;
	POSITION = vec4(uv.x * 2.0 - 1.0, uv.y * 2.0 - 1.0, 1.0 / (1.0 + h * 2.0), 1.0); // le plus près du sol passe devant
}
void fragment() {
	if (min(v.x, v.y) < 0.0 || max(v.x, v.y) > 1.0) discard;
	ALBEDO = vec3(v.z, 1.0, v_h);
}
