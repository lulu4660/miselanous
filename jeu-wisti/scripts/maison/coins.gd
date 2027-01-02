class_name Coins
extends RefCounted
## Les endroits qui plaisent à un chat, dans la pièce telle que tu l'as meublée : la vitre, le
## soleil, le coussin, l'angle d'un meuble où frotter sa joue... Chaque nom mène à une liste : {ou,
## cap, etage, gout, vue, ...}. ou : le milieu de son corps ; cap : vers où il regarde ; vue : d'où
## la caméra le voit bien (tour, hauteur).

const JOUE := 0.13  ## il longe le meuble à cette distance
const NEZ := 0.275  ## du milieu de son corps à ce qu'il sent
const VERTS := ["plantes", "fleurs", "potager"]  ## ce qui sent bon
const VITRE := 0.63  ## assis devant, il a la place de regarder
const PAR_MEUBLE := 2
const ASSIS := Vector3(0.135, 0, 0.147)  ## il s'assoit à côté de ce qu'il pousse, et en retrait

var h: Habitat
var salle: Salle
var tous := {}


func _init(habitat: Habitat) -> void:
	h = habitat
	salle = h.salle
	tous = {
		"fauteuil": _perches(["mou", "nid"]),
		"buffet": _perches(["dur"]),
		"litiere": _perches(["nid"], true),
		"fenetre": _fenetres(),
		"coussin": _coussins(),
		"plante": _plantes(),
		"coin": _angles(),
		"tapis": _tapis(),
		"rideau": _rideaux(),
		"lampe": _lampes(),
		"porte": _portes(),
	}
	if salle.a_ciel_ouvert():
		tous.merge({"eau": _eaux(), "roule": _herbes(), "cloture": _clotures()})
		tous["flaque"] = _au_bord_des(salle.jardin.terrain.flaques)
	for nom: String in tous:
		var bons: Array = tous[nom].filter(_a_la_place)
		if not bons.is_empty() or nom == "coin":
			tous[nom].assign(bons)


## Sa croupe et son poitrail tiennent là, pas seulement le milieu de son corps.
func _a_la_place(c: Dictionary) -> bool:
	if c.etage != Lieux.SOL:
		return true
	var ou := Vector2(c.ou.x, c.ou.z)
	var dir := Vector2(sin(c.cap), cos(c.cap))
	if h.lit(h.air, ou - dir * 0.24) <= 0.08 or h.lit(h.air, ou + dir * 0.15) <= 0.06:
		return false
	# il y arrive par-derrière, ou bien il a la place de se retourner
	var derriere := ou - dir * 0.45
	return h.lit(h.air, ou) > 0.22 or h.lit(h.air, derriere) > 0.10 and h.atteint(derriere)


func _sol(p: Vector3, marge := 0.0) -> bool:
	var q := Vector2(p.x, p.z)
	return h.lit(h.air, q) >= Lieux.LARGEUR + marge and h.atteint(q)


## Le même point, à l'intérieur de la pièce.
static func dedans(p: Vector3, marge := 0.35) -> Vector3:
	var r := Lieux.bornes().grow(-marge)
	return Vector3(clampf(p.x, r.position.x, r.end.x), p.y, clampf(p.z, r.position.y, r.end.y))


static func cap(de: Vector3, a: Vector3) -> float:
	return atan2(a.x - de.x, a.z - de.z)


## Plutôt de face, et de côté quand il tourne le dos à la pièce.
static func vue(vers: float, haut := 0.20) -> Vector2:
	var c := wrapf(vers, -PI, PI)
	return Vector2(c * 0.55 if absf(c) < 1.3 else 0.55 * signf(c), haut)


func _au_sol(ou: Vector3, vers: float, gout := 1.0) -> Dictionary:
	return {ou = ou, cap = vers, etage = Lieux.SOL, gout = gout, vue = vue(vers)}


# ---------------------------------------------------------------- là-haut


