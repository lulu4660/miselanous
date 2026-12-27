shader_type spatial;
// Le sol du quartier : pavés, dalles, terre battue, terreau et herbe se mêlent selon leur relief, comme en vrai.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform sampler2D zones : filter_linear_mipmap, repeat_disable;
uniform sampler2D paves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dalles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terreau : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D herbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform sampler2D lampes : filter_linear, repeat_disable;
uniform vec3 pattes[PATTES]; // le pied, puis le haut, des quatre pattes ; la queue ; les poignets
varying vec3 v_monde;
varying mediump vec3 v_soleil;
void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vers_soleil; // ainsi le moteur ne décale pas l'ombre : elle part de la patte
}
void fragment() {
	vec2 m = v_monde.xz;
	vec2 uv = (m - COIN) / ETENDUE;
	mediump vec3 g = texture(coup, m * 1.7).rgb;
	mediump vec3 large = textureLod(coup, m * 0.075, 1.0).rgb;
	mediump vec2 d = g.rg - 0.5;
	mediump vec4 w = textureLod(zones, uv + d * 0.0016 + (large.rg - 0.5) * 0.0018, 0.0);
	mediump float reste = clamp(1.0 - max(max(w.r, w.g), max(w.b, w.a)), 0.0, 1.0);
	// en plein milieu des pavés, l'herbe ne perce pas : on ne lit que les matières qui peuvent affleurer ici
	// (là où l'une s'arrête d'être lue, elle ne pèse déjà plus rien : aucune couture)
	mediump float gagne = max(max(max(w.r * 1.15, w.g * 1.05), max(w.b, w.a * 0.95)), reste) - 0.10;
	mediump vec4 a = vec4(0.0);
	mediump vec4 b = vec4(0.0);
	mediump vec4 c = vec4(0.0);
	mediump vec4 e = vec4(0.0);
	mediump vec4 f = vec4(0.0);
	if (w.r * 1.15 + 0.22 >= gagne) a = texture(paves, m / 2.0);
	if (w.g * 1.05 + 0.22 >= gagne) b = texture(dalles, m / 3.0);
	if (w.b + 0.25 >= gagne) c = texture(terre, m / 2.0);
	if (w.a * 0.95 + 0.20 >= gagne) e = texture(terreau, m / 2.0);
	if (reste + 0.42 >= gagne) f = texture(herbe, m / 2.5);
	mediump float p[5];
	p[0] = w.r * 1.15 + a.a * 0.22;
	p[1] = w.g * 1.05 + b.a * 0.22;
	p[2] = w.b + c.a * 0.25;
	p[3] = w.a * 0.95 + e.a * 0.2;
	p[4] = reste + f.a * 0.42;
	mediump float haut = max(max(max(p[0], p[1]), max(p[2], p[3])), p[4]) - 0.10;
	mediump float s = 0.0;
	for (int i = 0; i < 5; i++) { p[i] = max(p[i] - haut, 0.0); s += p[i]; }
	mediump vec3 col = (a.rgb * p[0] + b.rgb * p[1] + c.rgb * p[2] + e.rgb * p[3] + f.rgb * mix(vec3(0.86, 0.90, 0.92), vec3(1.16, 1.09, 0.88), large.b) * p[4]) / s;
	col *= (0.93 + 0.14 * g.b) * mix(vec3(0.94, 0.95, 1.02), vec3(1.06, 1.03, 0.96), large.r);
	mediump vec4 l = texture(lumiere, uv + d * 0.0005);
	l.a = texture(lumiere, uv + d * 0.0004 + vent(v_monde, TIME) * 0.00016).a;
	mediump float o = 1.0;
	mediump float pose = 1.0;
	if (distance(m, boules[1].xz) < 1.3) {
		o = ombre_douce(v_monde);
		pose = contact(v_monde, pattes);
	}
	mediump float voile = voile_d_air(distance(v_monde, CAMERA_POSITION_WORLD));
	ALBEDO = col * (1.0 - voile);
	v_soleil = plein_soleil(l.a) * mix(0.25, 1.0, pose);
	mediump vec3 eclaire = jour(l.rgb);
	if (reverberes > 0.0) eclaire += sous_les_lampes(texture(lampes, uv + d * 0.0005).r);
	EMISSION = col * eclaire * ombre_peinte(o) * creux(pose) * (1.0 - voile) + air_dehors.rgb * voile;
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
