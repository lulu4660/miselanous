class_name Habitat
extends RefCounted
## Une pièce meublée, vue par un chat : où il peut poser les pattes, sur quoi il sait monter et par
## où, et les coins qui lui plaisent. Tout se déduit de ce que tu as posé (Salle) ; Lieux s'en sert
## pour le guider.

const PAS := 0.05  ## taille d'une case de la carte (m)
const LOIN := 0.50  ## on ne mesure pas plus loin que ça
const DESSOUS := 0.45  ## plus haut, il passe dessous
const BOND := 1.16  ## d'un seul saut, du sol
const ETAPE := 0.95  ## et d'un meuble à l'autre
const TETE := 0.36  ## la place qu'il lui faut au-dessus de ses pattes
const DEVANT := 0.66  ## d'où il s'élance, avant de retomber là-haut
const TOUR := 16

static var _detours: Array[Vector4] = []

var salle: Salle
var coin := Vector2.ZERO
var cases := Vector2i.ONE
var air := PackedFloat32Array()  ## distance au premier meuble ou au premier mur, case par case
var dur := PackedFloat32Array()  ## pareil, mais dans une plante il peut passer la tête
var tout := PackedFloat32Array()  ## pareil, étagères et plateaux en hauteur compris
var libre := PackedByteArray()  ## 1 : on y va à pied depuis le milieu de la pièce
## les volumes : {c, d, a, t (le dessus), b (le dessous), m, mou, vide}
var boites: Array[Dictionary] = []
var perches: Array[Dictionary] = []
var centre := Vector3.ZERO  ## la place la plus dégagée : on y joue, on y mange


func _init(s: Salle) -> void:
	salle = s
	coin = s.bornes.position
	cases = Vector2i((s.bornes.size / PAS).ceil())
	_note_les_boites()
	_mesure()
	_trouve_le_centre()
	_relie()
	_note_les_perches()


# ---------------------------------------------------------------- les volumes


func _note_les_boites() -> void:
	for m in salle.meubles:
		var au_mur: bool = m.ce.get("pose", "sol") == "mur"
		var feuille: bool = m.ce.rayon == "plantes" or m.ce.taille[1] < 0.30
		for b: Array in m.boites():
			if b[3].get("feuille", false):  # on passe sous les branches
				continue
			var bas: float = b[0].y - b[1].y - m.o.get("y", 0.0)  # au-dessus de son propre pied
			var vide: bool = b[3].get("vide", false) and (bas > 0.12 or au_mur)
			_note(b[0], b[1], b[2], m, vide, b[3].get("mou", false), feuille)
		if m.ce.get("pose", "sol") == "sol":
			for v: Array in Meubles.volumes(m.o.i):
				var ici := m.vers(Vector3(v[0], v[1], v[2]))
				_note(ici, Vector3(v[3], v[4], v[5]), m.o.get("a", 0.0), m, false, false, false)
				boites[-1].fin = true
				boites[-1].mince = minf(v[3], v[5]) < 0.06  # un pied ne cache pas un chat
		if m.boites().is_empty() and m.ce.get("pose", "sol") == "sol" and m.ce.taille[1] > 0.10:
			var t: Array = m.ce.taille
			var c: Array = m.ce.coin
			var ici := Vector3(c[0] + t[0] * 0.5, c[1] + t[1] * 0.5, c[2] + t[2] * 0.5)
			var demi := Vector3(t[0], t[1], t[2]) * 0.5
			_note(m.vers(ici), demi, m.o.get("a", 0.0), m, false, false, feuille)
			boites[-1].flou = m.ce.rayon == "plantes"  # ce n'est que son feuillage


func _note(
	c: Vector3, d: Vector3, a: float, m: Meuble, vide: bool, mou: bool, feuille: bool
) -> void:
	boites.append(
		{
			c = c,
			d = d,
			a = a,
			cs = cos(a),
			sn = sin(a),
			t = c.y + d.y,
			b = c.y - d.y,
			m = m,
			mou = mou,
			vide = vide,
			feuille = feuille,
			flou = false,
			fin = false,
			mince = false
		}
	)


