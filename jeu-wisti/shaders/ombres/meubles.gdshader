shader_type spatial;
// L'ombre des meubles sous la grande lampe : chaque triangle est projeté depuis l'ampoule sur le sol ou sur un mur, à sa vraie place. On
// garde de combien l'ombre y sera floue (scripts/maison/abat_jour.gd).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 ampoule = vec4(0.0, 1.0, 0.0, 0.2); // où, et sa demi-largeur
uniform vec3 normale = vec3(0.0, 1.0, 0.0); // du mur (ou du sol) vers la pièce
uniform float loin = 1.0; // de l'ampoule à ce mur
uniform vec3 coin;
uniform vec3 bord_u; // de quoi passer d'un point du mur à sa place, de 0 à 1
uniform vec3 bord_v;
uniform vec4 place = vec4(0.0, 0.0, 1.0, 1.0); // où le ranger dans l'image
varying vec3 v;
void vertex() {
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - ampoule.xyz;
	float w = -dot(m, normale);
	vec3 p = (ampoule.xyz - coin) * w + m * loin; // à multiplier par 1 / w : la carte graphique s'en charge, et coupe ce qui est plus haut que la lampe
	v = vec3(dot(p, bord_u), dot(p, bord_v), w);
	POSITION = vec4((place.xy * 2.0 - 1.0) * w + v.xy * place.zw * 2.0, w - 0.03, w); // le plus près du mur passe devant
}
void fragment() {
	vec2 q = v.xy / v.z;
	if (min(q.x, q.y) < 0.0 || max(q.x, q.y) > 1.0) discard;
	ALBEDO = vec3(ampoule.w * max(loin - v.z, 0.0) / v.z, 1.0, 0.0);
}