func _perches(genres: Array, bac := false) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p in h.perches:
		if not p.genre in genres or p.petit and p.genre == "dur" or p.m.ce.has("bac") != bac:
			continue
		var gout := 1.0
		if p.genre == "dur":  # il préfère les hauteurs d'où l'on voit tout
			gout = 0.4 + clampf(p.y, 0.0, 1.4)
		elif p.genre == "nid":
			gout = 0.8
		if p.m.ce.rayon == "chats":  # c'est fait pour lui
			gout *= 1.8
		var d := {ou = p.ou, contre = p.contre, cap = p.cap, etage = p.id, gout = gout}
		if p.genre == "nid":
			d.vue = Vector2(wrapf(p.a + 0.18, -PI, PI), 0.10)
		else:
			d.vue = vue(p.cap, clampf(0.52 - 0.36 * p.y, 0.02, 0.36) if p.genre == "mou" else 0.10)
		l.append(d)
	return l


## Assis là, il n'a pas le fond du meuble devant le nez.
func _rien_devant(p: Dictionary, vers: Vector3) -> bool:
	var nez := Vector2(p.ou.x + vers.x * 0.16, p.ou.z + vers.z * 0.16)
	for b in h.boites:
		if b.m == p.m and not b.vide and b.t > p.y + 0.14 and b.b < p.y + 0.42:
			if h.loin_de(b, nez) < 0.05:
				return false
	return true


## Où il s'assoit pour regarder dehors.
func _fenetres() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for v in salle.vitres():
		var n: Vector3 = Salle.VERS[v.m]
		var dehors := atan2(-n.x, -n.z) - 0.14
		for p in h.perches:  # sur un meuble, juste devant
			var loin := (p.ou - salle.sur_le_mur(v.m, 0.0, 0.0)).dot(n) as float
			var u: float = p.ou.x if Salle.en_travers(v.m) else p.ou.z
			if (
				loin < 0.85
				and absf(u - v.u) < v.demi + 0.15
				and p.y > v.bas - 0.8
				and _rien_devant(p, -n)
				and p.y < v.bas + 0.5
			):
				var d := {
					ou = p.ou, cap = dehors, etage = p.id, gout = 1.6, vue = vue(dehors, 0.10)
				}
				l.append(d)
		for du: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8]:
			if absf(du) > v.demi:
				continue
			var ou := salle.sur_le_mur(v.m, v.u + du, 0.0, VITRE)
			if _sol(ou, 0.02):
				l.append(_au_sol(ou, dehors, 1.2 if v.bas < 0.4 else 0.35))
				break
	return l


# ---------------------------------------------------------------- par terre


## Le gros coussin : il se couche à côté, puis se laisse aller contre lui.
func _coussins() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for m in salle.meubles:
		if not m.ce.get("coussin", false) or m.o.get("y", 0.0) > 0.03:
			continue
		var t: Array = m.ce.taille
		var c: Array = m.ce.coin
		var face: float = c[2] + t[2] * 0.62
		for s: float in [1.0, -1.0]:
			var a: float = m.o.get("a", 0.0)
			var pose := m.vers(Vector3(s * t[0] * 0.64, 0.0, face + 0.19))
			var contre := m.vers(Vector3(s * t[0] * 0.50, 0.0, face + 0.033))
			if not _sol(Vector3(pose.x, 0, pose.z)):
				continue
			var d := _au_sol(Vector3(pose.x, 0, pose.z), wrapf(a - s * 2.077, -PI, PI))
			d.contre = Vector3(contre.x, 0, contre.z)
			d.vue = Vector2(wrapf(a - s * 0.30, -PI, PI), 0.26)
			l.append(d)
			break
	return l


## Autour d'une chose posée par terre : là où il aurait la place de la sentir.
func _autour(ou: Vector3, loin: float, gout := 1.0) -> Dictionary:
	var mieux := INF
	var la := Vector3.INF
	for k in 16:
		var p := ou + Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * loin
		if not _sol(p):
			continue
		var note := p.distance_to(h.centre)
		if note < mieux:
			mieux = note
			la = p
	return _au_sol(la, cap(la, ou), gout) if la.is_finite() else {}


## Là où on lui ouvre : assis, le nez contre la porte.
func _portes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if not Sorties.la_chatiere(salle.plan).is_empty():
		return l  # il a la sienne : il n'attend plus qu'on lui ouvre
	for t: Dictionary in salle.plan.trous:
		var ou := Sorties.devant(salle, t, 0.55)
		if Sorties.s_ouvre(t) and _sol(ou, 0.02):
			var n: Vector3 = Salle.VERS[int(t.m)]
			l.append(_au_sol(ou, atan2(-n.x, -n.z) - 0.10))
	return l