## Un point de la pièce, dans le repère d'une boîte (à plat).
static func dans(b: Dictionary, p: Vector2) -> Vector2:
	var x: float = p.x - b.c.x
	var z: float = p.y - b.c.z
	return Vector2(x * b.cs - z * b.sn, x * b.sn + z * b.cs)


## À quelle distance de cette boîte, à plat (moins que zéro : dedans).
static func loin_de(b: Dictionary, p: Vector2) -> float:
	var q := dans(b, p).abs() - Vector2(b.d.x, b.d.z)
	if q.x > 0.0 and q.y > 0.0:
		return q.length()
	return maxf(q.x, q.y)


# ---------------------------------------------------------------- la carte


func _mesure() -> void:
	air.resize(cases.x * cases.y)
	var r := salle.bornes
	for y in cases.y:
		var z := coin.y + (y + 0.5) * PAS
		var fond := minf(z - r.position.y - 0.02, r.end.y - 0.05 - z)
		for x in cases.x:
			var ici := coin.x + (x + 0.5) * PAS
			air[y * cases.x + x] = minf(minf(ici - r.position.x, r.end.x - ici), minf(fond, LOIN))
	dur = air.duplicate()
	tout = air.duplicate()
	for b in boites:
		if not b.vide and b.t >= 0.03:
			_creuse(b)


func _creuse(b: Dictionary) -> void:
	var tour := Vector2(
		absf(b.d.x * b.cs) + absf(b.d.z * b.sn), absf(b.d.x * b.sn) + absf(b.d.z * b.cs)
	)
	tour += Vector2(LOIN, LOIN)
	var ici := Vector2(b.c.x, b.c.z)
	var de := Vector2i(((ici - tour - coin) / PAS).floor()).clamp(Vector2i.ZERO, cases)
	var a := Vector2i(((ici + tour - coin) / PAS).ceil()).clamp(Vector2i.ZERO, cases)
	var hx: float = b.d.x
	var hz: float = b.d.z
	var cs: float = b.cs
	var sn: float = b.sn
	var au_sol: bool = b.b <= DESSOUS
	var plein: bool = au_sol and not b.feuille
	var ferme: bool = b.t >= 0.06 and not b.flou
	for y in range(de.y, a.y):
		var dz := coin.y + (y + 0.5) * PAS - ici.y
		var i := y * cases.x
		for x in range(de.x, a.x):
			var dx := coin.x + (x + 0.5) * PAS - ici.x
			var u := absf(dx * cs - dz * sn) - hx
			var v := absf(dx * sn + dz * cs) - hz
			var l := sqrt(u * u + v * v) if u > 0.0 and v > 0.0 else maxf(u, v)
			if au_sol and l < air[i + x]:
				air[i + x] = l
			if ferme and l < tout[i + x]:
				tout[i + x] = l
			if plein and l < dur[i + x]:
				dur[i + x] = l


func case_de(p: Vector2) -> Vector2i:
	return Vector2i(((p - coin) / PAS).floor()).clamp(Vector2i.ZERO, cases - Vector2i.ONE)


func point(c: Vector2i) -> Vector2:
	return coin + (Vector2(c) + Vector2(0.5, 0.5)) * PAS


## La valeur d'une carte à cet endroit précis, entre ses cases.
func lit(carte: PackedFloat32Array, p: Vector2) -> float:
	var gx := (p.x - coin.x) / PAS - 0.5
	var gy := (p.y - coin.y) / PAS - 0.5
	var dehors := 0.0
	if gx < 0.0 or gy < 0.0 or gx > cases.x - 1.0 or gy > cases.y - 1.0:
		var q := p.clamp(salle.bornes.position, salle.bornes.end)
		dehors = p.distance_to(q)
		gx = clampf(gx, 0.0, cases.x - 1.0)
		gy = clampf(gy, 0.0, cases.y - 1.0)
	var i := mini(int(gx), cases.x - 2)
	var j := mini(int(gy), cases.y - 2)
	var u := gx - i
	var v := gy - j
	var k := j * cases.x + i
	var haut := carte[k] + (carte[k + 1] - carte[k]) * u
	var bas := carte[k + cases.x] + (carte[k + cases.x + 1] - carte[k + cases.x]) * u
	return haut + (bas - haut) * v - dehors


