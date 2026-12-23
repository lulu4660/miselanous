shader_type spatial;
// La fourrure en volume : des mèches couchées dans le sens du poil, une dizaine de poils fins chacune.
// TANGENT = sens du poil, NORMAL = peau, UV = (case de meches.png + travers, avancée),
// UV2 = place sur la peau, COLOR = (teinte de la mèche, V, largeur / 3 mm, creux du corps),
// V < 0.5 : blancheur du poil ; V > 0.5 : flanc soulevé par le souffle.
render_mode blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, alpha_to_coverage;
#include "res://shaders/poil.gdshaderinc"

uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0);
uniform vec3 sens_caresse = vec3(0.0);
uniform float finesse = 1.0; // largeur des mèches : plus grande quand il y en a moins
uniform float souffle = 0.0;
uniform vec3 ballant = vec3(0.0); // le ventre suit les pas avec un temps de retard
uniform sampler2D meches : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D peau_photo : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;
uniform float photo = 0.0;
uniform float photo_clarte = 1.0;

varying vec3 v_sens;
varying vec3 v_cote;
varying vec3 f_sens;
varying vec3 f_norm;
varying vec4 v_c;
varying vec3 v_uv; // travers dans la case, avancée, case
varying float v_fin;
varying float v_occ;
varying vec4 v_ph;
varying float f_ton;
varying float f_prof;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
	float a = UV.y;
	float seul = step(7.0, UV.x);
	// la main couche le poil et l'entraîne
	VERTEX += (sens_caresse * 0.0050 - NORMAL * 0.0028) * appui * a;
	VERTEX += (NORMAL * souffle + ballant) * max(COLOR.g - 0.55, 0.0) / 0.45;
	// la mèche se tourne toujours vers nous, et un poil seul ne devient jamais plus fin qu'un pixel
	vec3 oeil = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX); // le chat n'est jamais agrandi : pas besoin d'inverser
	vec3 vers = oeil - VERTEX;
	float dist = length(vers);
	vec3 c = normalize(cross(TANGENT, vers));
	float px = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float l = COLOR.b * 0.003 * mix(finesse, 1.0 - 0.75 * a, seul);
	float mini = px * mix(1.6, 1.0, seul);
	v_fin = clamp(l / mini, 0.0, 1.0);
	v_fin *= mix(1.0, smoothstep(0.20, 0.55, v_fin), seul); // de loin, un poil seul s'efface au lieu de scintiller
	float u = fract(UV.x);
	v_ph = textureLod(peau_photo, UV2, 1.0) * vec4(vec3(photo_clarte), photo);
	// de face, on laisse voir la peau et son vrai poil ; la mèche ne sort que là où le corps tourne
	float face = dot(normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
	// sur le corps, le pelage est plus fourni : la mèche sort plus tôt que sur la tête
	float sort = 1.0 - smoothstep(0.10, mix(0.50, 0.40, v_ph.a), face);
	sort *= smoothstep(-0.75, -0.45, face);
	sort = COLOR.g > 0.01 && COLOR.g < 0.5 ? 1.0 : sort; // les poils clairs de l'oreille et du menton restent
	v_fin *= sort;
	VERTEX += c * (u - 0.5) * max(l, mini) * step(0.02, sort);
	v_sens = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
	v_cote = (MODELVIEW_MATRIX * vec4(c, 0.0)).xyz;
	v_c = COLOR;
	v_c.g = COLOR.g < 0.5 ? COLOR.g / 0.45 : 0.0;
	v_uv = vec3(u, a, floor(UV.x));
	v_occ = mix(0.42, 1.0, smoothstep(0.20, 0.90, COLOR.a)) * mix(sous_la_tete(monde) * autour_du_visage(monde), 1.0, v_ph.a) * entre_cuisses(monde) * sous_la_queue(monde);
}

