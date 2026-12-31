# gdlint: disable=max-public-methods
class_name Lieux
extends RefCounted
## La maison vue par un chat : par où passer, où monter, et ce qu'il y a d'intéressant à chaque
## endroit. Tout vient de la façon dont la pièce est meublée (maison/habitat.gd et maison/coins.gd).

enum { SOL, CARTON = 3, PREMIER = 10 }  ## et à partir de dix : chaque dessus de meuble a son numéro

const PAS := Habitat.PAS
const ELAN := 0.24  ## pour enjamber un bord, il part d'un peu plus loin
const LARGEUR := 0.13  ## la moitié d'un chat, plus un peu d'air
const CARTON_TAILLE := Vector2(0.48, 0.58)
const CARTON_HAUT := 0.20
const MARCHE := 0.21  ## plus bas, il monte d'un pas, sans sauter

static var chez: Habitat  ## la pièce où l'on est
static var coins: Coins
static var bords := {}  ## où sont posés le gobelet et le rouleau (Coins.bord)
static var perches := {}  ## numéro -> là où il monte (Habitat)
static var version := 0  ## la pièce vient de changer : les cartes sont à refaire

## La place au chaud change avec l'heure.
static var au_chaud := Vector3.ZERO
static var carton := false  ## il est là
## le carton, quand on l'a sorti : son tour (x, z)
static var boite := Rect2(-0.98, -0.12, 0.48, 0.58)
static var dehors := Callable()  ## en promenade, c'est le quartier qui dit où l'on passe
static var voisins := PackedVector3Array()  ## l'autre chat, par terre : des ronds (x, z, rayon)

static var _calcul := -1  ## la dernière image où un chat a cherché son chemin

var _carte := AStarGrid2D.new()
var _version := -1

# ---------------------------------------------------------------- la pièce


## La pièce vient d'être meublée, ou réaménagée.
static func installe(salle: Salle) -> void:
	chez = Habitat.new(salle)
	perches.clear()
	for p in chez.perches:
		perches[p.id] = p
	coins = Coins.new(chez)
	var loin: Array[Vector3] = []  # il s'assoit devant une lampe : rien dans ses pattes
	for l: Dictionary in les("lampe"):
		loin.append(l.ou)
	bords.gobelet = coins.bord(0.045, 0.030, loin)
	if not bords.gobelet.is_empty():
		loin.append(bords.gobelet.ou)
	bords.rouleau = coins.bord(0.053, 0.060, loin)
	version += 1
	Relief.installe(chez)
	au_chaud = coins.au_chaud()


static func bornes() -> Rect2:
	return chez.salle.bornes


## La place la plus dégagée : là où l'on joue, où l'on pose les bols.
static func centre() -> Vector3:
	return chez.centre


## Un point près du milieu, un peu en retrait pour qu'on le voie bien ; p : de combien à côté.
static func autour(p: Vector3) -> Vector3:
	var r := bornes().grow(-0.30)
	var x := clampf(chez.centre.x + p.x, r.position.x, r.end.x)
	return Vector3(x, p.y, clampf(chez.centre.z - 0.12 + p.z, r.position.y, r.end.y))


## Est-on au jardin ?
static func au_jardin() -> bool:
	return chez != null and chez.salle.a_ciel_ouvert()


## Est-ce que ça existe, ici ?
static func a(nom: String) -> bool:
	return nom in ["soleil", "carton"] or not (coins.tous.get(nom, []) as Array).is_empty()


## Tous les endroits de ce nom-là.
static func les(nom: String) -> Array:
	if nom in ["soleil", "carton"]:
		return [endroit(nom)]
	return coins.tous.get(nom, [])


## Le premier d'entre eux, tel qu'il est en ce moment ; {} s'il n'y en a pas.
static func endroit(nom: String) -> Dictionary:
	if nom == "soleil":
		return {ou = au_chaud, cap = 0.35, etage = SOL, vue = Vector2(0.0, 0.24), gout = 1.0}
	if nom == "carton":
		var c := boite.get_center()
		var ou := Vector3(c.x, 0.012, c.y - 0.10)
		return {ou = ou, cap = 0.0, etage = CARTON, vue = Vector2(0.12, 0.27), gout = 1.0}
	var l: Array = coins.tous.get(nom, [])
	return l[0] if not l.is_empty() else {}