static func vers(lacet: float, tangage: float) -> Vector3:
	return Vector3(sin(lacet) * cos(tangage), sin(tangage), cos(lacet) * cos(tangage))


## D'où le filmer pour qu'aucun meuble ne le cache : de combien tourner, monter et s'approcher, le
## moins possible. but : ce que vise la caméra ; d_ou : l'angle, la hauteur, le recul voulus ; lui :
## où il est ; sauf : le meuble où il est monté.
func point_de_vue(but: Vector3, d_ou: Vector3, lui: Vector3, sauf: Meuble, ici: Vector3) -> Vector3:
	var genent: Array[Dictionary] = []
	for b in boites:
		if b.mince or b.t < 0.28 or b.m == sauf or b.feuille and b.t < 0.5:
			continue
		if not b.m.visible and b.m.efface == 0:  # un mur effacé l'a emporté
			continue
		if but.distance_to(b.c) - b.d.length() < d_ou.z + 0.2:
			genent.append(b)
	if genent.is_empty():
		return Vector3.ZERO
	if _detours.is_empty():
		_note_les_detours()
	var cote := 1.0 if ici.x >= 0.0 else -1.0
	var garde := _se_voit([but, lui], d_ou, ici, genent)
	for v in _detours:
		if garde and v.w > _cout(ici) - 0.15:  # guère mieux : la vue ne bouge pas pour si peu
			return ici
		var ou := Vector3(v.x * cote, v.y, v.z)
		if _se_voit([but, lui], d_ou, ou, genent):
			return ou
	# cerné : on se penche au-dessus de lui ; sous une table, on se baisse et on s'approche
	var dessus := genent.any(
		func(b: Dictionary) -> bool: return Lieux.coupe(b, lui, Vector3.UP) < salle.haut
	)
	return Vector3(0.0, 0.0, 0.6) if dessus else Vector3(0.0, 0.6, 0.45)


func _se_voit(p: Array[Vector3], d_ou: Vector3, detour: Vector3, genent: Array[Dictionary]) -> bool:
	var tangage := d_ou.y + detour.y
	var oeil := p[0] + vers(d_ou.x + detour.x, tangage) * d_ou.z * (1.0 - detour.z)
	if detour.y > 0.0 and (tangage > 1.2 or oeil.y > salle.haut - 0.15):
		return false
	var d := p[1] - oeil
	var loin := d.length()
	for b in genent:
		if Lieux.coupe(b, oeil, d / loin) < loin - 0.10:
			return false
	return true


static func _cout(d: Vector3) -> float:
	return absf(d.x) + 1.1 * d.y + 2.2 * d.z


## Tous les détours possibles, du plus petit au plus grand.
static func _note_les_detours() -> void:
	for i in 14:
		for signe: float in [1.0, -1.0] if i > 0 else [1.0]:
			_detours.append(Vector4(signe * i * 0.16, 0.0, 0.0, 0.0))
	for haut: float in [0.0, 0.3, 0.6, 0.9]:
		for pres: float in [0.0, 0.3, 0.5]:
			for i in 7 if haut + pres > 0.0 else 0:
				for signe: float in [1.0, -1.0] if i > 0 else [1.0]:
					_detours.append(Vector4(signe * i * 0.42, haut, pres, 0.0))
	for i in _detours.size():
		_detours[i].w = _cout(Vector3(_detours[i].x, _detours[i].y, _detours[i].z))
	_detours.sort_custom(func(x: Vector4, y: Vector4) -> bool: return x.w < y.w)


