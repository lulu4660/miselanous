shader_type spatial;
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
const vec3 TEINTE = vec3(0.92, 1.36, 1.90); // jaune citron, comme sur ses photos, malgré la lumière orangée du salon

varying vec2 v_iris; // point touché sur l'iris, repère de l'œil
varying vec3 v_nl; // relief de l'iris, repère de l'œil
varying vec3 v_nc; // normale de la cornée, vue
varying float v_trou;
varying float v_ombre;

float hasard(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}

// l'iris n'est pas plat : il avance vers la pupille et porte une fine collerette
float relief(float r) { return FOND + 0.075 * (1.0 - smoothstep(0.20, 0.72, r)); }

float dans_pupille(vec2 p, float marge) {
	vec2 q = abs(p) / (vec2(mix(0.062, 0.60, pupille), mix(0.40, 0.62, pupille)) + marge);
	float e = pow(q.x, mix(1.25, 2.0, pupille)) + pow(q.y, mix(1.55, 2.0, pupille));
	return e;
}

vec3 couleur_iris(vec2 p) {
	vec2 uv = vec2(0.5) + vec2(-p.x, p.y * -1.0) * 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fibres = bruit(vec2(a * 16.0, r * 4.0)) * 0.55 + bruit(vec2(a * 41.0, r * 7.0)) * 0.45;
	float grain = bruit(p * 15.0) * 0.6 + bruit(p * 33.0 + 7.0) * 0.4;
	vec3 calcul = mix(vec3(0.40, 0.36, 0.15), vec3(0.34, 0.27, 0.10), smoothstep(0.35, 0.90, r)) * mix(0.80, 1.14, grain);
	float o = smoothstep(0.17, 0.09, length((p - vec2(-0.52, 0.34)) * vec2(1.0, 1.35)) + (fibres - 0.5) * 0.09);
	calcul = mix(calcul, vec3(0.42, 0.18, 0.04), o * tache * 0.75);
	vec3 vrai = texture(iris_photo, vec2(clamp(uv.x, 0.005, 0.995) * 0.5 + 0.5 * tache, uv.y)).rgb;
	return mix(calcul, vrai, photo) * mix(0.90, 1.08, fibres) * TEINTE;
}

// la pièce vue dans le reflet : fenêtre à petits carreaux, murs, sol sombre
vec3 piece(vec3 d) {
	vec3 c = mix(vec3(0.05, 0.028, 0.016), vec3(0.42, 0.25, 0.17), smoothstep(-0.20, 0.70, d.y));
	vec3 f = normalize(vec3(-0.66, 0.52, 0.54));
	vec3 fx = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 fy = cross(f, fx);
	float k = dot(d, f);
	vec2 w = vec2(dot(d, fx), dot(d, fy)) / max(k, 0.05);
	float carre = smoothstep(0.40, 0.34, abs(w.x)) * smoothstep(0.52, 0.46, abs(w.y)) * step(0.05, k);
	float barre = smoothstep(0.018, 0.045, abs(w.x)) * smoothstep(0.018, 0.045, abs(w.y - 0.08));
	c += vec3(0.42, 0.66, 1.10) * carre * mix(0.35, 1.0, barre) * 9.0;
	// lampe chaude de l'autre côté
	c += vec3(1.0, 0.62, 0.30) * smoothstep(0.978, 0.990, dot(d, normalize(vec3(0.60, 0.44, 0.60)))) * 16.0;
	return c;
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
	c *= mix(0.62, 1.0, smoothstep(1.0, 1.55, e)); // bord de la pupille plus sombre
	c *= mix(vec3(1.0), vec3(0.20, 0.15, 0.10), smoothstep(BORD - 0.17, BORD + 0.03, r)); // l'iris s'enfonce sous le blanc
	c = mix(c, vec3(0.012, 0.009, 0.007), smoothstep(BORD, BORD + 0.10, r));
	vec3 fond = vec3(0.0010, 0.0016, 0.0022);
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
	v_ombre = mix(0.10, 1.0, smoothstep(0.0, 0.42, bord_haut + (q.y - s.y) * 0.6));
	v_ombre *= mix(0.45, 1.0, smoothstep(0.0, 0.10, bord_bas));
	float coin = smoothstep(-0.80, -0.96, tt + 0.05 * bruit(p * 9.0));
	c = mix(c, vec3(0.030, 0.016, 0.013), coin); // coin interne
	v_iris = q;
	v_trou = max(trou, smoothstep(BORD, BORD + 0.10, r));
	v_nc = base * nc;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * 0.13 * v_ombre * (1.0 - v_trou);
	AO = v_ombre;
	AO_LIGHT_AFFECT = 0.0;
	// surface mouillée : reflet de la pièce, plus fort en vue rasante
	float fresnel = 0.030 + 0.970 * pow(1.0 - clamp(dot(nc, v), 0.0, 1.0), 5.0);
	vec3 rv = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, v_nc), 0.0)).xyz;
	float cils = mix(0.25, 1.0, bruit(vec2(x * 34.0, y * 3.0)));
	float poils = mix(cils * 0.25, 1.0, smoothstep(0.02, 0.20, bord_haut)); // les poils du bord se reflètent en haut
	EMISSION += piece(rv) * min(fresnel, 0.5) * poils * (1.0 - coin * 0.7);
	// filet de larme sur la paupière du bas
	float larme = smoothstep(0.050, 0.022, bord_bas) * smoothstep(0.0, 0.014, bord_bas);
	EMISSION += vec3(0.80, 0.88, 1.0) * larme * 0.10 * (0.4 + 0.6 * bruit(vec2(x * 7.0, 2.0)));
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
	DIFFUSE_LIGHT += nl * croissant * entre * mix(v_ombre, 1.0, 0.15) * ATTENUATION * LIGHT_COLOR / PI * (1.0 - v_trou * 0.6);
	// éclat net sur la cornée
	vec3 hv = normalize(LIGHT + VIEW);
	float d = clamp(dot(v_nc, hv), 0.0, 1.0);
	SPECULAR_LIGHT += pow(d, 2600.0) * 3.5 * ATTENUATION * LIGHT_COLOR * v_ombre;
}
