shader_type spatial;
// Un rideau : la lumière du dehors le traverse, celle de la pièce le caresse, l'air le remue.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
global uniform vec3 ciel_vu;
uniform sampler2DArray matieres : filter_linear_mipmap_anisotropic, repeat_enable; // la trame du lin
uniform vec3 teinte = vec3(0.90, 0.80, 0.62);
uniform float voit = 0.4; // ce qui passe au travers
uniform vec4 tire = vec4(0.0); // où un chat a planté ses griffes, et de combien il tire
varying vec3 v_monde;
varying vec3 v_n;
varying vec3 v_lum;
varying float v_pli;
void vertex() {
	vec3 p = VERTEX;
	float t = TIME;
	float bas = pow(COLOR.r, 1.7); // il pend de sa tringle : seul le bas voyage
	float souffle = 0.55 + 0.45 * sin(t * 0.37) * sin(t * 0.23 + 1.0);
	p.z += bas * souffle * (0.030 * sin(t * 0.9 + p.x * 4.0) + 0.012 * sin(t * 1.7 + p.x * 9.0 - p.y * 2.0));
	p.x += bas * souffle * 0.016 * sin(t * 0.8 + p.y * 1.5);
	p.z = max(p.z, 0.012);
	if (tire.w > 0.0) { // les plis filent vers ses griffes, d'en haut comme d'en bas
		float dy = p.y - tire.y;
		float large = 0.10 + 0.30 * abs(dy);
		float dx = p.x - tire.x;
		float prend = tire.w * exp(-dx * dx / (large * large)) * exp(-abs(dy) * (dy > 0.0 ? 1.1 : 2.6));
		p.x -= dx * prend * 0.45;
		p.z += prend * 0.035;
	}
	v_monde = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec2 pousse = frole(v_monde) * 0.05;
	p += vec3(pousse.x, 0.0, pousse.y) * mat3(MODEL_MATRIX) * bas; // un chat passe contre lui
	p.z = max(p.z, 0.012);
	VERTEX = p;
	v_monde = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 dedans = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	if (dot(v_n, dedans) < 0.0) v_n = -v_n;
	v_pli = smoothstep(0.045, 0.110, VERTEX.z);
	vec4 r;
	vec4 g;
	vec4 b;
	lit_sondes(v_monde + dedans * 0.12, r, g, b);
	vec3 piece = max(vec3(dot(r.xyz, v_n) + r.w, dot(g.xyz, v_n) + g.w, dot(b.xyz, v_n) + b.w), vec3(r.w, g.w, b.w) * 0.35);
	// derrière lui, le ciel ; et le soleil quand il donne dessus
	float jour = par_les_vitres(v_monde - dedans * 0.02);
	vec3 passe = ciel_vu * 0.055 * voit * smoothstep(0.02, 0.35, v_monde.y) + or_soleil * 1.9 * jour * (0.25 + voit);
	v_lum = piece * REBONDS + passe * mix(vec3(1.0), teinte * 1.25, 0.6);
}
void fragment() {
	mediump vec4 c = texture(matieres, vec3(vec2(v_monde.x + v_monde.z, -v_monde.y) * 3.333, 2.0));
	mediump vec3 t = teinte * (c.b * 2.0 + (c.r + c.g - 1.0) * 0.35) * mix(0.58, 1.06, v_pli);
	mediump vec3 lum = v_lum;
	float f = max(lum.r, max(lum.g, lum.b)); // il garde ses plis, même en plein soleil
	lum *= min(1.0, (0.55 + 0.75 * (1.0 - exp(-max(f - 0.55, 0.0) * 0.8))) / max(f, 0.001));
	ALBEDO = t * lum;
}