## Là où il y a le plus de place, sans trop s'éloigner du milieu.
func _trouve_le_centre() -> void:
	var r := salle.bornes
	var voulu := r.get_center() + Vector2(0, -0.05)
	var mieux := -INF
	for y in range(6, cases.y - 6, 3):
		for x in range(6, cases.x - 6, 3):
			var p := point(Vector2i(x, y))
			var place := air[y * cases.x + x] * 2.0
			for k in 8:
				place += lit(air, p + Vector2.from_angle(TAU * k / 8.0) * 0.42)
			place -= 1.1 * p.distance_to(voulu)
			if air[y * cases.x + x] < 0.18:  # là, il ne tiendrait pas
				place -= 5.0
			if place > mieux:
				mieux = place
				centre = Vector3(p.x, 0, p.y)


## Tout ce qu'on atteint à pied depuis le milieu ; le reste est derrière des meubles.
func _relie() -> void:
	libre.resize(air.size())
	libre.fill(0)
	var c := case_de(Vector2(centre.x, centre.z))
	var file := PackedInt32Array([c.y * cases.x + c.x])
	libre[file[0]] = 1
	var i := 0
	while i < file.size():
		var k := file[i]
		i += 1
		var x := k % cases.x
		if x > 0:
			_gagne(k - 1, file)
		if x < cases.x - 1:
			_gagne(k + 1, file)
		if k >= cases.x:
			_gagne(k - cases.x, file)
		if k < air.size() - cases.x:
			_gagne(k + cases.x, file)


func _gagne(k: int, file: PackedInt32Array) -> void:
	if libre[k] == 0 and air[k] >= Lieux.LARGEUR:
		libre[k] = 1
		file.append(k)


func atteint(p: Vector2) -> bool:
	if not salle.bornes.has_point(p):
		return false
	var c := case_de(p)
	return libre[c.y * cases.x + c.x] == 1


# ---------------------------------------------------------------- là où il monte


func _note_les_perches() -> void:
	var numero := Lieux.PREMIER
	for m in salle.meubles:
		for s in _surfaces(m):
			var p := _perche(m, s)
			if not p.is_empty():
				p.id = numero
				perches.append(p)
			numero += 1
	# celles qu'on atteint du sol ; puis, de proche en proche, les autres
	var reste: Array[Dictionary] = []
	for p in perches:
		if not _du_sol(p):
			reste.append(p)
	var gagne := true
	while gagne and not reste.is_empty():
		gagne = false
		for p: Dictionary in reste.duplicate():
			if _d_une_autre(p, reste):
				reste.erase(p)
				gagne = true
	for p in reste:
		perches.erase(p)


## Les dessus d'un meuble où un chat tient : {genre, y, r (Rect2), petit, ...}
func _surfaces(m: Meuble) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p: Dictionary in m.ce.get("places", []):
		if (
			p.get("entree", "") == "x"
			or (p.genre == "nid" and m.o.get("y", 0.0) > 0.05 and p.y < 0.0)
		):
			continue
		var r: Array = p.r
		var rect := Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		l.append({genre = p.genre, y = p.y, r = rect, de = p})
	for d: Array in m.ce.get("dessus", []):
		var rect := Rect2(d[1], d[2], d[3] - d[1], d[4] - d[2])
		if minf(rect.size.x, rect.size.y) < 0.20 or maxf(rect.size.x, rect.size.y) < 0.30:
			continue
		var double := false
		for p in l:
			double = double or absf(p.y - (d[0] as float)) < 0.05 and rect.intersects(p.r)
		if double:
			continue
		l.append_array(_dessus(m, d[0], rect))
	return l