void fragment() {
	bool seul = v_uv.z > 6.5;
	vec2 uv = vec2((v_uv.z + v_uv.x) / 8.0, v_uv.y);
	vec4 b = texture(meches, uv);
	float niv = textureQueryLod(meches, uv).x;
	float a = v_uv.y;
	if (seul) {
		b = vec4(v_c.r, v_uv.x, 1.0, 1.0);
		ALPHA = v_fin * (1.0 - smoothstep(0.15, 1.0, a) * 0.85);
	} else {
		// de loin, les poils se fondent : on garde la même densité au lieu de les perdre
		float net = clamp((b.a - 0.5) / max(fwidth(b.a), 0.06) + 0.5, 0.0, 1.0);
		float fondu = clamp(b.a * (1.0 + 0.12 * max(niv, 0.0)), 0.0, 1.0);
		ALPHA = mix(net, fondu, smoothstep(0.5, 2.0, niv)) * smoothstep(0.0, 0.10, a) * v_fin;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.10;
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.0) n = normalize(n - VIEW * dot(n, VIEW) * 1.2);
	vec3 t = normalize(v_sens);
	vec3 cote = normalize(v_cote);
	f_ton = clamp(mix(b.r, v_c.r, 0.30), 0.0, 1.0);
	// chaque poil est rond, et penche un peu à sa façon
	t = normalize(t + cote * (b.r - 0.5) * 0.22);
	n = normalize(n + cote * (b.g - 0.5) * 0.9);
	f_sens = t;
	f_norm = n;
	NORMAL = n;
	// au pied, la lumière ne passe plus
	f_prof = mix(0.30, 1.0, b.b) * mix(0.16, 1.0, smoothstep(0.02, 0.75, a));
	f_prof = mix(f_prof, 0.75, clamp(0.35 + niv * 0.18, 0.0, 0.75)); // jamais plus sombre que la peau qu'il prolonge
	vec3 teinte = mix(racine, pointe, a) * mix(0.60, 1.60, f_ton);
	ALBEDO = mix(teinte, vec3(0.40, 0.385, 0.365), v_c.g);
	AO = f_prof * v_occ;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	EMISSION = ciel_poil(t, n, VIEW, f_ton, INV_VIEW_MATRIX) * mix(0.25, 1.9, f_ton * f_ton) * 0.108 * ambiance * clair * brillance * f_prof * v_occ;
	vec3 velu = duvet(n, VIEW, INV_VIEW_MATRIX) * mix(0.55, 1.45, f_ton) * mix(0.35, 1.0, f_prof) * v_occ * ambiance * clair * 0.80;
	// sur la tête, la mèche prend la couleur de la vraie photo à cet endroit
	float k = v_ph.a * (1.0 - v_c.g);
	vec3 vrai = v_ph.rgb * mix(0.72, 1.32, f_ton) * mix(0.60, 1.05, f_prof);
	ALBEDO = mix(ALBEDO, vrai * 0.90 + teinte * 0.10, k);
	EMISSION = mix(EMISSION, vrai * lueur * 0.66 * mix(1.0, clair, 0.6) + EMISSION * 0.12, k);
	EMISSION += velu * (1.0 - 0.88 * smoothstep(0.02, 0.6, k)); // pas de liseré clair au bord de la joue
}

void light() {
	vec3 lum = clarte(LIGHT_IS_DIRECTIONAL, LIGHT_COLOR, f_norm, VIEW_MATRIX) * ATTENUATION;
	float nl = dot(f_norm, LIGHT);
	float enrobe = clamp((nl + 0.10) / 1.10, 0.0, 1.0);
	float tl = dot(f_sens, LIGHT);
	DIFFUSE_LIGHT += sqrt(max(0.0, 1.0 - tl * tl)) * enrobe * f_prof * 0.45 * lum / PI;
	// deux reflets, comme sur un vrai poil : un blanc net vers la racine, un brun large vers la pointe
	float d = (f_ton - 0.5) * 0.26;
	float net = eclat_poil(f_sens, f_norm, VIEW, LIGHT, d + 0.06, 90.0) * 0.012;
	float large = eclat_poil(f_sens, f_norm, VIEW, LIGHT, d - 0.14, 14.0) * 0.0026;
	// à contre-jour, la lumière traverse les poils du bord
	float contre = pow(clamp(0.5 - 0.5 * dot(VIEW, LIGHT), 0.0, 1.0), 2.0) * pow(1.0 - abs(dot(f_norm, VIEW)), 2.0) * 0.014;
	contre *= (v_uv.z > 6.5 ? 0.35 : 1.0) * (1.0 - 0.92 * smoothstep(0.02, 0.3, v_ph.a));
	vec3 r = vec3(0.88, 0.95, 1.05) * net + vec3(1.0, 0.80, 0.64) * large;
	r = r * enrobe + vec3(1.0, 0.86, 0.76) * contre * 1.7 * smoothstep(-0.45, 0.15, nl);
	SPECULAR_LIGHT += r * mix(0.25, 1.8, f_ton) * f_prof * v_occ * v_fin * brillance * (1.0 - 0.45 * v_ph.a) * lum;
}
