shader_type spatial;
// Feuilles et rideaux : la lumière les traverse (calculée à chaque point), l'air les remue.
render_mode unshaded, cull_disabled, alpha_to_coverage;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_enable;
uniform bool rideau = false;
uniform vec4 tire = vec4(0.0); // où il a planté ses griffes, et de combien il tire
uniform vec3 teintes[5]; // ciel, soleil d'or, soleil du matin, soleil de midi, lampes
varying vec3 v_lum;
varying vec3 v_monde;
void vertex() {
	vec3 p = VERTEX;
	float t = TIME;
	if (rideau) { // ils pendent de la tringle : seul le bas voyage
		float bas = pow(clamp((2.35 - p.y) / 2.35, 0.0, 1.0), 1.7);
		float souffle = 0.55 + 0.45 * sin(t * 0.37) * sin(t * 0.23 + 1.0);
		p.z += bas * souffle * (0.030 * sin(t * 0.9 + p.x * 4.0) + 0.012 * sin(t * 1.7 + p.x * 9.0 - p.y * 2.0));
		p.x += bas * souffle * 0.016 * sin(t * 0.8 + p.y * 1.5);
		if (tire.w > 0.0) { // les plis filent vers ses griffes, d'en haut comme d'en bas
			float dy = p.y - tire.y;
			float large = 0.10 + 0.30 * abs(dy);
			float dx = p.x - tire.x;
			float prend = tire.w * exp(-dx * dx / (large * large)) * exp(-abs(dy) * (dy > 0.0 ? 1.1 : 2.6));
			p.x -= dx * prend * 0.45;
			p.z += prend * 0.035;
		}
	} else {
		float h = clamp(p.y - 0.28, 0.0, 1.0);
		vec3 q = vec3(sin(t * 1.1 + p.x * 9.0 + p.y * 4.0), 0.6 * sin(t * 1.6 + p.z * 11.0), cos(t * 0.9 + p.z * 8.0 + p.y * 5.0));
		p += q * h * 0.011;
	}
	VERTEX = p;
	v_monde = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	// dans chaque point, combien il reçoit de chaque lumière (racine de valeur / 8) ; leurs couleurs changent avec l'heure
	vec4 q = COLOR * COLOR * 8.0;
	v_lum = (teintes[0] * q.r + teintes[1] * q.g + teintes[2] * q.b + teintes[3] * q.a + teintes[4] * UV2.x * UV2.x * 8.0) * REBONDS;
}
void fragment() {
	vec4 t = texture(image, UV);
	mediump vec3 c = texture(coup, rideau ? v_monde.xy * vec2(1.4, 0.8) : UV * 2.0).rgb;
	if (rideau) {
		t = vec4(vec3(0.95, 0.88, 0.76) * (0.92 + 0.16 * c.b), 1.0);
		t.rgb *= mix(vec3(1.0), vec3(1.02, 0.985, 0.93), c.r);
	}
	mediump vec3 lum = v_lum;
	if (rideau) { // le voile garde ses plis, même en plein soleil
		float f = max(lum.r, max(lum.g, lum.b));
		lum *= min(1.0, (0.55 + 0.62 * (1.0 - exp(-max(f - 0.55, 0.0) * 0.9))) / max(f, 0.001));
		lum *= mix(vec3(1.0), vec3(1.06, 0.98, 0.84), smoothstep(0.5, 1.6, f));
	}
	ALBEDO = t.rgb * lum * mix(0.72, 1.0, entre_les_feuilles(v_monde, TIME));
	ALPHA = clamp((t.a - 0.45) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
}