## Un dessus de meuble : une place par endroit dégagé, entre les choses qu'on y a posées.
func _dessus(m: Meuble, y: float, rect: Rect2) -> Array[Dictionary]:
	var a: float = m.o.get("a", 0.0)
	var p := {ici = Vector2(m.o.x, m.o.z), cs = cos(a), sn = sin(a)}
	var poses := _poses(m, m.o.get("y", 0.0) + y, p, rect, true)
	var profond := rect.get_center().y
	var libres: Array[Vector2] = []
	var de := rect.position.x
	var x := rect.position.x
	while x < rect.end.x + 0.04:
		var pris := x > rect.end.x
		for b in poses:
			pris = pris or loin_de(b, vers2(p, Vector2(x, profond))) < 0.05
		if pris:
			if x - de > 0.30:
				libres.append(Vector2(de, x))
			de = x + 0.04
		x += 0.04
	if libres.is_empty():
		libres.append(Vector2(rect.position.x, rect.end.x))
	var l: Array[Dictionary] = []
	for i in libres.size():
		var i_de := libres[i].x
		var n := 2 if libres[i].y - i_de > 1.15 else 1
		var pas := (libres[i].y - i_de) / n
		for k in n:
			var bon := Rect2(i_de + pas * k, rect.position.y, pas, rect.size.y)
			var g := bon.position.x
			var d := bon.end.x
			if k == 0:
				g = (libres[i - 1].y + g) * 0.5 if i > 0 else rect.position.x
			if k == n - 1:
				d = (libres[i + 1].x + d) * 0.5 if i + 1 < libres.size() else rect.end.x
			var r := Rect2(g, rect.position.y, d - g, rect.size.y)
			l.append({genre = "dur", y = y, r = r, bon = bon, de = {}})
	return l


## Ce qui est posé là, et ce qui est juste au-dessus : le meuble lui-même aussi (etage), si c'est
## une tablette sous un plateau. p : le repère du meuble.
func _poses(m: Meuble, haut: float, p: Dictionary, r: Rect2, etage: bool) -> Array[Dictionary]:
	var poses: Array[Dictionary] = []
	for b in boites:
		if b.m == m and (b.fin or not (etage and b.b > haut + 0.05)):
			continue
		if not b.vide and b.t > haut + 0.02 and b.b < haut + TETE:
			if loin_de(b, vers2(p, r.get_center())) < r.size.length() * 0.5:
				poses.append(b)
	for n in salle.meubles:  # les petites choses sans volume : un vase, une lampe
		if n != m and absf(n.o.get("y", 0.0) - haut) < 0.03 and n.boites().is_empty():
			var t: Array = n.ce.taille
			var c := Vector3(n.o.x, haut, n.o.z)
			poses.append({c = c, d = Vector3(t[0], t[1], t[2]) * 0.5, cs = 1.0, sn = 0.0})
	return poses


## Ses montants, ses étagères et sa hotte, à hauteur de chat au-dessus de cette surface.
func _montants(m: Meuble, haut: float) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for b in boites:
		if b.m == m and not (b.vide or b.mou or b.feuille or b.flou):
			if b.t > haut + 0.12 and b.b < haut + 0.30:
				l.append(b)
	return l


func _perche(m: Meuble, s: Dictionary) -> Dictionary:
	var a: float = m.o.get("a", 0.0)
	var haut: float = m.o.get("y", 0.0) + s.y
	if haut > 2.0 or (haut < 0.035 and s.genre != "nid"):
		return {}
	var r: Rect2 = s.r
	var p := {
		genre = s.genre,
		m = m,
		y = haut,
		r = r,
		a = a,
		cs = cos(a),
		sn = sin(a),
		ici = Vector2(m.o.x, m.o.z),
		petit = minf(r.size.x, r.size.y) < 0.27,
		cache = s.de.get("cache", false),
		chaud = s.de.get("chaud", false),
		grille = s.de.get("h", []),
		gn = s.de.get("n", []),
	}
	var etage: bool = s.de.is_empty() or s.genre != "nid" and m.ce.rayon == "chats"
	var poses := _poses(m, haut, p, r, etage)
	p.fins = [] if s.genre == "nid" or m.ce.rayon == "chats" else _montants(m, haut)
	var bon: Rect2 = s.get("bon", r)
	var marge := Vector2(minf(bon.size.x * 0.5, 0.15), minf(r.size.y * 0.5, 0.12))
	var dedans := Rect2(bon.position + marge, bon.size - marge * 2.0)
	var vise := bon.get_center() + Vector2(0, dedans.size.y * 0.10)
	var mieux := INF
	var ou := Vector2.ZERO
	for i in 7:
		for j in 4:
			var q := dedans.position + dedans.size * Vector2(i / 6.0, j / 3.0)
			var note := q.distance_to(vise)
			var monde := vers2(p, q)
			var serre := false
			for b: Dictionary in p.fins:
				serre = serre or loin_de(b, monde) < 0.04
			for b in poses:
				var l := loin_de(b, monde)
				serre = serre or l < 0.10
				note += 0.8 * maxf(0.20 - l, 0.0)
			if not serre and note < mieux:
				mieux = note
				ou = q
	if mieux == INF:
		return {}
	p.poses = poses
	p.dedans = dedans
	p.la = ou
	var la := vers2(p, ou)
	if s.genre != "dur":  # roulé en boule, son dos ne rentre pas dans le mur
		var b := salle.bornes.grow(-0.20)
		var mieux_la := la.clamp(b.position, b.end)
		var q := depuis2(p, mieux_la)
		mieux_la = vers2(p, q.clamp(r.position + Vector2(0.05, 0.05), r.end - Vector2(0.05, 0.05)))
		var gene := poses.any(func(x: Dictionary) -> bool: return loin_de(x, mieux_la) < 0.10)
		if not gene and not salle.a_ciel_ouvert():
			la = mieux_la
			p.la = depuis2(p, la)
	p.ou = Vector3(la.x, _haut(p, la), la.y)
	var c := vers2(p, r.get_center() if poses.is_empty() else ou)
	p.contre = Vector3(c.x, _haut(p, c), c.y)
	p.cap = _regarde(p)
	return p


