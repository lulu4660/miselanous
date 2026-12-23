shader_type spatial;
// Pelage court et couché : la peau porte le dessin de chaque poil (pelage.png),
// et des couches fines au-dessus donnent l'épaisseur.
// TANGENT = sens du poil, COLOR.b = longueur, COLOR.a = peau nue, UV2.x = type de peau (-1 : dans la bouche).
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage; // les deux faces : dans un pli, la peau se retourne
#include "res://shaders/poil.gdshaderinc"

uniform float couche : hint_range(0.0, 1.0) = 0.0;
uniform float longueur = 0.020;
uniform float epaisseur = 0.15; // le duvet, sous les mèches
uniform sampler2D poils : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0); // xyz monde, w = force
uniform vec3 sens_caresse = vec3(0.0);
uniform float souffle = 0.0;
uniform vec3 ballant = vec3(0.0); // le ventre suit les pas avec un temps de retard
uniform sampler2D peau_photo : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent; // vrai pelage, A = confiance
uniform float photo = 0.0;
uniform float photo_clarte = 1.0;
uniform float gueule = 0.0; // bouche ouverte : on voit le rose

varying vec3 v_sens;
varying vec3 f_sens;
varying float v_long;
varying float v_nue;
varying float v_creux;
varying float v_g;
varying float v_relief;
varying float v_peau;
varying float v_oreille;
varying float v_photo;
varying float f_clos;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
	vec3 sens = normalize(TANGENT + sens_caresse * appui * 1.4);
	v_long = COLOR.b * longueur;
	v_nue = COLOR.a;
	v_creux = mix(0.42, 1.0, smoothstep(0.20, 0.85, COLOR.r)) * sous_la_tete(monde) * autour_du_visage(monde) * entre_cuisses(monde) * sous_la_queue(monde);
	VERTEX += NORMAL * couche * v_long * epaisseur * (1.0 - 0.55 * appui);
	VERTEX += (NORMAL * souffle + ballant) * smoothstep(0.45, 0.65, COLOR.b);
	v_sens = (MODELVIEW_MATRIX * vec4(sens, 0.0)).xyz;
}

