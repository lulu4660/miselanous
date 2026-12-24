shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "res://shaders/chat_peint.gdshaderinc"
// Oeil de Wisti, construit comme un vrai : une cornée transparente et bombée, de l'eau,
// un iris posé au fond en léger relief, et une pupille qui est un trou.
// Le rayon du regard traverse la cornée, se plie (réfraction) puis touche l'iris en profondeur.
uniform float pupille : hint_range(0.0, 1.0) = 0.35; // 0 fente, 1 ronde
uniform float tache = 0.0; // 0 œil gauche, 1 œil droit
uniform float ferme = 0.0;
uniform vec3 axe = vec3(0.0, 0.0, 1.0); // direction de la pupille, monde
uniform vec3 dessus = vec3(0.0, 1.0, 0.0); // haut de l'œil, monde
uniform vec2 angle = vec2(0.0); // rotation de l'œil dans son orbite
uniform sampler2D iris_photo : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent; // vrais iris : gauche | droit
uniform float photo = 0.0;

// longueurs en rayons de l'œil
const float FOND = 0.40; // hauteur du plan de l'iris : la cornée culmine à 1.0
const float LOUPE = 0.80; // l'eau de l'œil grossit l'iris vu de face
const float EAU = 0.7485; // 1 / 1.336
const float BORD = 0.80; // bord de l'iris, vu de face

varying vec2 v_iris; // point touché sur l'iris, repère de l'œil
varying vec3 v_nl; // relief de l'iris, repère de l'œil
varying vec3 v_nc; // normale de la cornée, vue
varying float v_trou;
varying float v_ombre;

// l'iris n'est pas plat : il avance vers la pupille et porte une fine collerette
float relief(float r) { return FOND + 0.075 * (1.0 - smoothstep(0.20, 0.72, r)); }

float dans_pupille(vec2 p, float marge) {
	vec2 q = abs(p) / (vec2(mix(0.062, 0.60, pupille), mix(0.40, 0.62, pupille)) + marge);
	float e = pow(q.x, mix(1.25, 2.0, pupille)) + pow(q.y, mix(1.55, 2.0, pupille));
	return e;
}

// jaune citron, vert au bord : ses vraies couleurs, posées en touches qui rayonnent depuis la pupille
vec3 couleur_iris(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	vec3 k = textureLod(coup, vec2(r * 0.16, a * 2.0), 1.0).rgb;
	float t = clamp(r / 0.80 + (k.r - 0.5) * 0.22, 0.0, 1.0);
	vec3 c = mix(vec3(0.62, 0.50, 0.07), vec3(0.74, 0.70, 0.10), smoothstep(0.25, 0.50, t));
	c = mix(c, vec3(0.34, 0.47, 0.09), smoothstep(0.55, 0.92, t));
	vec3 vrai = texture(iris_photo, vec2(clamp(0.5 - p.x * 0.5, 0.005, 0.995) * 0.5 + 0.5 * tache, 0.5 - p.y * 0.5)).rgb;
	float clarte_vraie = dot(vrai, vec3(0.35, 0.5, 0.15)) / 0.30;
	c *= mix(1.0, clamp(clarte_vraie, 0.55, 1.35), 0.55 * photo);
	float o = smoothstep(0.17, 0.09, length((p - vec2(-0.52, 0.34)) * vec2(1.0, 1.35)) + (k.g - 0.5) * 0.09);
	c = mix(c, vec3(0.46, 0.20, 0.04), o * tache * 0.75);
	return c * (0.86 + 0.28 * k.b);
}

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_feuille = entre_les_feuilles(monde, TIME) * par_les_vitres(monde);
	vec3 sonde = place_sonde(monde);
	v_sr = textureLod(sondes_r, sonde, 0.0);
	v_sv = textureLod(sondes_v, sonde, 0.0);
	v_sb = textureLod(sondes_b, sonde, 0.0);
}