## Au bord d'un étang, d'un bassin : le nez au-dessus de l'eau.
func _eaux() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for m in salle.meubles:
		if not m.ce.get("boire", false) and not m.ce.get("poissons", false):
			continue
		var bas: bool = m.ce.get("poissons", false)  # à ras de terre : il peut boire
		var demi := Vector2(m.ce.taille[0], m.ce.taille[2]) * 0.5
		var mieux := INF
		var elu := {}
		for k in 16:
			var d := Vector2.from_angle(TAU * k / 16.0)
			var r := 1.0 / sqrt(pow(d.x / demi.x, 2.0) + pow(d.y / demi.y, 2.0))
			var p := m.vers(Vector3(d.x, 0, d.y) * (r + (0.20 if bas else 0.30)))
			p.y = 0.0
			var note := p.distance_to(h.centre)
			if note < mieux and _sol(p):
				mieux = note
				elu = _au_sol(p, cap(p, m.position))
				elu.boire = bas
		if not elu.is_empty():
			l.append(elu)
	return l


## Les pattes au bord d'une flaque, le nez au-dessus.
func _au_bord_des(ronds: Array[Vector3]) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for f in ronds:
		var milieu := Vector3(f.x, 0, f.y)
		var elu := {}
		var mieux := INF
		for k in 12:
			var d := Vector2.from_angle(TAU * k / 12.0) * (f.z * 0.72 + 0.16)
			var p := milieu + Vector3(d.x, 0, d.y)
			var note := p.distance_to(h.centre)
			if note < mieux and _sol(p):
				mieux = note
				elu = _au_sol(p, cap(p, milieu))
		if not elu.is_empty():
			l.append(elu)
	return l


## De la place pour se rouler, loin des bords.
func _herbes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var r := salle.bornes.grow(-0.9)
	for k in 24:
		var p := Vector3(
			r.position.x + r.size.x * fposmod(k * 0.7549 + 0.3, 1.0),
			0,
			r.position.y + r.size.y * fposmod(k * 0.5698 + 0.1, 1.0)
		)
		if _sol(p, 0.32):
			l.append(_au_sol(p, 0.6 - 0.05 * k))
			if l.size() >= 5:
				break
	return l


## Le long des clôtures : de là, il voit passer le monde.
func _clotures() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for m in 3:
		var n: Vector3 = Salle.VERS[m]
		var b := salle.bouts(m)
		for k: float in [0.5, 0.3, 0.7, 0.15, 0.85]:
			var ou := salle.sur_le_mur(m, lerpf(b.x, b.y, k), 0.0, 0.5)
			ou.y = 0.0
			if _sol(ou, 0.02):
				l.append(_au_sol(ou, atan2(-n.x, -n.z) + 0.12))
				break
	return l


func _plantes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for m in salle.meubles:
		var herbe: bool = m.ce.get("herbe", false)
		if m.ce.rayon not in VERTS and not herbe or m.o.get("y", 0.0) > 0.03:
			continue
		var r: float = clampf(maxf(m.ce.taille[0], m.ce.taille[2]) * 0.5, 0.06, 0.30)
		var d := _autour(Vector3(m.o.x, 0, m.o.z), r + NEZ, 2.0 if herbe else 1.0)
		if not d.is_empty():
			d.herbe = herbe
			l.append(d)
	return l


