class_name Relief
## La pièce en volumes, pour tout ce qui tombe, glisse ou roule : le sol, les murs, les meubles.
## Mesuré sur decor/meubles.glb.

## Meubles : x, z, largeur, profondeur, hauteur du dessus.
const BUFFET_BORD := -1.48  ## le devant du buffet (z)
const BOITES := [
	[Rect2(0.48, -1.98, 1.92, 0.50), 0.557],  # buffet
	[Rect2(-2.40, -0.70, 0.56, 0.52), 0.52],  # petite table
]
## Ronds : x, z, rayon, hauteur.
const TUBES := [
	[Vector2(0.46, -1.42), 0.20, 0.30],  # petite plante
	[Vector2(-1.84, -1.38), 0.26, 0.54],  # grande plante
	[Vector2(-0.52, -1.28), 0.07, 0.27],  # lanterne
	[Vector2(2.05, -0.86), 0.04, 1.40],  # lampadaire
]
const COUSSIN := Rect2(-0.61, -1.86, 0.47, 0.26)
## Le fauteuil : hauteur (cm) tous les 8 cm, de gauche à droite puis du fond vers toi.
const FAUTEUIL := Rect2(1.0, -0.80, 1.28, 1.28)
const HAUTS := [
	[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0, 0, 62, 61, 64, 88, 100, 106, 106, 0, 0, 0],
	[0, 0, 0, 0, 63, 62, 61, 65, 76, 86, 100, 105, 107, 105, 0, 0],
	[0, 0, 64, 64, 62, 58, 41, 62, 71, 80, 94, 101, 106, 107, 0, 0],
	[0, 65, 64, 61, 49, 48, 43, 54, 64, 74, 82, 98, 103, 107, 106, 0],
	[0, 63, 56, 53, 50, 45, 37, 45, 58, 67, 76, 93, 101, 106, 105, 0],
	[0, 54, 55, 51, 46, 41, 38, 34, 49, 61, 73, 82, 98, 104, 107, 0],
	[0, 52, 52, 47, 44, 41, 39, 35, 44, 58, 68, 79, 93, 101, 100, 0],
	[0, 47, 49, 47, 44, 42, 41, 39, 34, 53, 64, 75, 84, 83, 0, 0],
	[0, 0, 48, 47, 46, 45, 43, 44, 43, 43, 59, 68, 0, 0, 0, 0],
	[0, 0, 46, 49, 48, 49, 50, 50, 49, 52, 60, 61, 0, 0, 0, 0],
	[0, 0, 0, 50, 53, 55, 53, 55, 61, 62, 63, 62, 0, 0, 0, 0],
	[0, 0, 0, 0, 53, 58, 62, 64, 64, 63, 0, 0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0, 0, 65, 65, 0, 0, 0, 0, 0, 0, 0, 0],
	[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
]
const CASE := 0.08
const MURS := Rect2(-2.40, -1.98, 4.80, 4.53)
const DEDANS := Rect2(-2.39, -1.97, 4.78, 4.51)  ## … un doigt plus petit : là, aucun mur

## Le parquet ciré glisse, le tapis accroche, et les coussins retiennent.
const PARQUET := 0.24
const TAPIS := 0.75
const TISSU := 0.9

static var en_main := false  ## on le porte : le carton s'écarte, il n'y reste pas coincé


## Ce qu'une boule rencontre, à part le sol : la direction où elle est repoussée, et de combien
## (w) ; w <= 0 : rien.
static func obstacle(p: Vector3, r: float) -> Vector4:
	var mieux := Vector4.ZERO
	if Lieux.dehors.is_valid() or p.y < r - 0.12:  # sous le sol, c'est lui qui la remonte d'abord
		return mieux
	var q := Vector2(p.x, p.z)
	if not DEDANS.grow(-r).has_point(q):  # près d'un mur
		mieux = _garde(mieux, Vector4(1, 0, 0, MURS.position.x + r - p.x))
		mieux = _garde(mieux, Vector4(-1, 0, 0, p.x + r - MURS.end.x))
		mieux = _garde(mieux, Vector4(0, 0, 1, MURS.position.y + r - p.z))
		mieux = _garde(mieux, Vector4(0, 0, -1, p.z + r - MURS.end.y))
	if p.y > 1.12 + r:
		return mieux
	for b: Array in BOITES:
		if p.y <= b[1] + r:
			mieux = _garde(mieux, _boite(q, p.y, r, b[0], b[1]))
	for t: Array in TUBES:
		var d := q - (t[0] as Vector2)
		var l := d.length()
		var dehors := l - (t[1] as float)
		if dehors < r and p.y < t[2] + r:
			var n := d / maxf(l, 1e-4)
			mieux = _garde(mieux, _bord(Vector3(n.x, 0, n.y), dehors, p.y - (t[2] as float), r))
	if Lieux.carton and not en_main and p.y < Lieux.CARTON_HAUT + r:
		mieux = _garde(mieux, _parois(q, p.y, r))
	if p.z < -1.4 and p.x < 0.2:
		var haut := clampf(0.14 + (-1.60 - p.z) * 1.8, 0.14, 0.41)
		mieux = _garde(mieux, _boite(q, p.y, r, COUSSIN, haut))
	if FAUTEUIL.grow(r).has_point(q):
		mieux = _garde(mieux, _fauteuil(q, p.y, r))
	return mieux


static func _garde(a: Vector4, b: Vector4) -> Vector4:
	return b if b.w > a.w else a


static func _boite(q: Vector2, y: float, r: float, b: Rect2, haut: float) -> Vector4:
	if y > haut + r or not b.grow(r).has_point(q):
		return Vector4.ZERO
	var c := q.clamp(b.position, b.end)
	var d := q - c
	if d != Vector2.ZERO:
		var l := d.length()
		return _bord(Vector3(d.x / l, 0, d.y / l), l, y - haut, r)
	# dedans : il ressort par le côté le plus proche ; contre un mur, ce côté-là n'existe pas
	var n := Vector3.RIGHT
	var creux := b.end.x - q.x if b.end.x < MURS.end.x - 0.01 else 9.0
	if b.position.x > MURS.position.x + 0.01 and q.x - b.position.x < creux:
		creux = q.x - b.position.x
		n = Vector3.LEFT
	if b.end.y - q.y < creux:
		creux = b.end.y - q.y
		n = Vector3.BACK
	if b.position.y > MURS.position.y + 0.01 and q.y - b.position.y < creux:
		creux = q.y - b.position.y
		n = Vector3.FORWARD
	return _bord(n, -creux, y - haut, r)


## Les quatre bords minces du carton : on s'y cogne des deux côtés, et on tombe dedans.
static func _parois(q: Vector2, y: float, r: float) -> Vector4:
	var b := Lieux.BOITE
	if not b.grow(r).has_point(q):
		return Vector4.ZERO
	var c := q.clamp(b.position, b.end)
	var d := q - c
	if d != Vector2.ZERO:
		var l := d.length()
		return _bord(Vector3(d.x / l, 0, d.y / l), l, y - Lieux.CARTON_HAUT, r)
	var pres := q.x - b.position.x
	var n := Vector3.RIGHT
	if b.end.x - q.x < pres:
		pres = b.end.x - q.x
		n = Vector3.LEFT
	if q.y - b.position.y < pres:
		pres = q.y - b.position.y
		n = Vector3.BACK
	if b.end.y - q.y < pres:
		pres = b.end.y - q.y
		n = Vector3.FORWARD
	return _bord(n, pres, y - Lieux.CARTON_HAUT, r) if pres < r else Vector4.ZERO


## Une forme droite, vue de côté : dehors, de combien on en est loin ; dessus, de combien on est
## au-dessus. L'arête est ronde : on glisse dessus sans accrocher.
static func _bord(n: Vector3, dehors: float, dessus: float, r: float) -> Vector4:
	if dehors > 0.0 and dessus > 0.0:
		var l := sqrt(dehors * dehors + dessus * dessus)
		if l >= r:
			return Vector4.ZERO
		var v := (n * dehors + Vector3.UP * dessus) / maxf(l, 1e-5)
		return Vector4(v.x, v.y, v.z, r - l)
	if dessus > dehors:
		return Vector4(0, 1, 0, r - dessus)
	return Vector4(n.x, n.y, n.z, r - dehors)


static func _haut(i: int, j: int) -> float:
	if i < 0 or j < 0 or i > 15 or j > 15:
		return 0.0
	return HAUTS[j][i] * 0.01


## Le fauteuil est rond et creux : sa pente dit de quel côté on glisse.
static func _fauteuil(q: Vector2, y: float, r: float) -> Vector4:
	var g := (q - FAUTEUIL.position) / CASE - Vector2(0.5, 0.5)
	var i := floori(g.x)
	var j := floori(g.y)
	var u := g.x - i
	var w := g.y - j
	var a := _haut(i, j)
	var b := _haut(i + 1, j)
	var c := _haut(i, j + 1)
	var d := _haut(i + 1, j + 1)
	var h := lerpf(lerpf(a, b, u), lerpf(c, d, u), w)
	if y > h + r + 0.02:
		return Vector4.ZERO
	var px := lerpf(b - a, d - c, w) / CASE
	var pz := lerpf(c - a, d - b, u) / CASE
	var n := Vector3(-px, 1.0, -pz)
	var l := n.length()
	n /= l
	return Vector4(n.x, n.y, n.z, r - (y - h) / l)


## Comment ça accroche à cet endroit.
static func accroche(p: Vector3) -> float:
	if Lieux.dehors.is_valid():
		return TAPIS
	if p.y > 0.2:
		return TISSU if p.x > 0.98 and p.z > -0.9 else PARQUET + 0.12
	if absf(p.x) < Piece.TAPIS.x * 0.5 and absf(p.z) < Piece.TAPIS.y * 0.5:
		return TAPIS
	return TISSU if COUSSIN.grow(0.05).has_point(Vector2(p.x, p.z)) else PARQUET


## La hauteur de ce qu'il y a là, vu de dessus.
static func dessus(p: Vector3) -> float:
	var h := 0.0
	var q := Vector2(p.x, p.z)
	if Lieux.carton and Lieux.BOITE.has_point(q):
		h = Lieux.CARTON_HAUT
	for b: Array in BOITES:
		if (b[0] as Rect2).has_point(q):
			h = maxf(h, b[1])
	for t: Array in TUBES:
		if q.distance_to(t[0]) < t[1]:
			h = maxf(h, t[2])
	if FAUTEUIL.has_point(q):
		var g := (q - FAUTEUIL.position) / CASE
		h = maxf(h, _haut(int(g.x), int(g.y)))
	return h