void fragment() {
	// repère de l'œil : x à droite de l'écran, y vers le haut, z vers l'avant
	vec3 ez = normalize((VIEW_MATRIX * vec4(axe, 0.0)).xyz);
	vec3 ey = (VIEW_MATRIX * vec4(dessus, 0.0)).xyz;
	ey = normalize(ey - ez * dot(ey, ez));
	vec3 ex = cross(ey, ez);
	mat3 base = mat3(ex, ey, ez);
	vec3 s = normalize(normalize(NORMAL) * base); // point de la surface
	vec3 v = normalize(VIEW * base);
	// cornée plus bombée que le globe, raccordée au blanc par un sillon
	vec3 nc = normalize(s - vec3(0.0, 0.0, 0.34) * smoothstep(0.98, 0.80, length(s.xy)));
	vec3 t = refract(-v, nc, EAU);
	// on descend jusqu'à l'iris, dont la hauteur dépend du point touché
	float bas = min(t.z, -0.12);
	vec2 q = s.xy + t.xy * (s.z - FOND) / -bas;
	for (int i = 0; i < 3; i++) {
		q = s.xy + t.xy * (s.z - relief(length(q))) / -bas;
	}
	vec2 p = q / LOUPE;
	float r = length(p);
	// la pupille est un trou : on voit la tranche de l'iris du côté opposé, puis le noir
	float net = max(fwidth(p.x) + fwidth(p.y), 0.004);
	float e = dans_pupille(p, 0.0);
	float trou = smoothstep(1.0 + net * 5.0, 1.0 - net * 2.0, e);
	vec2 q2 = s.xy + t.xy * (s.z - relief(length(q)) + 0.055) / -bas;
	float e2 = dans_pupille(q2 / LOUPE, -0.004);
	float tranche = trou * smoothstep(1.0 - net * 2.0, 1.0 + net * 4.0, e2);
	vec3 c = couleur_iris(p);
	// relief : les creux du dessin de l'iris prennent la lumière
	float h = 0.012;
	float l0 = dot(c, vec3(0.35, 0.5, 0.15));
	float lx = dot(couleur_iris(p + vec2(h, 0.0)), vec3(0.35, 0.5, 0.15));
	float ly = dot(couleur_iris(p + vec2(0.0, h)), vec3(0.35, 0.5, 0.15));
	vec2 pente = vec2(lx - l0, ly - l0) / h * 0.045;
	float creux = 0.42 * smoothstep(0.18, 0.40, r) * (1.0 - smoothstep(0.55, 0.85, r));
	v_nl = normalize(vec3(-pente + normalize(p + 1e-4) * creux * 0.6, 1.0));
	c *= mix(0.55, 1.0, smoothstep(1.0, 1.35, e)); // bord de la pupille plus sombre
	c *= mix(0.62, 1.30, smoothstep(0.45, -0.60, p.y)); // sombre sous la paupière, lumineux en bas
	c *= mix(vec3(1.0), vec3(0.10, 0.10, 0.07), smoothstep(BORD - 0.13, BORD - 0.01, r)); // un cerne sombre dessine l'iris
	c = mix(c, vec3(0.012, 0.009, 0.007), smoothstep(BORD, BORD + 0.10, r));
	vec3 fond = vec3(0.0030, 0.0030, 0.0065);
	c = mix(c, fond, trou);
	c = mix(c, vec3(0.040, 0.022, 0.010), tranche * 0.85);
	// place du point dans l'ouverture des paupières (même forme que le modèle)
	float cote = 1.0 - 2.0 * tache;
	float az = (atan(s.x, max(s.z, 0.01)) + angle.x) * cote;
	float el = asin(clamp(s.y, -1.0, 1.0)) + angle.y;
	float x = az * 0.9613 + el * 0.2756 + 0.02;
	float y = -az * 0.2756 + el * 0.9613;
	float tt = x / 0.9948;
	float arche = pow(max(1.0 - pow(abs(tt), 2.4), 0.0), 0.5263);
	float part = ferme > 0.0 ? 0.56 : 0.72; // même partage entre les deux paupières que dans vivant.gd
	float bord_haut = (0.611 - ferme * part) * arche - y;
	float bord_bas = y + (0.611 - ferme * (1.28 - part)) * arche;
	// ombre portée de la paupière du haut, plus longue au fond de l'œil qu'à sa surface
	v_ombre = mix(0.22, 1.0, smoothstep(0.02, 0.22, bord_haut + (q.y - s.y) * 0.6));
	v_ombre *= mix(0.45, 1.0, smoothstep(0.0, 0.10, bord_bas));
	float coin = smoothstep(-0.80, -0.96, tt );
	c = mix(c, vec3(0.030, 0.016, 0.013), coin); // coin interne
	v_iris = q;
	v_trou = max(trou, smoothstep(BORD, BORD + 0.10, r));
	v_nc = base * nc;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 devant = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 jour = clarte(normalize(devant + vec3(0.0, 0.4, 0.0)));
	EMISSION = c * (0.26 + jour * 1.15) * v_ombre;
	// deux éclats, comme un dessinateur les pose : la fenêtre en grand, son écho en petit. Ils glissent sur la cornée, pas avec l'iris.
	vec3 rv = reflect(-VIEW, v_nc);
	float grand = smoothstep(0.925, 0.940, dot(rv, normalize(vec3(-0.50, 0.62, 0.78))) + 0.004 * (textureLod(coup, s.xy * 0.4, 1.0).b - 0.5));
	float petit = smoothstep(0.984, 0.990, dot(rv, normalize(vec3(0.52, -0.50, 0.80))));
	float ouvert = smoothstep(0.02, 0.10, bord_haut) * smoothstep(0.0, 0.05, bord_bas) * (1.0 - coin);
	EMISSION = mix(EMISSION, vec3(1.05, 1.02, 0.95) * (0.55 + jour), grand * ouvert * 0.96);
	EMISSION += vec3(0.80, 0.88, 1.0) * petit * ouvert * 0.42;
	// filet de larme sur la paupière du bas
	EMISSION += jour * 0.35 * smoothstep(0.045, 0.026, bord_bas) * smoothstep(0.0, 0.014, bord_bas) * (1.0 - coin);
}

void light() {
	vec3 ez = normalize((VIEW_MATRIX * vec4(axe, 0.0)).xyz);
	vec3 ey = (VIEW_MATRIX * vec4(dessus, 0.0)).xyz;
	ey = normalize(ey - ez * dot(ey, ez));
	vec3 l = normalize(LIGHT * mat3(cross(ey, ez), ey, ez));
	// la cornée concentre la lumière du côté opposé à la source : le croissant clair d'un vrai œil
	vec3 lr = normalize(vec3(l.xy * EAU, sqrt(max(1.0 - dot(l.xy, l.xy) * EAU * EAU, 0.05))));
	float entre = smoothstep(-0.35, 0.35, l.z);
	float cote = dot(v_iris, -l.xy);
	float croissant = 0.62 + 1.15 * smoothstep(-0.10, 0.62, cote) * smoothstep(0.75, 0.45, length(v_iris));
	float nl = clamp(dot(v_nl, lr), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * croissant * entre * mix(v_ombre, 1.0, 0.15) * ATTENUATION * v_feuille * LIGHT_COLOR / PI * (1.0 - v_trou * 0.6);
}
