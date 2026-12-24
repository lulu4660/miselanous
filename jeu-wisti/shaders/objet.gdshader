shader_type spatial;
// Les petites affaires posées dans la pièce : peintes comme le reste, éclairées par la même lumière que Wisti.
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
uniform vec3 teinte : source_color = vec3(1.0);
uniform float brille = 0.25;
uniform float eau = 0.0;
varying vec3 v_monde;
varying vec3 v_n;
void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_monde = monde;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_feuille = entre_les_feuilles(monde, TIME) * par_les_vitres(monde);
	vec3 sonde = place_sonde(monde);
	v_sr = textureLod(sondes_r, sonde, 0.0);
	v_sv = textureLod(sondes_v, sonde, 0.0);
	v_sb = textureLod(sondes_b, sonde, 0.0);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n = normalize(FRONT_FACING ? v_n : -v_n);
	vec3 g = texture(coup, (v_monde.xz + v_monde.yy * vec2(0.7, 1.0)) * 5.0).rgb;
	vec3 c = COLOR.rgb * teinte * (0.84 + 0.32 * g.b);
	float sol = mix(0.45, 1.0, smoothstep(0.0, 0.035, v_monde.y)); // tout près du sol, la lumière entre moins
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	vec3 r = reflect(-v, n);
	// le reflet de la fenêtre, d'une touche de pinceau
	float f = smoothstep(0.80, 0.97, dot(r, normalize(vec3(-0.35, 0.55, -0.75)) + vec3(0.0)) + (g.g - 0.5) * 0.06);
	float tour = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	ALBEDO = c;
	EMISSION = c * clarte(n) * sol + vec3(0.95, 0.98, 1.0) * clarte(r) * (f * brille + tour * brille * 0.5);
	EMISSION += eau * (0.25 + 0.75 * smoothstep(0.35, 0.95, dot(r, normalize(vec3(-0.3, 0.6, -0.8))))) * vec3(0.55, 0.75, 0.85) * clarte(vec3(0.0, 1.0, 0.0)) * 0.45;
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += OR * 2.9 * v_feuille * smoothstep(-0.05, 0.75, dot(NORMAL, LIGHT)) * ATTENUATION;
}
