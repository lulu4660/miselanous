shader_type spatial;
// Le sol du quartier : pavés, dalles, terre battue, terreau et herbe se mêlent selon leur relief, comme en vrai.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/dehors/nues.gdshaderinc"
#include "res://shaders/dehors/terrain.gdshaderinc"
#include "res://shaders/dehors/flaques.gdshaderinc"
uniform sampler2D ciel : source_color, filter_linear_mipmap, repeat_enable;
uniform float clair = 1.0;
uniform sampler2D zones : filter_linear_mipmap, repeat_disable;
uniform sampler2D paves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dalles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terreau : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D herbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform sampler2D lampes : filter_linear, repeat_disable;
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
	col = sous_la_neige(mouille(col), 1.0, m);
	// l'eau reste d'abord entre les pavés, puis dans les creux du chemin ; l'herbe et le terreau la boivent
	mediump float eau = 0.0;
	mediump float trempe = 0.0;
	if (flaque > 0.0) {
		mediump float dur = clamp((p[0] + p[1] + p[2]) / s, 0.0, 1.0);
		mediump float creux_ici = textureLod(coup, m * 0.041 + 0.13, 5.5).r * 1.0 + (textureLod(coup, m * 0.16, 4.0).g - 0.5) * 0.8;
		mediump float relief = (a.a * p[0] + b.a * p[1] + c.a * p[2]) / s;
		creux_ici = smoothstep(0.38, 0.78, creux_ici) + 0.34 * (0.5 - relief);
		eau = smoothstep(0.0, 0.10, creux_ici - 1.0 + 0.70 * flaque + 0.05 * d.x) * smoothstep(0.55, 0.9, dur) * (1.0 - temps.w) * (1.0 - air_du_temps.w);
		trempe = dur * max(temps.y, smoothstep(0.1, 0.6, flaque) * 0.6) * (1.0 - temps.w);
		col *= mix(1.0, 0.62, smoothstep(0.0, 0.5, creux_ici - 0.55 + 0.74 * flaque) * dur); // tout autour, c'est trempé
	}
	mediump vec4 l = texture(lumiere, uv + d * 0.0005);
	l.a = texture(lumiere, uv + d * 0.0004 + vent(v_monde, TIME) * 0.00016).a;
	mediump vec3 chat = ombre_des_chats(v_monde);
	mediump float o = chat.y;
	mediump float pose = chat.z;
	mediump float voile = voile_d_air(distance(v_monde, CAMERA_POSITION_WORLD));
	ALBEDO = col * (1.0 - voile);
	v_soleil = plein_soleil(l.a) * mix(0.25, 1.0, pose);
	mediump vec3 eclaire = jour(l.rgb);
	if (reverberes > 0.0) eclaire += sous_les_lampes(texture(lampes, uv + d * 0.0005).r);
	mediump vec3 vu = col * eclaire * ombre_peinte(o) * creux(pose);
	if (trempe > 0.02 && reverberes > 0.0) { // la nuit, la pierre mouillée prend la lumière des réverbères
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
		vec3 r = reflect(-vers, normalize(vec3(d.x * 0.10, 1.0, d.y * 0.10)));
		mediump float lueur = 0.0;
		for (int i = 0; i < 5; i++) {
			vec3 l5 = REVERBERES[i] - v_monde;
			lueur += pow(max(dot(r, normalize(l5)), 0.0), 26.0) / (1.0 + 0.05 * dot(l5, l5));
		}
		vu += FLAMME * reverberes * lueur * trempe * 0.55 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 1.5) * pose * (0.6 + 0.8 * g.b);
	}
	if (eau > 0.0) {
		vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
		vec2 pente = (texture(coup, m * 0.35 + TIME * vec2(0.012, 0.009)).rg - 0.5) * (0.012 + 0.05 * air_du_temps.y);
		if (temps.y > 0.0) pente += ronds(m) * 0.055 * smoothstep(0.0, 0.3, temps.y);
		vec3 r = normalize(reflect(-vers, normalize(vec3(pente.x, 1.0, pente.y))));
		r.y = max(r.y, 0.01);
		vec2 la = place_ciel(r);
		mediump vec3 haut_vu = min(sous_les_nues(textureLod(ciel, la, 1.0).rgb * clair, r, la), vec3(2.0));
		haut_vu = mix(mix(vec3(0.045, 0.060, 0.038) * (0.6 + 0.8 * large.g) * jour_dehors * 0.62, air_dehors.rgb, air_dehors.a * 0.35), haut_vu, cimes(r, m));
		if (reverberes > 0.0) for (int i = 0; i < 5; i++) haut_vu += FLAMME * reverberes * 1.9 * pow(max(dot(r, normalize(REVERBERES[i] - v_monde)), 0.0), 220.0);
		mediump float reflete = 0.26 + 0.74 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 2.2);
		haut_vu *= mix(0.35, 1.0, pose) * (1.0 - 0.94 * chat_dans_l_eau(m + pente * 0.5));
		vu = mix(vu, mix(vu * 0.45, haut_vu, reflete), eau);
		ALBEDO *= 1.0 - eau * 0.75;
	}
	EMISSION = vu * (1.0 - voile) + air_dehors.rgb * voile;
}
void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
