shader_type spatial;
// Les touffes de laine du tapis : une petite carte par touffe, tournée vers nous, qui penche à sa façon
// et s'écrase sous Wisti. INSTANCE_CUSTOM = quatre hasards.
render_mode cull_disabled, alpha_to_coverage;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D lumiere : filter_linear, repeat_disable;
uniform sampler2D brins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D laine : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float haut = 0.026;
uniform float large = 0.021;

varying vec3 v_couleur;
varying vec3 v_lumiere;
varying vec3 v_lampe;
varying vec2 v_uv;
varying float v_a;
varying vec3 v_n; // la même des deux côtés de la carte

float hasard(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5453); }

vec3 carreau(vec2 sol) {
	float doux = textureLod(brins, sol * 0.9, 2.0).b;
	vec2 id = floor(sol * 5.2 + (doux - 0.5) * 0.12);
	float h = hasard(id);
	if (mod(id.x + id.y, 2.0) < 0.5) return vec3(0.72, 0.62, 0.48);
	return h < 0.35 ? vec3(0.36, 0.25, 0.165) : (h < 0.65 ? vec3(0.17, 0.21, 0.26) : (h < 0.88 ? vec3(0.55, 0.42, 0.29) : vec3(0.42, 0.19, 0.09)));
}

void vertex() {
	vec3 pied = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 h = INSTANCE_CUSTOM;
	float a = UV.y;
	// le poil du tapis se couche par plaques, chaque touffe un peu à sa façon
	vec2 onde = vec2(sin(pied.x * 7.0 + pied.z * 4.0), cos(pied.z * 6.0 - pied.x * 5.0));
	vec2 penche = onde * 0.30 + (h.xy - 0.5) * 0.95;
	// au bord du tapis, la laine retombe et cache la tranche
	vec2 au_bord = smoothstep(vec2(0.82, 0.68), vec2(0.86, 0.72), abs(pied.xz + vec2(0.0, 0.02)));
	penche += sign(pied.xz) * au_bord * 1.6;
	// sous son corps et ses pattes, la laine s'écrase et s'écarte
	float pese = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 d = boules[i].xyz - pied;
		float r = boules[i].w;
		float p = smoothstep(r * 1.25, r * 0.55, length(d.xz)) * smoothstep(r + 0.035, r + 0.004, d.y);
		pese = max(pese, p);
		penche -= normalize(d.xz + 1e-4) * p * 0.8;
	}
	float t = haut * mix(0.78, 1.12, h.z) * (1.0 - 0.62 * pese);
	vec3 axe = normalize(vec3(penche.x * a, 1.0 - 0.75 * max(au_bord.x, au_bord.y) * a, penche.y * a));
	vec3 vers = CAMERA_POSITION_WORLD - pied;
	vec3 cote = normalize(cross(vec3(0.0, 1.0, 0.0), vers) + vec3(h.w - 0.5, 0.0, h.x - 0.5) * length(vers.xz) * 0.8);
	VERTEX = axe * t * a + cote * UV.x * large * mix(0.8, 1.15, h.y);
	NORMAL = normalize(vec3(penche.x * 0.5, 1.0, penche.y * 0.5) + vers / length(vers) * 0.35);
	v_a = a;
	v_n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_uv = vec2((floor(h.w * 3.999) + 0.5 + UV.x * 0.98 * (h.x < 0.5 ? -1.0 : 1.0)) / 4.0, 1.0 - a);
	v_couleur = carreau(pied.xz - vec2(0.0, -0.02)) * mix(0.84, 1.14, h.z);
	vec2 m = vec2(pied.x + 0.90, pied.z + 0.78) / vec2(1.80, 1.52);
	vec4 l = textureLod(lumiere, m, 0.0);
	v_lumiere = decode(l.rgb) * ombre_douce(pied + vec3(0.0, 0.02, 0.0)) * force_reste;
	v_lampe = lampe_au_sol(l.a);
}

void fragment() {
	vec4 b = texture(laine, v_uv);
	float niv = textureQueryLod(laine, v_uv).x;
	ALPHA = mix(clamp((b.a - 0.5) / max(fwidth(b.a), 0.08) + 0.5, 0.0, 1.0), b.a, clamp(niv * 0.5, 0.0, 1.0));
	ALPHA_SCISSOR_THRESHOLD = 0.15;
	float fond = mix(0.16, 1.0, smoothstep(0.05, 0.85, v_a)) * mix(0.55, 1.0, b.b);
	ALBEDO = v_couleur * mix(0.80, 1.18, b.r) * fond;
	NORMAL = normalize(v_n + vec3((b.g - 0.5) * 0.9, 0.0, 0.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	IRRADIANCE = vec4(v_lumiere, 1.0);
	EMISSION = ALBEDO * v_lampe;
}

void light() {
	// la laine laisse passer un peu de lumière : l'ombre d'un brin n'est jamais dure
	float nl = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	else DIFFUSE_LIGHT -= v_lampe * ombre_lampe(LIGHT, VIEW_MATRIX, ATTENUATION);
}
