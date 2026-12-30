class_name Relief
## La pièce en volumes, pour tout ce qui tombe, glisse ou roule : le sol, les murs, les meubles.
## Les volumes sont ceux de Habitat ; on ne regarde que les plus proches.

const MAILLE := 0.4  ## les meubles sont rangés par carreaux de cette taille (m)
const RAYON := 0.26  ## la plus grosse boule qu'on viendra poser là
const RIEN: Array[Dictionary] = []

## Le parquet ciré glisse, le tapis accroche, et les coussins retiennent.
const PARQUET := 0.24
const TAPIS := 0.75
const TISSU := 0.9

static var en_main := false  ## on le porte : le carton s'écarte, il n'y reste pas coincé

static var _murs := Rect2(-2.4, -2.0, 4.8, 4.6)
static var _la := {}  ## carreau -> les volumes qu'on peut y toucher
static var _tapis: Array[Array] = []  ## [milieu, cos, sin, demi-taille, rond]
static var _haut := 0.0  ## au-dessus, il n'y a plus rien


static func installe(h: Habitat) -> void:
	_murs = h.salle.bornes
	_la.clear()
	_tapis.clear()
	_haut = 0.0
	for b in h.boites:
		if b.vide or b.t < 0.015:
			continue
		_haut = maxf(_haut, b.t)
		var tour := Vector2(
			absf(b.d.x * b.cs) + absf(b.d.z * b.sn), absf(b.d.x * b.sn) + absf(b.d.z * b.cs)
		)
		tour += Vector2(RAYON, RAYON)
		var ici := Vector2(b.c.x, b.c.z)
		var de := Vector2i(((ici - tour) / MAILLE).floor())
		var a := Vector2i(((ici + tour) / MAILLE).floor())
		for y in range(de.y, a.y + 1):
			for x in range(de.x, a.x + 1):
				var c := Vector2i(x, y)
				if not _la.has(c):
					var l: Array[Dictionary] = []
					_la[c] = l
				_la[c].append(b)
	for mi in h.salle.tapis:
		var o: Dictionary = mi.get_meta("o")
		var a: float = o.get("a", 0.0)
		var rond: bool = Meubles.revetement("tapis", o.t).get("rond", false)
		var t := Salle.taille_du_tapis(o) * (0.443 if rond else 0.5)
		_tapis.append([Vector2(o.x, o.z), cos(a), sin(a), t, rond])


static func _pres(p: Vector3) -> Array[Dictionary]:
	return _la.get(Vector2i(floori(p.x / MAILLE), floori(p.z / MAILLE)), RIEN)


## Ce qu'une boule rencontre, à part le sol : la direction où elle est repoussée, et de combien
## (w) ; w <= 0 : rien.
static func obstacle(p: Vector3, r: float) -> Vector4:
	if Lieux.dehors.is_valid() or p.y < r - 0.12:  # sous le sol, c'est lui qui la remonte d'abord
		return Vector4.ZERO
	var mieux := mur(p, r)
	if Lieux.carton and not en_main and p.y < Lieux.CARTON_HAUT + r:
		mieux = _garde(mieux, _parois(Vector2(p.x, p.z), p.y, r))
	if p.y > _haut + r:
		return mieux
	for b in _pres(p):
		if p.y < b.t + r and p.y > b.b - r:
			var o := _boite(p, r, b)
			if o.w > mieux.w:
				mieux = o
	return mieux


## Les quatre murs seulement.
static func mur(p: Vector3, r: float) -> Vector4:
	var mieux := Vector4.ZERO
	var x0 := _murs.position.x + r - p.x
	var x1 := p.x + r - _murs.end.x
	var z0 := _murs.position.y + 0.02 + r - p.z
	var z1 := p.z + r - _murs.end.y + 0.05
	if x0 > 0.0:
		mieux = Vector4(1, 0, 0, x0)
	if x1 > mieux.w:
		mieux = Vector4(-1, 0, 0, x1)
	if z0 > mieux.w:
		mieux = Vector4(0, 0, 1, z0)
	if z1 > mieux.w:
		mieux = Vector4(0, 0, -1, z1)
	return mieux


static func _garde(a: Vector4, b: Vector4) -> Vector4:
	return b if b.w > a.w else a


