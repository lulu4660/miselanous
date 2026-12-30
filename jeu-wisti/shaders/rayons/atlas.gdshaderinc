// Où est rangée la lumière d'une pièce, calculée en direct (scripts/maison/rayons.gd) : une seule image pour le sol, les quatre murs,
// le plafond, les sondes et ce que l'on voit du milieu de la pièce.
const vec2 ATLAS = vec2(512.0, 288.0);
// Un point tous les 5 cm ; un peu plus écartés dans les très grandes pièces, pour que tout tienne.
float pas_de(vec4 salle) { return max(0.05, max(salle.z - salle.x, salle.w - salle.y) / 146.0); }
const vec2 COIN_SOL = vec2(1.0, 1.0);
const vec2 COIN_PLAFOND = vec2(451.0, 1.0);
const vec2 COIN_SONDES = vec2(260.0, 112.0);
const vec3 SONDES = vec3(20.0, 20.0, 10.0); // x, z, hauteur
const vec2 COIN_TOUR = vec2(1.0, 151.0);
const vec2 TOUR = vec2(256.0, 128.0);
const vec2 COIN_MURS = vec2(263.0, 175.0); // la même chose, floue et sans les vitres : pour le poil ; pliée sur un octaèdre
const vec2 MURS_VUS = vec2(32.0, 32.0);
const vec2 COIN_FLOU = vec2(299.0, 175.0); // à moitié floue : pour le parquet
const vec2 FLOU_VU = vec2(64.0, 32.0);
// Une direction, pliée sur un octaèdre puis à plat dans un carré : bien moins de calcul que deux angles. Et le contraire.
vec2 plie(vec3 d) {
	vec2 q = d.xz / (abs(d.x) + abs(d.y) + abs(d.z));
	if (d.y < 0.0) q = (1.0 - abs(q.yx)) * vec2(q.x < 0.0 ? -1.0 : 1.0, q.y < 0.0 ? -1.0 : 1.0);
	return q * 0.5 + 0.5;
}
vec3 deplie(vec2 q) {
	q = q * 2.0 - 1.0;
	if (abs(q.x) > 1.0) q = vec2(sign(q.x) * 2.0 - q.x, -q.y); // le tour de l'image : de l'autre côté du pli
	if (abs(q.y) > 1.0) q = vec2(-q.x, sign(q.y) * 2.0 - q.y);
	float y = 1.0 - abs(q.x) - abs(q.y);
	if (y < 0.0) q = (1.0 - abs(q.yx)) * vec2(q.x < 0.0 ? -1.0 : 1.0, q.y < 0.0 ? -1.0 : 1.0);
	return normalize(vec3(q.x, y, q.y));
}
// Les murs : 0 au fond (z le plus petit), 1 à gauche (x le plus petit), 2 à droite, 3 devant.
vec2 coin_mur(int k) { return vec2(k == 1 || k == 3 ? 301.0 : 151.0, k > 1 ? 56.0 : 1.0); }

vec2 ou_sol(vec3 p, vec4 salle) { return (COIN_SOL + (p.xz - salle.xy) / pas_de(salle)) / ATLAS; }
vec2 ou_plafond(vec3 p, vec4 salle) { return (COIN_PLAFOND + (p.xz - salle.xy) / (4.0 * pas_de(salle))) / ATLAS; }
vec2 ou_mur(int k, vec3 p, vec4 salle) { return (coin_mur(k) + vec2(k == 0 || k == 3 ? p.x - salle.x : p.z - salle.y, p.y) / pas_de(salle)) / ATLAS; }

// Les sondes : serrées près du sol, où vivent les chats.
vec3 grille_sonde(vec3 p, vec4 salle) {
	vec2 q = (p.xz - salle.xy - 0.15) / (salle.zw - salle.xy - 0.30);
	return vec3(clamp(q, 0.0, 1.0) * (SONDES.xy - 1.0), clamp(3.8 * log((max(p.y, 0.0) + 0.25) / 0.27), 0.0, SONDES.z - 1.0));
}
vec3 place_de_sonde(vec3 i, vec4 salle) {
	vec2 q = salle.xy + 0.15 + i.xy / (SONDES.xy - 1.0) * (salle.zw - salle.xy - 0.30);
	return vec3(q.x, 0.27 * exp(i.z / 3.8) - 0.25, q.y);
}
// Pour lire entre deux hauteurs : deux places dans l'image, et combien de la seconde. Le rouge ; le vert et le bleu sont en dessous.
void ou_sonde(vec3 p, vec4 salle, out vec2 a, out vec2 b, out float k) {
	vec3 g = grille_sonde(p, salle);
	float e = min(floor(g.z), SONDES.z - 2.0);
	k = g.z - e;
	a = (COIN_SONDES + vec2(e * SONDES.x, 0.0) + g.xy + 0.5) / ATLAS;
	b = a + vec2(SONDES.x / ATLAS.x, 0.0);
}
const float SONDE_SUIVANTE = 20.0 / 288.0;
