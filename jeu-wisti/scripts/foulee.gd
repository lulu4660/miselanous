class_name Foulee
extends RefCounted
## Le geste d'une patte, relevé image par image sur les chats de Muybridge
## (Animal Locomotion, 1887, domaine public). Les courbes passent en douceur par tous les relevés ;
## le pli du poignet est un peu étalé dans le temps, pour que la main pende sans claquer.

## Patte avant en l'air. Moment du geste, puis : chemin fait par le poignet (0 -> 1), hauteur qu'il
## gagne (part du maximum), pli du poignet (la main part derrière l'avant-bras, en degrés),
## ouverture des doigts par rapport à la main.
const AVANT := [
	[0.00, 0.00, 0.00, -10.0, 40.0],
	[0.10, 0.07, 0.42, 11.0, 28.0],
	[0.20, 0.19, 0.80, 33.0, 17.0],
	[0.30, 0.31, 0.97, 53.0, 12.0],
	[0.40, 0.43, 1.00, 66.0, 11.0],
	[0.50, 0.57, 1.00, 72.0, 12.0],
	[0.61, 0.71, 0.98, 64.0, 13.0],
	[0.72, 0.85, 0.84, 43.0, 13.0],
	[0.84, 0.96, 0.54, 20.0, 18.0],
	[0.93, 0.993, 0.22, 9.0, 31.0],
	[1.00, 1.00, 0.00, 8.0, 44.0],
]
## Patte arrière en l'air : chemin du jarret, hauteur des coussinets (part du maximum),
## angle du pied (0 : jarret juste au-dessus des doigts, 90 : pied à plat), pli des orteils
## depuis la pose debout.
const ARRIERE := [
	[0.00, 0.00, 0.00, -20.0, -36.0],
	[0.10, 0.08, 0.36, -26.0, -52.0],
	[0.25, 0.27, 0.82, 2.0, -60.0],
	[0.40, 0.47, 1.00, 34.0, -50.0],
	[0.55, 0.66, 0.97, 56.0, -34.0],
	[0.70, 0.83, 0.76, 68.0, -18.0],
	[0.85, 0.96, 0.38, 70.0, -6.0],
	[1.00, 1.00, 0.00, 58.0, 0.0],
]
## Patte arrière au sol : angle du pied, pli des orteils, du poser au lever.
const APPUI_ARRIERE := [
	[0.00, 58.0, 0.0, 0.0, 0.0],
	[0.15, 54.0, 0.0, 0.0, 0.0],
	[0.50, 41.0, 0.0, 0.0, 0.0],
	[0.75, 20.0, -6.0, 0.0, 0.0],
	[1.00, -20.0, -36.0, 0.0, 0.0],
]
const FINESSE := 48

static var _courbes := {}


## Lit une table au moment s (0 -> 1).
static func lit(table: Array, s: float) -> Vector4:
	var cle := table.size()
	if not _courbes.has(cle):
		var c := PackedVector4Array()
		for i in FINESSE + 1:
			c.append(_calcule(table, float(i) / FINESSE))
		_courbes[cle] = c
	var courbe: PackedVector4Array = _courbes[cle]
	var x := clampf(s, 0.0, 1.0) * FINESSE
	var i := mini(int(x), FINESSE - 1)
	return courbe[i].lerp(courbe[i + 1], x - i)


static func _calcule(table: Array, s: float) -> Vector4:
	var i := 1
	while i < table.size() - 1 and s > table[i][0]:
		i += 1
	var a: Array = table[i - 1]
	var b: Array = table[i]
	var l: float = b[0] - a[0]
	var x := clampf((s - a[0]) / l, 0.0, 1.0)
	var x2 := x * x
	var x3 := x2 * x
	var r := Vector4.ZERO
	for c in 4:
		r[c] = (
			a[c + 1] * (2.0 * x3 - 3.0 * x2 + 1.0)
			+ b[c + 1] * (3.0 * x2 - 2.0 * x3)
			+ _pente(table, i - 1, c + 1) * l * (x3 - 2.0 * x2 + x)
			+ _pente(table, i, c + 1) * l * (x3 - x2)
		)
	return r


## Pente de la courbe à un relevé, sans jamais dépasser les relevés voisins.
static func _pente(table: Array, j: int, c: int) -> float:
	if j <= 0 or j >= table.size() - 1:
		return 0.0
	var g: float = (table[j][c] - table[j - 1][c]) / (table[j][0] - table[j - 1][0])
	var d: float = (table[j + 1][c] - table[j][c]) / (table[j + 1][0] - table[j][0])
	return 0.0 if g * d <= 0.0 else 2.0 * g * d / (g + d)


## Une petite irrégularité lente qui ne se répète jamais tout à fait, entre -1 et 1.
static func hasard(t: float, graine: float) -> float:
	return (
		0.5 * sin(t + graine * 1.7)
		+ 0.3 * sin(t * 1.618 + graine * 4.1)
		+ 0.2 * sin(t * 2.732 + graine * 2.3)
	)