## Sa hauteur exacte à cet endroit : un coussin n'est jamais plat.
static func _haut(p: Dictionary, q: Vector2) -> float:
	return p.y + (Lieux._bosse(p, depuis2(p, q)) if not p.grille.is_empty() else 0.0)


## D'un point du meuble (x, z) à la pièce.
static func vers2(p: Dictionary, q: Vector2) -> Vector2:
	return (p.ici as Vector2) + Vector2(q.x * p.cs + q.y * p.sn, -q.x * p.sn + q.y * p.cs)


static func depuis2(p: Dictionary, q: Vector2) -> Vector2:
	var d: Vector2 = q - p.ici
	return Vector2(d.x * p.cs - d.y * p.sn, d.x * p.sn + d.y * p.cs)


## Vers le devant du meuble, un peu tourné vers la pièce.
func _regarde(p: Dictionary) -> float:
	var face: float = p.a
	var vers := salle.bornes.get_center() + Vector2(0, 0.9) - Vector2(p.ou.x, p.ou.z)
	var ecart := angle_difference(face, atan2(vers.x, vers.y))
	if absf(ecart) > 2.2:  # le meuble tourne le dos à la pièce
		return face + ecart
	return face + clampf(ecart, -0.55, 0.55)


## D'où il saute, et où il retombe.
func _du_sol(p: Dictionary) -> bool:
	if p.y > BOND:
		return false
	var mieux := INF
	var nid: bool = p.genre == "nid"
	for k in TOUR:
		var a: float = p.a + TAU * k / TOUR
		if nid and k != 0:
			break
		var e := _elan(p, Vector2(sin(a), cos(a)))
		if e.is_empty():
			continue
		var de_face := absf(angle_difference(a, p.a))
		var note: float = e.loin + 0.16 * de_face + (0.35 if e.bord > 0.0 else 0.0)
		# plutôt du côté de la pièce que derrière
		note += 0.10 * (e.de as Vector3).distance_to(centre) + e.serre
		if note < mieux:
			mieux = note
			p.monte = e
	if mieux == INF:
		return false
	p.depuis = Lieux.SOL
	return true