## Il frotte sa joue contre l'angle d'un meuble. par : il arrive par là, pour le longer.
func _angles() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for b in h.boites:
		if b.vide or b.feuille or b.fin or b.b > 0.13 or b.t < 0.30 or minf(b.d.x, b.d.z) < 0.02:
			continue
		var n := 0
		for k in 8:
			var sx := 1.0 if k & 1 else -1.0
			var sz := 1.0 if k & 2 else -1.0
			var en_x := k & 4 > 0  # il marche vers le bout de la face, en x ou en z
			var dir := Vector2(sx, 0) if en_x else Vector2(0, sz)
			var nor := Vector2(0, sz) if en_x else Vector2(sx, 0)
			var bout := Vector2(b.d.x * sx, b.d.z * sz)
			var ou := _vers(b, bout - dir * 0.24 + nor * JOUE)
			var par := _vers(b, bout - dir * 0.74 + nor * 0.32)
			if not _presque(ou) or not _sol(par, 0.02):
				continue
			var va := _vers(b, bout + dir) - _vers(b, bout)
			var d := _au_sol(ou, atan2(va.x, va.z) + 0.02)
			d.par = par
			var droite := _vers(b, bout - nor) - _vers(b, bout)
			d.cote = -1.0 if Vector2(-va.z, va.x).dot(Vector2(droite.x, droite.z)) > 0.0 else 1.0
			d.vue.y = 0.16
			l.append(d)
			n += 1
			if n >= PAR_MEUBLE:
				break
	return l


func _presque(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return h.lit(h.air, q) > JOUE - 0.05 and salle.bornes.grow(-0.2).has_point(q)


static func _vers(b: Dictionary, q: Vector2) -> Vector3:
	return Vector3(b.c.x + q.x * b.cs + q.y * b.sn, 0, b.c.z - q.x * b.sn + q.y * b.cs)


## Là où il fait ses griffes : un tapis, ou ce qui est fait pour.
func _tapis() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for mi in salle.tapis:
		var o: Dictionary = mi.get_meta("o")
		var t := Salle.taille_du_tapis(o) * 0.5
		for q: Vector2 in [Vector2(0.5, 0.5), Vector2(-0.5, 0.4), Vector2(0.3, -0.4), Vector2.ZERO]:
			var p := (
				mi.position + Vector3(q.x * t.x, 0, q.y * t.y).rotated(Vector3.UP, mi.rotation.y)
			)
			if minf(t.x, t.y) > 0.4 and _sol(Vector3(p.x, 0, p.z), 0.10):
				l.append(_au_sol(Vector3(p.x, 0, p.z), -0.9 if q.x >= 0.0 else 0.9))
				break
	return l


## Un rideau qui descend jusqu'au sol. la : où il plante ses griffes ; ou : d'où il saute.
func _rideaux() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for r in salle.rideaux:
		if Rideaux.MODELES[r.trou.r.i].coupe != "long":
			continue
		var demi: float = Meubles.fiche(r.trou.i).large * 0.5
		for s: float in [1.0, -1.0, 0.7, -0.7]:
			var u: float = r.trou.u + s * demi
			var ou := salle.sur_le_mur(r.mur, u + 0.09, 0.0, 0.70)
			if not _sol(ou, 0.03):
				continue
			var d := _au_sol(ou, atan2(-Salle.VERS[r.mur].x, -Salle.VERS[r.mur].z))
			d.la = salle.sur_le_mur(r.mur, u, 0.98, 0.165)
			d.vue.y = 0.12
			l.append(d)
			break
	return l


## Une lampe posée sur un meuble : il se met à côté, elle est à portée de sa patte gauche.
func _lampes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for q in salle.lampes():
		if q.has("fenetre"):
			continue
		var m: Meuble = q.meuble
		if m.ce.get("pose", "") != "dessus" or q.flamme:
			continue
		var pied := Vector2(m.o.x, m.o.z)
		var large: float = minf(maxf(m.ce.taille[0], m.ce.taille[2]) * 0.5, 0.20)
		for p in h.perches:
			if absf(p.y - (m.o.get("y", 0.0) as float)) > 0.04 or p.petit:
				continue
			var mieux := INF
			var ou := Vector3.INF
			for k in 24:
				var a := TAU * k / 24.0
				var la := pied + Vector2(sin(a), cos(a)) * (large + 0.25)
				var ici := Habitat.depuis2(p, la)
				if not (p.dedans as Rect2).grow(0.02).has_point(ici):
					continue
				var note := absf(ici.y - (p.dedans as Rect2).get_center().y)
				if note < mieux:
					mieux = note
					ou = Vector3(la.x, p.y, la.y)
			if ou.is_finite():
				var c := cap(ou, Vector3(pied.x, 0, pied.y)) - 0.87
				l.append(
					{
						ou = ou,
						cap = c,
						etage = p.id,
						gout = 1.0,
						vue = vue(c, 0.20),
						la = Vector3(pied.x, q.ou.y, pied.y),
						large = large * 0.98
					}
				)
				break
	return l


# ---------------------------------------------------------------- au chaud


## Au soleil le jour ; la nuit, devant le feu, contre le radiateur, près d'une petite lumière.
func au_chaud() -> Vector3:
	var la := Lumieres.tache()
	var allume := Heure.etat() in ["soir", "nuit"]
	if la.is_finite() and not allume:
		var mieux := INF
		var ou := Vector3.INF
		for y in range(-5, 6):
			for x in range(-5, 6):
				var p := la + Vector3(x, 0, y) * 0.14
				if _sol(p, 0.10) and Lumieres.au_soleil(p + Vector3(0, 0.05, 0)) > 0.55:
					var note := p.distance_to(la)
					if note < mieux:
						mieux = note
						ou = p
		if ou.is_finite():
			return ou
	for m in salle.meubles:
		if m.ce.has("feu") and allume or m.ce.get("chaud", false):
			var ou := m.vers(
				Vector3(0, 0, m.ce.taille[2] * 0.5 + (0.62 if m.ce.has("feu") else 0.24))
			)
			ou.y = 0.0
			if _sol(ou, 0.03):
				return ou
	if allume:
		for q in salle.lampes():
			if q.ou.y < 0.7:
				var d := _autour(Vector3(q.ou.x, 0, q.ou.z), 0.50)
				if not d.is_empty():
					return d.ou
	for mi in salle.tapis:
		var p := Vector3(mi.position.x, 0, mi.position.z)
		if _sol(p, 0.12):
			return p
	return h.centre


# ---------------------------------------------------------------- ce qu'il fait tomber


## Un bord de meuble d'où quelque chose peut tomber : {id, y, a, bord, de, a_bout}, du plus grand au
## plus petit.
func rebords() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p in h.perches:
		if p.genre != "dur" or p.petit or p.y < 0.34 or p.y > 1.15 or p.r.size.y < 0.30:
			continue
		var front := Habitat.vers2(p, Vector2(p.r.get_center().x, p.r.end.y + 0.02))
		var n := Vector2(p.sn, p.cs)
		if h.lit(h.air, front + n * 0.28) < 0.12:  # rien ne doit gêner la chute
			continue
		var d: Rect2 = p.dedans
		l.append(
			{
				id = p.id,
				y = p.y,
				a = p.a,
				bord = Vector3(front.x, p.y, front.y),
				de = d.position.x - p.r.get_center().x,
				fin = d.end.x - p.r.get_center().x,
				p = p
			}
		)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fin - a.de > b.fin - b.de)
	return l