## Le nom que porte cet endroit-là, en hauteur.
static func nom_de(etage: int) -> String:
	if etage == CARTON:
		return "carton"
	if litiere(etage):
		return "litiere"
	return "fauteuil" if mou(etage) else ("buffet" if perches.has(etage) else "")


## L'un d'eux, au hasard, selon ses goûts ; de préférence pas celui de l'autre chat, ni à l'autre
## bout.
static func tire(nom: String, de := Vector3.INF, pris := Callable()) -> Dictionary:
	var l := les(nom)
	var total := 0.0
	var poids := PackedFloat32Array()
	for d: Dictionary in l:
		var p: float = d.gout
		if pris.is_valid() and pris.call(d):
			p *= 0.001
		if de.is_finite():
			p /= 1.0 + 0.35 * de.distance_to(d.ou)
		total += p
		poids.append(p)
	var t := randf() * total
	for i in l.size():
		t -= poids[i]
		if t <= 0.0:
			return l[i]
	return l[-1] if not l.is_empty() else {}


static func perche(etage: int) -> Dictionary:
	return perches.get(etage, {})


## Là-haut, la place où il tient debout la plus proche de ce point.
static func tient_la(etage: int, p: Vector3) -> Vector3:
	var h: Dictionary = perches[etage]
	if h.genre != "dur":
		return h.ou
	var r: Rect2 = h.dedans
	var q := Habitat.depuis2(h, Vector2(p.x, p.z)).clamp(r.position, r.end)
	var la := Habitat.vers2(h, q)
	return h.ou if chez._gene(h.poses, la, 0.11) else Vector3(la.x, h.y, la.y)


## Un coussin, un lit, un fauteuil : on y dort. Sinon c'est du bois : on y surveille.
static func mou(etage: int) -> bool:
	return etage >= PREMIER and perches.has(etage) and perches[etage].genre != "dur"


## Leur bac : ni un lit, ni une cachette.
static func litiere(etage: int) -> bool:
	return perches.has(etage) and perches[etage].m.ce.has("bac")


static func bois(etage: int) -> bool:
	return etage >= PREMIER and perches.has(etage) and perches[etage].genre == "dur"


## Ce qu'il a sous lui, s'il n'est pas par terre : où il se tient, vers où il regarde.
static func la_haut(etage: int) -> Dictionary:
	if etage == CARTON:
		return endroit("carton")
	for l: Dictionary in les(nom_de(etage)):
		if l.etage == etage:
			return l
	var p := perche(etage)
	if p.is_empty():
		return {}
	return {ou = p.ou, contre = p.contre, cap = p.cap, etage = etage, vue = Coins.vue(p.cap, 0.12)}


## Les sauts, l'un après l'autre, pour monter là : [{de, vers, etage, sommet?, marche?}]
static func montee(etage: int, depuis := SOL) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if etage == CARTON:
		var c := boite.get_center()
		var s := {
			de = Vector3(c.x, 0, c.y - 0.64), vers = Vector3(c.x, 0.012, c.y - 0.01), etage = CARTON
		}
		s.sommet = 0.30
		return [s]
	var e := etage
	while e != SOL and e != depuis and perches.has(e) and l.size() < 6:
		var p: Dictionary = perches[e]
		var s := {de = p.monte.de, vers = p.monte.vers, etage = e}
		if p.monte.bord > 0.0:
			s.sommet = p.monte.bord
		if _a_pied(p):
			s.marche = true
			s.vers = p.ou
			var plus: Vector3 = (s.de - s.vers) * Vector3(1, 0, 1)
			var va: Vector3 = s.de + plus.normalized() * ELAN  # sinon il a déjà le nez dessus
			if chez.lit(chez.air, Vector2(va.x, va.z)) > LARGEUR + 0.02:
				s.de = va
		l.push_front(s)
		e = p.depuis
	return l


