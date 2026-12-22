shader_type spatial;
// Pelage court : une peau opaque puis des couches fines où seuls les brins restent.
// TANGENT = sens du poil, COLOR.b = longueur, COLOR.a = peau nue. UV2.x = type de peau.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform float couche : hint_range(0.0, 1.0) = 0.0;
uniform float longueur = 0.020;
uniform float densite = 17.0;
uniform sampler2D brins : filter_linear_mipmap, repeat_enable;
uniform vec3 racine : source_color = vec3(0.026, 0.021, 0.020);
uniform vec3 pointe : source_color = vec3(0.066, 0.052, 0.047);
uniform vec4 main_caresse = vec4(0.0, -9.0, 0.0, 0.0); // xyz monde, w = force
uniform vec3 sens_caresse = vec3(0.0);
uniform float souffle = 0.0;

varying vec3 v_brin;
varying float v_long;
varying float v_nue;
varying float v_eclat;
varying float v_creux;

void vertex() {
	vec3 sens = TANGENT;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float appui = main_caresse.w * smoothstep(0.075, 0.015, distance(monde, main_caresse.xyz));
	sens = normalize(sens + sens_caresse * appui * 1.4 + vec3(0.0, -0.12, 0.0));
	v_long = COLOR.b * longueur;
	v_nue = COLOR.a;
	v_creux = mix(0.26, 1.0, smoothstep(0.165, 0.24, 1.0 - UV2.y));
	float h = couche;
	float leve = h * (0.82 - 0.36 * h) * (1.0 - 0.6 * appui);
	VERTEX += (NORMAL * leve + sens * h * (0.38 + 0.62 * h)) * v_long;
	VERTEX += NORMAL * souffle * smoothstep(0.45, 0.65, COLOR.b);
	v_brin = (MODELVIEW_MATRIX * vec4(normalize(NORMAL * (1.0 - 0.75 * h) + sens * (0.8 + 1.1 * h)), 0.0)).xyz;
}

void fragment() {
	vec4 b = texture(brins, UV * densite);
	float gros = texture(brins, UV * densite * 0.13).b;
	float nue = v_nue;
	v_eclat = mix(0.25, 1.9, b.g * b.g) * mix(0.6, 1.4, gros);
	if (couche > 0.0) {
		if (v_long < 0.0006 || b.r < couche * mix(0.92, 1.08, gros) || b.g < nue * 1.15) discard;
	}
	vec3 poil = mix(racine, pointe, couche * couche * mix(0.55, 1.25, b.g));
	poil *= mix(0.75, 1.2, gros);
	// peaux : truffe, coussinets, intérieur d'oreille, bord de paupière
	vec3 peau = vec3(0.0085, 0.0075, 0.0080);
	peau = mix(peau, vec3(0.115, 0.078, 0.070), smoothstep(0.15, 0.3, UV2.x));
	peau = mix(peau, vec3(0.027, 0.0145, 0.0115), smoothstep(0.5, 0.65, UV2.x));
	peau = mix(peau, vec3(0.004, 0.0035, 0.0035), smoothstep(0.85, 0.95, UV2.x));
	float p = couche > 0.0 ? 0.0 : smoothstep(0.03, 0.45, nue);
	ALBEDO = mix(poil, peau, p);
	AO = mix(mix(0.60, 1.0, couche), 1.0, p);
	AO_LIGHT_AFFECT = 0.7;
	ROUGHNESS = mix(0.62, 0.50, p);
	SPECULAR = mix(0.08, 0.28, p);
	// petit relief de la truffe et des coussinets
	RIM = 0.0;
	METALLIC = 0.0;
	BACKLIGHT = vec3(0.10, 0.035, 0.02) * p * smoothstep(0.5, 0.65, UV2.x) * (1.0 - smoothstep(0.8, 0.9, UV2.x));
}

void light() {
	vec3 t = normalize(v_brin + NORMAL * 0.05);
	vec3 h = normalize(LIGHT + VIEW);
	float nue = couche > 0.0 ? 0.0 : smoothstep(0.15, 0.6, v_nue);
	float nl = dot(NORMAL, LIGHT);
	float enrobe = clamp((nl + 0.35) / 1.35, 0.0, 1.0);
	float tl = dot(t, LIGHT);
	float diff = mix(sqrt(max(0.0, 1.0 - tl * tl)) * enrobe, max(nl, 0.0), nue);
	DIFFUSE_LIGHT += v_creux * diff * ATTENUATION * LIGHT_COLOR / PI;
	// deux reflets de brin : un net et froid, un large et brun
	float th = dot(t, h);
	float s = sqrt(max(0.0, 1.0 - th * th));
	float net = pow(s, 80.0) * 0.021;
	float large = pow(s, 12.0) * 0.0040;
	vec3 reflet = vec3(0.92, 0.95, 1.0) * net + vec3(1.0, 0.80, 0.66) * large;
	float contre = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * clamp(0.5 - 0.5 * dot(VIEW, LIGHT), 0.0, 1.0);
	reflet += vec3(1.0, 0.62, 0.38) * contre * 0.07;
	float brillant = pow(max(dot(NORMAL, h), 0.0), 30.0) * 0.028;
	SPECULAR_LIGHT += v_creux * mix(reflet * enrobe * v_eclat * mix(0.25, 1.0, couche), vec3(brillant), nue) * ATTENUATION * LIGHT_COLOR;
}