## Au bord d'un de ces meubles, une petite chose à faire tomber, avec la place de s'asseoir juste à
## côté : {id, y, repere, siege, cap, de, fin, ou} ; {} s'il n'y en a pas.
## repere : x le long du bord, y vers le haut, z vers le vide. loin : ce qui prend déjà de la place.
func bord(retrait: float, large: float, loin: Array[Vector3] = []) -> Dictionary:
	for r in rebords():
		var rep := Transform3D(Basis(Vector3.UP, r.a), r.bord)
		var saut := rep.affine_inverse() * (r.p.monte.vers as Vector3)  # là où il arrive et repart
		var u: float = r.fin - ASSIS.x
		while u >= r.de - 0.145:
			var ou := rep * Vector3(u, 0, -retrait)
			var siege := rep * Vector3(u + ASSIS.x, 0, -retrait - ASSIS.z)
			if (
				not h._gene(r.p.poses, Vector2(ou.x, ou.z), large + 0.03)
				and not h._gene(r.p.poses, Vector2(siege.x, siege.z), 0.12)
				and absf(u - saut.x) > 0.19
				and loin.all(func(p: Vector3) -> bool: return ou.distance_to(p) > 0.222)
			):
				return {
					id = r.id,
					y = r.y,
					repere = Transform3D(rep.basis, rep * Vector3(u, 0, 0)),
					ou = ou,
					siege = siege,
					cap = r.a - 0.42,
					de = r.p.r.position.x - r.p.r.get_center().x - u,
					fin = r.p.r.end.x - r.p.r.get_center().x - u
				}
			u -= 0.025
	return {}