## Un panier, une marche : il y entre d'un pas. Une baignoire, non : il saute par-dessus le bord.
static func _a_pied(p: Dictionary) -> bool:
	var rebord: float = p.y + p.monte.bord - 0.10
	return p.y < MARCHE and p.depuis == SOL and rebord < 0.30


## Et pour redescendre.
static func descente(etage: int) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if etage == CARTON:
		var c := boite.get_center()
		var va := Vector3(c.x + 0.08, 0, c.y + 0.73)
		return [{de = Vector3(c.x, 0.012, c.y - 0.10), vers = va, etage = SOL, sommet = 0.30}]
	var e := etage
	while e != SOL and perches.has(e) and l.size() < 6:
		var p: Dictionary = perches[e]
		var s := {de = p.monte.vers, vers = p.monte.de, etage = p.depuis}
		if p.monte.bord > 0.0:
			s.sommet = p.monte.bord
		if _a_pied(p):
			s.marche = true
		elif p.depuis == SOL and p.y > 0.3:  # il retombe un peu plus loin qu'il n'était parti
			var plus: Vector3 = (s.vers - s.de) * Vector3(1, 0, 1)
			var va: Vector3 = s.vers + plus.normalized() * 0.10
			s.vers = va if chez.lit(chez.air, Vector2(va.x, va.z)) > LARGEUR + 0.02 else s.vers
		l.append(s)
		e = p.depuis
	return l


# ---------------------------------------------------------------- la carte


func _init() -> void:
	if chez:
		releve()


## La pièce, ou ce qu'il y a dedans, vient de changer.
func _a_jour() -> void:
	if _version != version and not dehors.is_valid():
		releve()


## Refait la carte : un meuble vient d'arriver, ou de partir.
func releve() -> void:
	_version = version
	_carte.region = Rect2i(Vector2i.ZERO, chez.cases)
	_carte.cell_size = Vector2(PAS, PAS)
	_carte.offset = chez.coin + Vector2(PAS, PAS) * 0.5
	_carte.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_carte.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE  # il fouille bien moins
	_carte.update()
	_carte.fill_solid_region(_carte.region, false)
	for y in chez.cases.y:
		for x in chez.cases.x:
			var c := Vector2i(x, y)
			var d := chez.air[y * chez.cases.x + x]
			if carton:
				d = minf(d, _du_carton(chez.point(c)))
			if d < LARGEUR or chez.libre[y * chez.cases.x + x] == 0:
				_carte.set_point_solid(c)
			elif d < 0.30:
				# il longe volontiers les murs, mais ne frôle pas les meubles
				_carte.set_point_weight_scale(c, 1.0 + 1.5 * (1.0 - smoothstep(0.13, 0.30, d)))


## Et par-dessus, l'autre chat : il bouge, alors on ne le note que le temps de chercher un chemin.
func _note_les_voisins(oui: bool) -> void:
	for v in voisins:
		var r := v.z + LARGEUR
		var ici := Vector2(v.x, v.y)
		var de := Vector2i(((ici - Vector2(r, r) - chez.coin) / PAS).floor())
		var fin := Vector2i(((ici + Vector2(r, r) - chez.coin) / PAS).ceil())
		for y in range(maxi(de.y, 0), mini(fin.y + 1, chez.cases.y)):
			for x in range(maxi(de.x, 0), mini(fin.x + 1, chez.cases.x)):
				var c := Vector2i(x, y)
				var p := chez.point(c)
				if p.distance_to(ici) < r:
					var plein := (
						oui or chez.libre[y * chez.cases.x + x] == 0 or meubles(p) < LARGEUR
					)
					_carte.set_point_solid(c, plein)