## Une boîte tournée. Ses arêtes sont rondes : on glisse dessus sans accrocher.
static func _boite(p: Vector3, r: float, b: Dictionary) -> Vector4:
	var x: float = p.x - b.c.x
	var z: float = p.z - b.c.z
	var cs: float = b.cs
	var sn: float = b.sn
	var u := x * cs - z * sn
	var w := x * sn + z * cs
	var dx := absf(u) - (b.d.x as float)
	var dz := absf(w) - (b.d.z as float)
	if dx >= r or dz >= r:
		return Vector4.ZERO
	var su := signf(u) if u != 0.0 else 1.0
	var sw := signf(w) if w != 0.0 else 1.0
	var dy: float = maxf(p.y - b.t, b.b - p.y)
	var sy := 1.0 if p.y - (b.t as float) > (b.b as float) - p.y else -1.0
	if dx <= 0.0 and dz <= 0.0 and dy <= 0.0:
		return _sort(p, r, b, Vector4(dx, dz, su, sw))
	var ox := maxf(dx, 0.0)
	var oy := maxf(dy, 0.0)
	var oz := maxf(dz, 0.0)
	var l := sqrt(ox * ox + oy * oy + oz * oz)
	if l >= r:
		return Vector4.ZERO
	ox *= su / l
	oz *= sw / l
	return Vector4(ox * cs + oz * sn, oy * sy / l, -ox * sn + oz * cs, r - l)


## Dedans : il ressort par le côté le plus proche ; contre un mur, ce côté-là n'existe pas.
static func _sort(p: Vector3, r: float, b: Dictionary, d: Vector4) -> Vector4:
	var creux: float = b.t - p.y
	var n := Vector3.UP
	if b.b > 0.10 and p.y - (b.b as float) < creux:
		creux = p.y - b.b
		n = Vector3.DOWN
	var dedans := _murs.grow(-0.03).expand(Vector2(p.x, p.z))
	for k in 4:
		var en_x := k < 2
		var s := (d.z if en_x else d.w) * (1.0 if k % 2 == 0 else -1.0)
		var demi: float = b.d.x if en_x else b.d.z
		var dx := d.x if en_x else d.y
		var loin := -dx if k % 2 == 0 else 2.0 * demi + dx
		if loin >= creux:
			continue
		var v := Vector3(s * b.cs, 0, -s * b.sn) if en_x else Vector3(s * b.sn, 0, s * b.cs)
		if dedans.has_point(Vector2(p.x, p.z) + Vector2(v.x, v.z) * (loin + 0.02)):
			creux = loin
			n = v
	return Vector4(n.x, n.y, n.z, r + creux)


## Les quatre bords minces du carton : on s'y cogne des deux côtés, et on tombe dedans.
static func _parois(q: Vector2, y: float, r: float) -> Vector4:
	var b := Lieux.boite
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
## au-dessus.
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


## Ce qu'il y a juste sous ce point : {} si c'est le sol.
static func _dessous(p: Vector3) -> Dictionary:
	var mieux := {}
	for b in _pres(p):
		if b.t < p.y + 0.06 and (mieux.is_empty() or b.t > mieux.t):
			var q := Habitat.dans(b, Vector2(p.x, p.z)).abs()
			if q.x < b.d.x + 0.03 and q.y < b.d.z + 0.03:
				mieux = b
	return mieux


## Comment ça accroche à cet endroit.
static func accroche(p: Vector3) -> float:
	if Lieux.dehors.is_valid():
		return TAPIS
	if p.y > 0.09:
		var b := _dessous(p)
		if not b.is_empty() and b.t > 0.06:
			var tissu: bool = b.mou or b.m.ce.rayon in ["assises", "lits", "chats"]
			return TISSU if tissu else PARQUET + 0.12
	return TAPIS if sur_un_tapis(p) else PARQUET


static func sur_un_tapis(p: Vector3) -> bool:
	for t in _tapis:
		var d := Vector2(p.x, p.z) - (t[0] as Vector2)
		var q := Vector2(d.x * t[1] - d.y * t[2], d.x * t[2] + d.y * t[1])
		if t[4]:
			if (q / (t[3] as Vector2)).length() < 1.0:
				return true
		elif absf(q.x) < t[3].x and absf(q.y) < t[3].y:
			return true
	return false


## La hauteur de ce qu'il y a là, vu de dessus, jusqu'à celle-ci.
static func dessus(p: Vector3, plafond := 1.35, sauf: Meuble = null) -> float:
	var h := 0.0
	var q := Vector2(p.x, p.z)
	if Lieux.carton and Lieux.boite.has_point(q):
		h = Lieux.CARTON_HAUT
	for b in _pres(p):
		if b.t > h and b.t < plafond and b.m != sauf and Habitat.loin_de(b, q) < 0.0:
			h = b.t
	return h
