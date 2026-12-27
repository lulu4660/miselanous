shader_type spatial;
// Parquet peint et ciré : lumière calculée, soleil et ombre de Wisti en direct, reflet lancé par rayons vers la pièce et vers lui.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#define DEUX_CHATS
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform sampler2D lumiere2 : filter_linear_mipmap, repeat_disable;
uniform sampler2D reflet : filter_linear_mipmap, repeat_enable; // 256 x 128 : lumieres.gd le refait quand la lumière change
uniform vec3 pattes[PATTES]; // pour chacun : le pied, puis le haut, des quatre pattes ; la queue ; les poignets
varying vec3 v_monde;
varying mediump vec3 v_soleil;

// La pièce est une boîte : on cherche où le reflet touche ses murs, puis on lit la vue prise au milieu du tapis.
mediump vec3 piece_vers(vec3 p, vec3 r, float flou) {
	vec3 mur = mix(vec3(-2.4, 0.0, -2.0), vec3(2.4, 2.6, 2.6), step(vec3(0.0), r));
	vec3 t = (mur - p) / (r + vec3(1e-5));
	float d = min(t.x, min(t.y, t.z));
	vec3 q = normalize(p + r * d - vec3(0.0, 0.36, 0.0));
	mediump vec3 c = textureLod(reflet, sur_le_tour(q), flou).rgb;
	return c * c * 8.0;
}

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vers_soleil; // ainsi le moteur ne décale pas l'ombre : elle part de la patte
}

void fragment() {
	vec2 m = vec2(v_monde.x + 2.4, 2.6 - v_monde.z);
	mediump vec3 g = texture(coup, m * 1.9).rgb;
	mediump vec2 d = g.rg - 0.5;
	mediump vec3 bois = texture(couleur, m / 1.2 + d * 0.0011).rgb * (0.93 + 0.14 * g.b);
	bois *= mix(vec3(0.93, 0.94, 1.0), vec3(1.05, 1.02, 0.97), texture(coup, m * 0.23).r); // les lames ne se répètent jamais pareil
	mediump float o = ombre_douce(v_monde) * mix(1.0, ombre_fenetre(v_monde, pattes), 0.90);
	mediump float pose = 1.0;
	mediump float touche = contact(v_monde, pattes);
	// le tapis pose une petite ombre tout autour de lui
	vec2 b = abs(v_monde.xz + vec2(0.0, 0.02)) - vec2(0.90, 0.76);
	mediump float bord = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0);
	pose *= mix(0.45, 1.0, smoothstep(-0.004, 0.030 + 0.010 * g.r, bord));
	// sous les plinthes il fait noir : on ne va jamais lire là, et on y pose une ombre fine
	vec2 ou = clamp(m + d * 0.0140, vec2(0.034, 0.0), vec2(4.766, 4.556));
	ou = vec2(ou.x / 4.8, 1.0 - ou.y / 4.6);
	mediump vec4 l = texture(lumiere, ou);
	if (melange > 0.0) l = entre_deux(l, texture(lumiere2, ou));
	mediump float plinthe = min(min(m.x, 4.8 - m.x) - 0.014, 4.6 - m.y - 0.030);
	pose *= mix(0.50, 1.0, smoothstep(-0.002, 0.026 + 0.012 * g.r, plinthe));
	ALBEDO = bois;
	v_soleil = l.a < 0.004 ? vec3(0.0) : soleil(l.a) * entre_les_feuilles(v_monde, TIME) * mix(0.6, 1.0, pose) * mix(0.3, 1.0, touche);
	// le reflet s'étire vers nous, comme sur un vrai parquet
	vec3 vers = normalize(CAMERA_POSITION_WORLD - v_monde);
	mediump float fresnel = 0.045 + 0.70 * pow(1.0 - clamp(vers.y, 0.0, 1.0), 4.0);
	vec3 r = reflect(-vers, normalize(vec3(d.x * 0.014, 1.0, d.y * 0.014)));
	r.y = max(r.y, 0.01);
	mediump vec3 c = piece_vers(v_monde, r, 0.2) * 0.45;
	c += piece_vers(v_monde, normalize(r + vec3(0.0, 0.03, 0.0)), 0.8) * 0.33;
	c += piece_vers(v_monde, normalize(r + vec3(0.0, 0.08, 0.0)), 1.6) * 0.22;
	// les chats s'y reflètent en sombre
	for (int chat = 0; chat < CHATS; chat++) {
		if (!peut_le_toucher(v_monde, r, 0.10, 0.024, chat)) continue;
		for (int i = chat * 5; i < chat * 5 + 5; i++) {
			mediump vec3 v = boules[i].xyz - v_monde;
			mediump float k = max(dot(v, r), 0.0);
			mediump float w = boules[i].w;
			c *= mix(0.10, 1.0, smoothstep(w * 0.60, w * 1.10 + k * 0.10, length(v - r * k)));
		}
		for (int i = chat * 13; i < chat * 13 + 4; i++) {
			mediump vec3 a = pattes[i] - v_monde;
			mediump vec3 j = pattes[i + 4] - pattes[i];
			// le point de la patte le plus proche du rayon réfléchi
			mediump float br = dot(j, r);
			mediump float t = clamp((dot(a, r) * br - dot(a, j)) / max(dot(j, j) - br * br, 1e-4), 0.0, 1.0);
			mediump vec3 v = a + j * t;
			mediump float k = max(dot(v, r), 0.0);
			c *= mix(0.10, 1.0, smoothstep(0.008, 0.024 + k * 0.10, length(v - r * k)));
		}
	}
	mediump vec3 jour = decode(l.rgb);
	jour = mix(vec3(dot(jour, vec3(0.3, 0.5, 0.2))), jour, 0.62); // le bleu du ciel sur le bois orange ferait des taches mauves
	EMISSION = bois * jour * ombre_peinte(o * pose) * creux(touche) + min(c, vec3(1.6)) * fresnel * pose * mix(0.2, 1.0, touche) * mix(0.35, 1.0, o) * (0.75 + 0.5 * g.b);
}

void light() { if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += v_soleil * ATTENUATION; }