func _elan(p: Dictionary, dir: Vector2) -> Dictionary:
	var ou := Vector2(p.ou.x, p.ou.z)
	var bord := 0.0
	var s := 0.12
	while s < 1.45:
		var q := ou + dir * s
		if lit(air, q) >= Lieux.LARGEUR + 0.015 and atteint(q):
			break
		s += 0.04
	if s >= 1.45:
		return {}
	var de := ou + dir * s
	# il se pose un peu en dedans du bord, puis il finit à pied
	var va := ou
	if p.genre != "nid":
		for i in 12:
			var plus := va + dir * 0.05
			var q := depuis2(p, plus)
			if not (p.dedans as Rect2).grow(0.005).has_point(q) or _gene(p.poses, plus, 0.10):
				break
			va = plus
	if p.fins.any(func(b: Dictionary) -> bool: return _croise(b, ou, va)):
		return {}
	var but: float = clampf(DEVANT, 0.0, 0.40 + p.y)
	while de.distance_to(va) < but:
		var plus := de + dir * 0.04
		if lit(air, plus) < Lieux.LARGEUR + 0.015 or not atteint(plus):
			break
		de = plus
	for b in boites:
		# un autre meuble presque aussi haut, sur la route : il saute par-dessus aussi
		var assez: float = p.y + (0.06 if b.m == p.m else -0.18)
		if (
			b.vide
			or b.b > p.y + 0.5
			or b.t < maxf(assez, 0.10)
			or (b.m == p.m and p.genre == "nid")
		):
			continue
		if _croise(b, de, va):
			bord = maxf(bord, b.t)
			if p.y < Lieux.MARCHE and b.m != p.m:  # il y entre à pied : rien ne doit barrer la route
				return {}
	if bord > p.y + 0.42:
		return {}
	# là d'où il s'élance, sa croupe a la place ; et il ne vole pas au ras d'un autre meuble
	var place := lit(air, de + dir * 0.22)
	if p.y > Lieux.MARCHE and lit(air, de + dir * 0.31) < 0.05:  # au retour, il se cognerait le nez
		return {}
	var serre := 0.0 if place > 0.09 else 0.45
	for b in boites:
		if b.m != p.m and not b.vide and b.t > 0.28 and b.t <= p.y + 0.06 and _croise(b, de, va):
			serre = maxf(serre, 0.40)
	return {
		serre = serre,
		de = Vector3(de.x, 0, de.y),
		vers = Vector3(va.x, _haut(p, va), va.y),
		loin = s,
		bord = maxf(bord - p.y + 0.10, 0.06) if bord > 0.0 else 0.0
	}


func _gene(poses: Array[Dictionary], p: Vector2, r: float) -> bool:
	for b in poses:
		if loin_de(b, p) < r:
			return true
	return false


## Le segment passe-t-il par cette boîte ?
static func _croise(b: Dictionary, de: Vector2, a: Vector2) -> bool:
	for i in range(1, 16):
		if loin_de(b, de.lerp(a, i / 16.0)) < 0.02:
			return true
	return false


## D'un meuble à l'autre : la marche d'en dessous.
func _d_une_autre(p: Dictionary, reste: Array[Dictionary]) -> bool:
	var mieux := INF
	for q in perches:
		if q in reste or q == p or (p.genre == "nid" and q.m != p.m):
			continue
		var monte: float = p.y - q.y
		var loin := Vector2(p.ou.x - q.ou.x, p.ou.z - q.ou.z).length()
		if monte > ETAPE or monte < -0.9 or loin > 1.15 or loin < 0.10:
			continue
		var de := _au_bord(q, Vector2(p.ou.x, p.ou.z))
		var va := _au_bord(p, de)
		var bouche := false
		for b in boites:
			var trop: float = maxf(p.y, q.y) + 0.30
			if not b.vide and b.m != p.m and b.m != q.m and b.t > trop and b.b < trop:
				bouche = bouche or _croise(b, de, va)
		if bouche:
			continue
		var note := loin + 0.5 * absf(monte - 0.35)
		if note < mieux:
			mieux = note
			p.depuis = q.id
			p.monte = {
				de = Vector3(de.x, q.y, de.y),
				vers = Vector3(va.x, p.y, va.y),
				loin = loin,
				bord = 0.0
			}
	return mieux < INF


## Le point de cette perche le plus près de là.
func _au_bord(p: Dictionary, vers: Vector2) -> Vector2:
	var d: Rect2 = p.dedans
	var q := depuis2(p, vers).clamp(d.position, d.end)
	var la := vers2(p, q)
	return la if not _gene(p.poses, la, 0.10) else Vector2(p.ou.x, p.ou.z)
