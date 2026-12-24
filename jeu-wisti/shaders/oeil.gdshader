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

// Or pâle, à peine vert près de la pupille : ses vrais iris, relevés sur ses photos ; les touches rayonnent depuis la pupille.
vec3 couleur_iris(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	vec3 k = textureLod(coup, vec2(r * 0.16, a * 2.0), 1.0).rgb;
	float t = clamp(r / 0.80 + (k.r - 0.5) * 0.18, 0.0, 1.0);
	vec3 c = mix(vec3(0.42, 0.43, 0.13), vec3(0.60, 0.49, 0.150), smoothstep(0.18, 0.50, t));
	c = mix(c, vec3(0.47, 0.36, 0.090), smoothstep(0.62, 0.98, t));
	vec3 vrai = texture(iris_photo, vec2(clamp(0.5 - p.x * 0.5, 0.005, 0.995) * 0.5 + 0.5 * tache, 0.5 - p.y * 0.5)).rgb;
	c = mix(c, vrai * vec3(0.93, 0.97, 0.98), 0.75 * photo);
	float o = smoothstep(0.15, 0.08, length((p - vec2(-0.52, 0.34)) * vec2(1.0, 1.35)) + (k.g - 0.5) * 0.09);
	c = mix(c, vec3(0.40, 0.19, 0.045), o * tache * 0.70);
	float fibre = textureLod(coup, vec2(r * 0.07, a * 5.0), 0.0).b - 0.5; // de fins rayons, comme sur ses photos
	return c * (0.92 + 0.16 * k.b + 0.62 * fibre * smoothstep(0.15, 0.45, r));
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
	// vu de côté, la cornée ramène l'iris vers nous : on le voit entier, en ellipse, la pupille au milieu
	float biais = length(v.xy);
	float cote_vu = smoothstep(0.26, 0.58, biais);
	vec2 sens = v.xy / max(biais, 0.001);
	float le_long = dot(s.xy, sens);
	float u = (le_long * v.z + (0.62 - s.z) * biais) / max(v.z, 0.50) * 0.97;
	q = mix(q, (sens * u + (s.xy - sens * le_long) * 1.10) * LOUPE, cote_vu);
	vec2 p = q / LOUPE;
	float r = length(p);
	// la pupille est un trou : on voit la tranche de l'iris du côté opposé, puis le noir
	float net = max(fwidth(p.x) + fwidth(p.y), 0.004);
	float e = dans_pupille(p, 0.0);
	float trou = smoothstep(1.0 + net * 5.0, 1.0 - net * 2.0, e);
	vec2 q2 = s.xy + t.xy * (s.z - relief(length(q)) + 0.055) / -bas;
	float e2 = dans_pupille(q2 / LOUPE, -0.004);
	float tranche = (1.0 - cote_vu) * trou * smoothstep(1.0 - net * 2.0, 1.0 + net * 4.0, e2);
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
	c *= mix(0.66, 1.18, smoothstep(0.50, -0.55, p.y)); // sombre sous la paupière, lumineux en bas
	c *= mix(vec3(1.0), vec3(0.34, 0.30, 0.22), smoothstep(BORD - 0.09, BORD + 0.03, r)); // l'iris s'assombrit à peine au bord
	c = mix(c, vec3(0.012, 0.009, 0.007), smoothstep(BORD + 0.03, BORD + 0.12, r));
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
	EMISSION = c * (0.15 + jour * 0.80) * v_ombre;
	// la fenêtre se reflète en haut de l'œil : une tache de ciel, douce, coupé par la paupière. Il glisse sur la cornée, pas avec l'iris.
	vec3 rv = reflect(-VIEW, v_nc);
	vec3 vers = normalize(vec3(-0.40, 0.60, 0.80));
	vec3 cx = normalize(cross(vec3(0.0, 1.0, 0.0), vers));
	vec2 w = vec2(dot(rv, cx), dot(rv, cross(vers, cx))) + 0.03 * (textureLod(coup, s.xy * 0.4, 1.0).rg - 0.5);
	float carreau = smoothstep(1.0, 0.40, length(w / vec2(0.40, 0.47))) * step(0.0, dot(rv, vers));
	float ouvert = smoothstep(0.02, 0.10, bord_haut) * smoothstep(0.0, 0.05, bord_bas) * (1.0 - coin);
	EMISSION = mix(EMISSION, vec3(0.74, 0.87, 1.0) * (0.34 + jour * 0.62), carreau * ouvert * mix(0.50, 0.68, trou));
	// filet de larme sur la paupière du bas
	EMISSION += jour * 0.35 * smoothstep(0.045, 0.026, bord_bas) * smoothstep(0.0, 0.014, bord_bas) * (1.0 - coin);
	// tout à fait fermé, plus une seule fente claire au coin de l'œil
	float clos = smoothstep(0.80, 0.96, ferme);
	ALBEDO *= 1.0 - clos;
	EMISSION = mix(EMISSION, vec3(0.0035, 0.0030, 0.0032), clos);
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
