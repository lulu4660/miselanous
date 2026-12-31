shader_type spatial;
// Le feu d'artifice : des coups de pinceau de lumière. Chaque étincelle sait où elle est d'après l'âge de son bouquet ; le jeu ne dit que où, quand,
// et quelle forme (scripts/surprises/artifice.gd). INSTANCE_CUSTOM = numéro du bouquet, numéro de l'étincelle, deux hasards.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords, fog_disabled;
const int FEUX = 8;
const float GRAINS = 150.0;
const float VIE = 3.1;
uniform vec4 bouquets[FEUX]; // où (x, y), sa taille, son âge : de -1 à 0 la fusée monte
uniform vec4 teintes[FEUX]; // sa couleur, et sa forme
uniform vec4 fins[FEUX]; // la couleur où il finit, et d'où part la fusée
uniform sampler2D formes : filter_nearest, repeat_disable; // une ligne par forme : où va chaque étincelle ; w : 0 pivoine, 0.5 saule, 1 un dessin
uniform float trait = 0.012; // la largeur d'un coup de pinceau (m)
varying vec2 v_c;
varying mediump vec3 v_teinte;
varying flat float v_halo;
varying flat mediump float v_long; // sa longueur, en largeurs de pinceau

vec3 chemin(vec4 b, vec4 vers, float a) {
	float dessin = step(0.75, vers.w);
	float saule = step(0.25, vers.w) - dessin;
	float e = 1.0 - exp(-a * mix(mix(3.4, 2.3, saule), 4.2, dessin));
	float tombe = mix(mix(0.052, 0.135, saule), 0.014, dessin);
	return vec3(b.xy, 0.0) + (vers.xyz * e - vec3(0.0, tombe * a * a, 0.0)) * b.z;
}

void vertex() {
	int k = int(INSTANCE_CUSTOM.x * float(FEUX));
	float i = floor(INSTANCE_CUSTOM.y * GRAINS);
	vec2 hasard = INSTANCE_CUSTOM.zw;
	vec4 b = bouquets[k];
	vec4 vers = texelFetch(formes, ivec2(int(i), int(teintes[k].w)), 0);
	float a = b.w;
	vec2 c = (UV - 0.5) * 2.0;
	v_c = c;
	v_halo = 0.0;
	v_long = 0.0;
	v_teinte = vec3(0.0);
	vec3 p = vec3(0.0);
	vec3 avant = vec3(0.0);
	float large = trait;
	if (a > VIE || a <= -1.0 || b.z <= 0.0) {
		large = 0.0;
	} else if (a < 0.0) { // la fusée, et sa traînée
		float t = a + 1.0 - i * 0.014;
		if (i > 26.0 || t < 0.0) large = 0.0;
		float m = 1.0 - (1.0 - t) * (1.0 - t);
		float m2 = 1.0 - (1.03 - t) * (1.03 - t);
		float tremble = (hasard.x - 0.5) * i * 0.0011 * b.z;
		p = vec3(b.x + tremble, mix(fins[k].w, b.y, m), 0.0);
		avant = vec3(b.x + tremble, mix(fins[k].w, b.y, m2), 0.0);
		v_teinte = mix(vec3(2.2, 1.7, 1.0), vec3(1.0, 0.42, 0.12), i / 26.0) * (1.0 - i / 27.0) * (1.0 - 0.6 * t);
		large *= 0.8;
	} else if (i > GRAINS - 1.5) { // la lueur du coup, dans l'air
		p = vec3(b.xy, 0.0);
		avant = p;
		v_halo = 1.0;
		large = b.z * 1.5;
		v_teinte = teintes[k].rgb * (0.30 * exp(-a * 5.0) + 0.07 * exp(-a * 1.3));
	} else {
		float dessin = step(0.75, vers.w);
		float fin = VIE * mix(0.62 + 0.36 * hasard.x, 0.92, dessin);
		p = chemin(b, vers, a);
		avant = chemin(b, vers, max(a - mix(0.13, 0.24, step(0.25, vers.w) - dessin), 0.0));
		mediump float vit = 1.0 - smoothstep(fin * 0.55, fin, a);
		mediump float scintille = mix(1.0, 0.35 + 0.9 * step(0.45, fract(hasard.y * 17.0 + TIME * (5.0 + 5.0 * hasard.x))), smoothstep(0.9, 1.6, a));
		v_teinte = mix(vec3(1.6, 1.45, 1.15), teintes[k].rgb * 1.9, smoothstep(0.0, 0.20, a));
		v_teinte = mix(v_teinte, fins[k].rgb * 1.7, smoothstep(0.75, 1.7, a)) * vit * scintille;
		large *= mix(0.75 + 0.6 * hasard.y, 1.35, dessin) * (0.55 + 0.45 * vit);
		if (teintes[k].w > 5.5) large *= 0.95; // l'année doit se lire
	}
	if (large <= 0.0) {
		VERTEX = vec3(0.0, -90.0, 0.0);
	} else {
		vec3 ici = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		vec3 la = (MODEL_MATRIX * vec4(avant, 1.0)).xyz;
		vec3 droite = INV_VIEW_MATRIX[0].xyz;
		vec3 haut = INV_VIEW_MATRIX[1].xyz;
		vec2 file = vec2(dot(ici - la, droite), dot(ici - la, haut));
		float l = length(file);
		v_long = l * 0.5 / large;
		vec2 u = l > 0.0001 ? file / l : vec2(0.0, 1.0);
		vec2 q = u * (c.y * (l * 0.5 + large) - l * 0.5) + vec2(-u.y, u.x) * c.x * large;
		VERTEX = ici + droite * q.x + haut * q.y;
	}
}

void fragment() {
	mediump float a;
	if (v_halo > 0.5) {
		a = max(1.0 - dot(v_c, v_c), 0.0);
		a *= a;
	} else { // une goutte de lumière, ronde devant, qui s'effile derrière
		mediump float y = v_c.y * (v_long + 1.0);
		mediump float t = v_long > 0.01 ? clamp(y / v_long * 0.5 + 0.5, 0.0, 1.0) : 1.0;
		mediump float d = length(vec2(v_c.x, y - clamp(y, -v_long, v_long))) / mix(0.22, 1.0, t);
		a = smoothstep(1.0, 0.25, d) * (0.10 + 0.90 * t * t);
	}
	ALBEDO = v_teinte * a;
}