## Distance au premier obstacle : meuble, mur, ou l'autre chat.
static func air(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	return minf(meubles(p), des_voisins(p))


static func des_voisins(p: Vector2) -> float:
	var d := INF
	for v in voisins:
		d = minf(d, p.distance_to(Vector2(v.x, v.y)) - v.z)
	return d


static func _du_carton(p: Vector2) -> float:
	return p.distance_to(p.clamp(boite.position, boite.end))


## Au premier meuble ou au premier mur.
static func meubles(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	var d := chez.lit(chez.air, p)
	return minf(d, _du_carton(p)) if carton else d


## Pareil, mais dans une plante il peut passer la tête.
static func dur(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	var d := minf(chez.lit(chez.dur, p), des_voisins(p))
	return minf(d, _du_carton(p)) if carton else d


static func libre(p: Vector3) -> bool:
	return air(Vector2(p.x, p.z)) >= LARGEUR


func _case(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - chez.coin) / PAS).floor())
	c = c.clamp(Vector2i.ZERO, chez.cases - Vector2i.ONE)
	if not _carte.is_point_solid(c):
		return c
	# la case libre la plus proche
	for r in range(1, 70):
		var mieux := Vector2i(-1, -1)
		var pres := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1, 1 if absi(y) == r else 2 * r):
				var q := c + Vector2i(x, y)
				if _carte.is_in_boundsv(q) and not _carte.is_point_solid(q):
					var l := (_carte.get_point_position(q) - p).length()
					if l < pres:
						pres = l
						mieux = q
		if mieux.x >= 0:
			return mieux
	return c


## Y arrive-t-on à pied ?
static func on_y_va(p: Vector2) -> bool:
	return dehors.is_valid() or chez.atteint(p)


## Chercher un chemin ou une place, c'est long : un seul des deux chats par image.
static func mon_tour(etape: Dictionary) -> bool:
	var image := Engine.get_process_frames()
	if _calcul == image and etape.get("tour", 0) < 3:
		etape.tour = etape.get("tour", 0) + 1
		return false
	_calcul = image
	return true


## Le point libre le plus proche.
func accessible(p: Vector3) -> Vector3:
	var q := Vector2(p.x, p.z)
	if air(q) >= LARGEUR and on_y_va(q):
		return Vector3(p.x, 0, p.z)
	_a_jour()
	_note_les_voisins(true)
	var ou := _case(q)
	_note_les_voisins(false)
	if _carte.is_point_solid(ou):  # l'autre bouche tout : tant pis, sans lui
		ou = _case(q)
	var c := _carte.get_point_position(ou)
	return Vector3(c.x, 0, c.y)


## Le chemin le plus court qui contourne les meubles, en lignes droites.
func chemin(de: Vector3, vers: Vector3) -> PackedVector3Array:
	var a := Vector2(de.x, de.z)
	var b := Vector2(vers.x, vers.z)
	var pts := PackedVector2Array()
	if not voit(a, b):
		_a_jour()
		_note_les_voisins(true)
		pts = _carte.get_point_path(_case(a), _case(b))
		_note_les_voisins(false)
		if pts.is_empty():  # l'autre bouche le passage : il y va quand même, il aura bougé
			pts = _carte.get_point_path(_case(a), _case(b))
		if pts.is_empty():  # on n'y va pas à pied : au plus près, jamais à travers un meuble
			pts = _carte.get_point_path(_case(a), _case(b), true)
			b = pts[-1] if not pts.is_empty() else b
	var net := PackedVector3Array()
	var ici := a
	var i := 0
	while i < pts.size():
		var j := _au_plus_loin(ici, pts, i)
		if voit(ici, b) and not net.is_empty():
			break
		ici = pts[j]
		net.append(Vector3(ici.x, 0, ici.y))
		i = j + 1
	net.append(Vector3(b.x, 0, b.y))
	return net


