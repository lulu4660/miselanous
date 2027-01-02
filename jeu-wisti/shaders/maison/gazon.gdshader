shader_type spatial;
// Les brins d'herbe juste devant nous, un par un. Ce sont toujours les mêmes : ceux qu'on laisse derrière soi repoussent devant.
// INSTANCE_CUSTOM = quatre hasards ; UV = (bord du brin, hauteur) ; UV2 = (son cap, son allure). Plus loin, les touffes de brins.gdshader prennent la suite.
render_mode cull_disabled, ambient_light_disabled, specular_disabled, world_vertex_coords, skip_vertex_transform;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/vert.gdshaderinc"
#include "res://shaders/dehors/terrain.gdshaderinc"
uniform vec3 couleurs[4] : source_color; // celles du sol : l'herbe claire, la foncée, puis deux fleurs
uniform float hauteur = 0.065; // (m)
uniform float cote = 2.4; // le carré qui nous suit (m)
uniform float large = 0.0016; // la moitié d'un brin, au pied (m)
varying mediump vec3 v_c;
varying mediump vec3 v_clarte;
varying mediump float v_soleil;
varying mediump float v_voile;

void vertex() {
	vec4 h = INSTANCE_CUSTOM;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 avant = normalize(-INV_VIEW_MATRIX[2].xz + vec2(0.00001));
	vec2 centre = cam.xz + avant * (cote * 0.5 + 0.30);
	vec2 rel = mod(h.xy * cote - centre + cote * 0.5, cote) - cote * 0.5;
	vec2 pied = centre + rel;
	float ca = cos(h.z * TAU);
	float sa = sin(h.z * TAU);
	pied += mat2(vec2(ca, sa), vec2(-sa, ca)) * (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec4 ici = terrain(pied);
	vec3 tache = textureLod(coup, pied * 0.075, 1.0).rgb;
	vec3 grain = textureLod(coup, pied * 1.9, 0.0).rgb;
	float bord = max(abs(rel.x), abs(rel.y)) / cote + 0.07 * h.w;
	float d = distance(vec3(pied.x, 0.0, pied.y), cam);
	float tout = hauteur * (0.50 + 0.38 * h.w + 0.26 * UV2.y) * (0.72 + 0.56 * tache.g);
	tout *= smoothstep(0.30, 0.75, ici.r) * (1.0 - smoothstep(0.44, 0.56, bord)) * smoothstep(0.34, 0.60, d);
	tout *= 1.0 - eau_ici(ici.g, grain.rg);
	tout *= step(temps.w * 0.80, fract(h.w * 13.7 + UV2.x)) * (1.0 - 0.3 * temps.w);
	float t = UV.y;
	float cap = UV2.x * TAU + h.z * 17.0;
	vec2 dir = vec2(cos(cap), sin(cap));
	float penche = 0.22 + 0.75 * fract(UV2.y * 7.3 + h.x * 3.1) + 0.25 * temps.y; // la pluie les alourdit
	vec3 p = vec3(pied.x, 0.0, pied.y);
	p.xz += dir * penche * tout * t * t;
	p.y = tout * (t - 0.30 * penche * t * t);
	p.xz += vent(p, TIME + h.z) * 0.20 * t * t * tout;
	vec3 ecart = couche(p.xz, corps_1, ombre_1.z); // leur corps couche l'herbe
	vec3 autre = couche(p.xz, corps_2, ombre_2.z);
	if (autre.z > ecart.z) ecart = autre;
	p.xz += ecart.xy * ecart.z * 0.055 * t;
	p.y *= 1.0 - 0.62 * ecart.z;
	vec2 droite = normalize(INV_VIEW_MATRIX[0].xz);
	vec2 flanc = normalize(mix(vec2(-dir.y, dir.x) * sign(dot(vec2(-dir.y, dir.x), droite) + 0.001), droite, 0.55));
	p.xz += flanc * UV.x * large * (0.8 + 0.5 * h.w) * max(1.0, d * 0.62) * (1.0 - t * t) * step(0.004, tout);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	// son vert : sombre au pied, doré au bout, et un peu de foin par endroits
	mediump vec3 vert = mix(couleurs[1], couleurs[0], 0.15 + 0.85 * tache.b) * mix(vec3(0.72, 0.84, 0.80), vec3(1.22, 1.10, 0.95), fract(h.w * 5.3 + UV2.x * 7.0));
	mediump float ton = 0.10 + 0.62 * t + 0.34 * (fract(UV2.y * 5.1 + h.y * 9.0) - 0.35);
	mediump vec3 c = vert_peint(vert, clamp(ton, 0.0, 1.0));
	c = mix(c, c * vec3(1.55, 1.12, 0.62), smoothstep(0.80, 0.95, fract(h.w * 31.0 + UV2.x * 3.0)) * 0.65 * t);
	c = mouille(c * vec3(0.70, 0.78, 0.76)) * mix(0.62, 1.05, smoothstep(0.0, 0.7, t));
	c = givree(c, smoothstep(0.2, 0.9, t), 0.7);
	v_c = mix(c, vec3(0.66, 0.72, 0.84), temps.w * smoothstep(0.55, 0.0, t) * 0.9);
	mediump vec3 chat = ombre_des_chats(vec3(pied.x, 0.0, pied.y));
	vec2 dedans = clamp(pied, salle_ici.xy + 0.05, salle_ici.zw - 0.05);
	v_clarte = lit_doux(ou_sol(vec3(dedans.x, 0.0, dedans.y), salle_ici)) * REBONDS * ombre_peinte(mix(chat.y, 1.0, 0.35 * t)) * mix(creux(chat.z), vec3(1.0), 0.45 * t);
	vec3 vue = normalize(p - cam);
	// à contre-jour, la lumière traverse le brin
	v_soleil = (vers_soleil.y * (0.72 + 0.5 * dot(dir, vers_soleil.xz)) + 0.85 * pow(clamp(dot(vue, vers_soleil), 0.0, 1.0), 2.0) * t) * mix(0.3, 1.0, chat.z);
	v_voile = voile_d_air(d);
}

void fragment() {
	ALBEDO = v_c * (1.0 - v_voile);
	EMISSION = mix(v_c * v_clarte, air_dehors.rgb, v_voile);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += or_soleil * 2.9 * v_soleil * ATTENUATION;
}
