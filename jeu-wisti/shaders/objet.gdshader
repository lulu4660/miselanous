shader_type spatial;
// Les petites affaires posées dans la pièce : éclairées par la même lumière que Wisti.
render_mode ambient_light_disabled, cull_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
#include "res://shaders/reel.gdshaderinc"
uniform vec3 teinte : source_color = vec3(1.0);
uniform float brille = 0.25;
uniform float eau = 0.0;
uniform float lueur = 0.0; // la lumière passe au travers : les ailes du papillon de nuit
varying vec3 v_monde;
varying vec3 v_n;
void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_monde = monde;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 l_r, l_v, l_b;
	float ici = lit_la_lumiere(monde, l_r, l_v, l_b);
	v_jour = vec4(soleil_ici(monde, TIME), 1.0, 1.0, ici);
	v_sr = l_r;
	v_sv = l_v;
	v_sb = l_b;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n = normalize(FRONT_FACING ? v_n : -v_n);
	vec3 g = texture(coup, (v_monde.xz + v_monde.yy * vec2(0.7, 1.0)) * 5.0).rgb;
	vec3 c = COLOR.rgb * teinte * (0.91 + 0.18 * g.b);
	float sol = mix(0.45, 1.0, smoothstep(0.0, 0.035, v_monde.y)); // tout près du sol, la lumière entre moins
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_monde);
	vec3 r = reflect(-v, n);
	// le reflet de la fenêtre, ou de la lampe : net sur ce qui est verni, large et sourd sur le reste
	float f = pow(max(dot(r, normalize(mix(vec3(-0.35, 0.55, -0.75), lampe_ou - v_monde, step(0.5, lampe.w)))), 0.0), mix(7.0, 70.0, brille)) * mix(0.35, 1.5, brille);
	float tour = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	ALBEDO = c;
	EMISSION = c * clarte(n) * sol + mix(vec3(0.95, 0.98, 1.0), vec3(1.0, 0.86, 0.66), lampe.w) * clarte(r) * (f * brille + tour * brille * 0.5);
	EMISSION += c * lueur + eau * (0.25 + 0.75 * smoothstep(0.35, 0.95, dot(r, normalize(vec3(-0.3, 0.6, -0.8))))) * vec3(0.55, 0.75, 0.85) * clarte(vec3(0.0, 1.0, 0.0)) * 0.45;
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += or_soleil * 2.9 * v_jour.x * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
		SPECULAR_LIGHT += or_soleil * 2.9 * v_jour.x * ATTENUATION * eclat(NORMAL, VIEW, LIGHT, mix(0.75, 0.16, brille));
	}
}