## Le point du chemin le plus loin qu'il voit d'ici. On avance à grands pas, puis au plus juste :
## les essayer tous, dans une maison pleine, ferait sauter des images.
func _au_plus_loin(ici: Vector2, pts: PackedVector2Array, i: int) -> int:
	var loin := i
	var j := i
	var caches := 0
	while j < pts.size() - 1 and caches < 3:
		j = mini(j + 5, pts.size() - 1)
		caches += 1
		if voit(ici, pts[j]):
			loin = j
			caches = 0
	for q in range(mini(loin + 4, pts.size() - 1), loin, -1):
		if voit(ici, pts[q]):
			return q
	return loin


## Le même chemin, mais comme un chat le fait : il part dans le sens où il est tourné, s'incurve,
## et arrive déjà presque dans le bon sens. S'il n'y a pas la place, il garde les lignes droites.
func courbe(de: Vector3, cap_de: float, vers: Vector3, cap_vers := INF) -> PackedVector3Array:
	var droit := chemin(de, vers)
	var pts := PackedVector3Array([Vector3(de.x, 0, de.z)])
	pts.append_array(droit)
	if pts[0].distance_to(pts[-1]) < 0.35:
		return droit
	var sens := PackedVector3Array()
	for i in pts.size():
		var avant := (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector3.ZERO
		var apres := (pts[i + 1] - pts[i]).normalized() if i < pts.size() - 1 else Vector3.ZERO
		sens.append((avant + apres).normalized())
	sens[0] = _penche_vers(sens[0], cap_de, 2.3)
	if cap_vers != INF:
		sens[-1] = _penche_vers(sens[-1], cap_vers, 2.1)
	var net := PackedVector3Array()
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		var n := maxi(ceili(l / 0.09), 2)
		var elan := minf(l * 1.2, 0.95)
		for k in range(1, n + 1):
			var p := _hermite(pts[i], sens[i] * elan, pts[i + 1], sens[i + 1] * elan, float(k) / n)
			var place_ici := LARGEUR * 1.05
			if p.distance_to(pts[0]) < 0.2:
				place_ici = _au_bout(Vector2(de.x, de.z))
			elif p.distance_to(pts[-1]) < 0.2:
				place_ici = _au_bout(Vector2(vers.x, vers.z))
			if air(Vector2(p.x, p.z)) < place_ici:
				return droit
			net.append(p)
	return net


## La direction d, tournée vers cap, mais de pas plus que limite.
static func _penche_vers(d: Vector3, cap: float, limite: float) -> Vector3:
	var a := atan2(d.x, d.z)
	a += clampf(angle_difference(a, cap), -limite, limite)
	return Vector3(sin(a), 0, cos(a))


static func _hermite(a: Vector3, va: Vector3, b: Vector3, vb: Vector3, t: float) -> Vector3:
	var u := t * t
	var w := u * t
	return (
		a * (2.0 * w - 3.0 * u + 1.0)
		+ va * (w - 2.0 * u + t)
		+ b * (3.0 * u - 2.0 * w)
		+ vb * (w - u)
	)


## Peut-il aller tout droit de l'un à l'autre ?
static func voit(a: Vector2, b: Vector2) -> bool:
	var l := a.distance_to(b)
	var n := ceili(l / 0.04)
	var pres_de_a := _au_bout(a)
	var pres_de_b := _au_bout(b)
	var pas := l / maxi(n, 1)
	var i := 1
	while i < n:
		var k := float(i) / n
		var assez := LARGEUR
		if k * l < 0.25:
			assez = pres_de_a
		if (1.0 - k) * l < 0.25:
			assez = minf(assez, pres_de_b)
		var p := a.lerp(b, k)
		var d: float
		if dehors.is_valid():
			d = dehors.call(p)
		else:  # la même chose qu'air(), sans détour : on passe ici des centaines de fois
			d = chez.lit(chez.air, p)
			if carton:
				d = minf(d, _du_carton(p))
			if not voisins.is_empty():
				d = minf(d, des_voisins(p))
		if d < assez:
			return false
		# rien avant d : inutile de regarder à chaque pas
		i += 1 if dehors.is_valid() else maxi(int((d - LARGEUR - 0.02) / pas), 1)
	return true


## Un bout du chemin peut être tout près d'un meuble : il y va, ou il en vient. Mais pas plus près.
static func _au_bout(p: Vector2) -> float:
	return clampf(air(p) - 0.02, LARGEUR * 0.35, LARGEUR)


## Hauteur de ce qu'il a sous les pattes.
static func hauteur(etage: int, p: Vector3) -> float:
	if etage == SOL:
		return 0.0
	if etage == CARTON:
		return 0.012
	if not perches.has(etage):
		return 0.0
	var h: Dictionary = perches[etage]
	if h.y >= MARCHE and h.grille.is_empty():
		return h.y
	var q := Habitat.depuis2(h, Vector2(p.x, p.z))
	if not h.grille.is_empty():
		return h.y + _bosse(h, q)
	var r: Rect2 = h.r  # un panier, un petit lit : il y entre en marchant
	var loin := q.distance_to(q.clamp(r.position, r.end))
	return h.y * (1.0 - smoothstep(0.02, 0.09, loin))


## Le relief d'un coussin : de combien il monte ou descend à cet endroit (Habitat, places[].h).
static func _bosse(h: Dictionary, q: Vector2) -> float:
	var r: Rect2 = h.r
	var n := Vector2i(h.gn[0], h.gn[1])
	var g := ((q - r.position) / r.size).clamp(Vector2.ZERO, Vector2(0.9999, 0.9999))
	g *= Vector2(n - Vector2i.ONE)
	var i := int(g.x)
	var j := int(g.y)
	var k := j * n.x + i
	var t: Array = h.grille
	var haut := lerpf(t[k], t[k + 1], g.x - i)
	return lerpf(haut, lerpf(t[k + n.x], t[k + n.x + 1], g.x - i), g.y - j)


## Ce que le doigt montre : {etage, point}, ou {} si c'est un mur.
static func touche(origine: Vector3, dir: Vector3) -> Dictionary:
	var mieux := {}
	var pres := INF
	for b in chez.boites:
		if not b.m.visible:
			continue
		var loin := coupe(b, origine, dir)
		if loin < pres:
			pres = loin
			mieux = {etage = -1, point = origine + dir * loin, m = b.m}
	if carton:
		var t := Vector3(boite.size.x, CARTON_HAUT, boite.size.y)
		var b := AABB(Vector3(boite.position.x, 0, boite.position.y), t)
		var p: Variant = b.intersects_ray(origine, dir)
		if p != null and origine.distance_to(p) < pres:
			pres = origine.distance_to(p)
			mieux = {etage = CARTON, point = p}
	if dir.y < -0.01:
		var s := origine - dir * (origine.y / dir.y)
		if bornes().has_point(Vector2(s.x, s.z)) and origine.distance_to(s) < pres:
			return {etage = SOL, point = s}
	if mieux.get("etage", SOL) == -1:
		_ou_monter(mieux)
	return mieux


## Le doigt est sur un meuble : le dessus le plus proche, ou le sol devant lui.
static func _ou_monter(t: Dictionary) -> void:
	var mieux := INF
	var p: Vector3 = t.point
	t.etage = SOL
	for id: int in perches:
		var h: Dictionary = perches[id]
		var note := p.distance_to(h.ou) + (0.0 if h.m == t.m else 0.6)
		if (h.m == t.m or h.y > p.y - 0.12) and note < minf(mieux, 1.3):
			mieux = note
			t.etage = id


## À quelle distance ce rayon entre dans cette boîte ; INF s'il la manque.
static func coupe(b: Dictionary, o: Vector3, d: Vector3) -> float:
	var q: Vector3 = o - b.c
	var ici := Vector3(q.x * b.cs - q.z * b.sn, q.y, q.x * b.sn + q.z * b.cs)
	var va := Vector3(d.x * b.cs - d.z * b.sn, d.y, d.x * b.sn + d.z * b.cs)
	var p: Variant = AABB(-b.d, b.d * 2.0).intersects_ray(ici, va)
	return ici.distance_to(p) if p != null else INF