void fragment() {
	vec4 b = texture(poils, UV);
	float niv = textureQueryLod(poils, UV).y;
	float h = b.r * (1.0 + 0.10 * niv);
	ALPHA = couche > 0.0 ? clamp((h - couche) / max(fwidth(h) * 0.7, 0.03) + 0.5, 0.0, 1.0) : 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.12;
	if (couche > 0.0 && (!FRONT_FACING || ALPHA < 0.12 || v_long < 0.0008 || b.g < v_nue * 1.1)) discard;
	vec3 n = normalize(NORMAL);
	vec3 t = normalize(v_sens - n * dot(v_sens, n));
	float an = (b.b - 0.5) * 2.2;
	t = normalize(t * cos(an) + cross(n, t) * sin(an) + n * 0.10);
	v_g = b.g;
	v_peau = couche > 0.0 ? 0.0 : smoothstep(0.25, 0.75, v_nue);
	// un poil plus haut que ses voisins prend la lumière, un poil enfoui reste dans l'ombre
	v_relief = mix(mix(0.30, 1.0, smoothstep(0.10, 0.80, max(h, couche))), 0.70, clamp(niv * 0.22, 0.0, 0.6));
	v_oreille = smoothstep(0.5, 0.65, UV2.x) * (1.0 - smoothstep(0.8, 0.9, UV2.x));
	vec3 poil = mix(racine, pointe, v_relief) * mix(0.70, 1.35, b.g);
	vec3 peau = vec3(0.0120, 0.0108, 0.0112);
	peau = mix(peau, vec3(0.115, 0.082, 0.076), smoothstep(0.15, 0.3, UV2.x));
	peau = mix(peau, vec3(0.074, 0.044, 0.040), smoothstep(0.5, 0.65, UV2.x));
	peau = mix(peau, vec3(0.012, 0.010, 0.010), smoothstep(0.85, 0.95, UV2.x));
	// l'intérieur de la bouche : rose sombre et humide, noir au fond
	float bouche = smoothstep(0.2, 0.7, -UV2.x);
	peau = mix(peau, mix(vec3(0.012, 0.008, 0.008), vec3(0.088, 0.026, 0.025), smoothstep(0.02, 0.25, gueule)), bouche);
	ALBEDO = mix(poil, peau, v_peau);
	float occ = mix(0.30, 1.0, v_relief) * v_creux * (FRONT_FACING ? 1.0 : 0.55); // un pli qui montre son envers : même poil, dans l'ombre
	AO = mix(occ, v_creux, v_peau);
	AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = mix(0.80, 0.55, v_peau);
	SPECULAR = mix(0.0, 0.30, v_peau);
	vec3 c = ciel_poil(t, n, VIEW, b.g, INV_VIEW_MATRIX) * mix(0.18, 2.1, b.g * b.g) * occ;
	EMISSION = c * 0.068 * ambiance * clair * brillance * (1.0 - v_peau) + peau * v_peau * v_oreille * 0.16;
	// fermée, la bouche est un trait noir ; ouverte, elle est humide
	ROUGHNESS = mix(ROUGHNESS, mix(1.0, 0.62, smoothstep(0.02, 0.25, gueule)), bouche);
	float clos = bouche * (1.0 - smoothstep(0.02, 0.25, gueule));
	SPECULAR *= 1.0 - clos;
	f_clos = 1.0 - 0.95 * clos;
	AO *= 1.0 - 0.95 * clos;
	EMISSION *= 1.0 - clos;
	vec3 velu = duvet(n, VIEW, INV_VIEW_MATRIX) * mix(0.55, 1.45, b.g) * occ * ambiance * clair * (1.0 - v_peau) * (FRONT_FACING ? 1.0 : 0.3);
	vec4 ph = texture(peau_photo, UV);
	v_photo = ph.a * photo * (1.0 - bouche);
	// les poils se détachent un à un sur la photo, sans changer sa clarté moyenne ; de loin, ils se fondent
	float poilu = 1.0 - clamp(niv * 0.30, 0.0, 0.85);
	vec3 vrai = ph.rgb * photo_clarte * mix(0.90, mix(0.52, 1.10, v_relief) * mix(0.62, 1.55, b.g), poilu);
	ALBEDO = mix(ALBEDO, vrai * 1.15 + poil * 0.16, v_photo); // la tête prend le soleil comme le corps
	EMISSION = mix(EMISSION, vrai * lueur * 0.70 * mix(1.0, clair, 0.6) + EMISSION * 0.22, v_photo);
	EMISSION += velu * (1.0 - 0.55 * v_photo);
	BACKLIGHT = vec3(0.10, 0.035, 0.02) * v_peau * smoothstep(0.5, 0.65, UV2.x) * (1.0 - smoothstep(0.8, 0.9, UV2.x));
	f_sens = t;
}

void light() {
	vec3 lum = clarte(LIGHT_IS_DIRECTIONAL, LIGHT_COLOR, NORMAL, VIEW_MATRIX) * ATTENUATION;
	float nl = dot(NORMAL, LIGHT);
	float enrobe = clamp((nl + 0.08) / 1.08, 0.0, 1.0);
	float tl = dot(f_sens, LIGHT);
	float diff = mix(sqrt(max(0.0, 1.0 - tl * tl)) * enrobe, max(nl, 0.0), v_peau);
	float o = mix(0.35, 1.0, v_relief) * v_creux;
	o = mix(o, 1.0, v_photo);
	DIFFUSE_LIGHT += mix(o, v_creux, v_peau) * diff * mix(0.42, 1.0, v_peau) * lum / PI;
	float d = (v_g - 0.5) * 0.22;
	float net = eclat_poil(f_sens, NORMAL, VIEW, LIGHT, d, 120.0) * 0.0060;
	float large = eclat_poil(f_sens, NORMAL, VIEW, LIGHT, d - 0.10, 16.0) * 0.0018;
	vec3 r = (vec3(0.86, 0.94, 1.06) * net + vec3(1.0, 0.92, 0.86) * large) * enrobe * mix(0.2, 2.0, v_g * v_g) * o * brillance;
	float contre = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * clamp(0.5 - 0.5 * dot(VIEW, LIGHT), 0.0, 1.0);
	// à contre-jour, ce sont les pointes de poils qui s'allument, une à une
	r += vec3(1.0, 0.90, 0.84) * contre * 0.020 * mix(0.10, 2.2, v_g * v_g) * mix(0.25, 1.0, v_relief) * v_creux * smoothstep(-0.35, 0.25, nl);
	vec3 h = normalize(LIGHT + VIEW);
	float mat = pow(max(dot(NORMAL, h), 0.0), 22.0) * mix(0.014, 0.006, v_oreille);
	SPECULAR_LIGHT += mix(r, vec3(mat * v_creux * f_clos), v_peau) * (1.0 - 0.60 * v_photo) * lum;
}
