class_name Poser
extends RefCounted
## Où une chose tient dans la pièce. Elle ne traverse ni les murs ni les autres ; elle s'aimante au
## mur en lui tournant le dos ; un vase va sur la table qui est dessous ; un cadre reste au mur.

const JEU := 0.018  ## deux meubles qui se touchent à peine ne se gênent pas
const AIMANT := 0.16  ## plus près du mur que ça, il s'y colle
const TOURNE := 0.50  ## et là, il lui tourne le dos
const LIBRES := ["plantes", "arbres", "fleurs", "potager"]  ## ce qui n'a ni devant ni dos
const BOUT := 0.10  ## ce qu'on laisse au bout d'un mur, à côté d'une fenêtre

var s: Salle
var charge: Array = []  ## ce que le meuble qu'on déplace emmène : il faut que ça passe aussi


func _init(salle: Salle) -> void:
	s = salle


## « sol », « dessus », « mur », « plafond », « tapis » ou « trou » (une fenêtre, une porte).
static func genre(o: Dictionary) -> String:
	if o.has("t"):
		return "tapis"
	if o.has("u"):
		return "trou"
	return Meubles.fiche(o.i).pose


## La place qu'il prend, vue d'en haut et dans son repère à lui (x, z).
static func rect(o: Dictionary) -> Rect2:
	if o.has("t"):
		var g := Salle.taille_du_tapis(o)
		return Rect2(-g * 0.5, g)
	var ce := Meubles.fiche(o.i)
	if ce.has("pied"):  # un arbre : son tronc ; ses branches passent au-dessus de tout
		var p: Array = ce.pied
		return Rect2(p[0], p[1], p[2] - p[0], p[3] - p[1])
	return Rect2(ce.coin[0], ce.coin[2], ce.taille[0], ce.taille[2])


static func tourne(q: Vector2, a: float) -> Vector2:
	return Vector2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a))


static func coins(o: Dictionary) -> PackedVector2Array:
	var r := rect(o)
	var l := PackedVector2Array()
	for q: Vector2 in [
		r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)
	]:
		l.append(tourne(q, o.get("a", 0.0)) + Vector2(o.x, o.z))
	return l


## Ce qu'il occupe à plat, dans la pièce.
static func entoure(o: Dictionary) -> Rect2:
	var l := coins(o)
	var r := Rect2(l[0], Vector2.ZERO)
	for q in l:
		r = r.expand(q)
	return r


## Ses volumes : [milieu, demi-tailles, angle]. Le feuillage ne gêne personne ; tout : on veut aussi
## pouvoir le montrer du doigt.
static func volumes(o: Dictionary, tout := false) -> Array:
	var ce := Meubles.fiche(o.i)
	var l := Meuble.boites_de(o, ce)
	if not tout:
		l = l.filter(func(b: Array) -> bool: return not b[3].get("feuille", false))
	if not l.is_empty():
		return l
	var c: Array = ce.coin
	var t: Array = ce.taille
	var m := Vector3(c[0] + t[0] * 0.5, c[1] + t[1] * 0.5, c[2] + t[2] * 0.5)
	var a: float = o.get("a", 0.0)
	var ici := Vector3(o.x, o.get("y", 0.0), o.z) + m.rotated(Vector3.UP, a)
	return [[ici, Vector3(t[0], t[1], t[2]) * 0.5, a]]


static func _se_genent(p: Array, q: Array) -> bool:
	if absf(p[0].y - q[0].y) > p[1].y + q[1].y - JEU:
		return false
	var d := Vector2(q[0].x - p[0].x, q[0].z - p[0].z)
	for a: float in [p[2], q[2]]:
		for axe: Vector2 in [tourne(Vector2.RIGHT, a), tourne(Vector2.DOWN, a)]:
			if absf(d.dot(axe)) > _portee(p, axe) + _portee(q, axe) - JEU:
				return false
	return true


static func _portee(b: Array, axe: Vector2) -> float:
	var x := absf(tourne(Vector2.RIGHT, b[2]).dot(axe))
	return b[1].x * x + b[1].z * absf(tourne(Vector2.DOWN, b[2]).dot(axe))


## Tient-il là où il est ? sauf : lui-même, et ce qu'il porte.
func tient(o: Dictionary, sauf: Array = []) -> bool:
	if not _tient(o, sauf):
		return false
	if not charge.is_empty() and not sauf.is_empty() and is_same(sauf[0], o):
		for q: Array in charge:
			if not _tient(q[0].merged(emmene(o, q), true), sauf):
				return false
	return true


## Où va ce qu'il porte, quand lui est là.
static func emmene(o: Dictionary, q: Array) -> Dictionary:
	var d := tourne(Vector2(q[1].x, q[1].z), o.get("a", 0.0))
	return {x = o.x + d.x, y = o.get("y", 0.0) + q[1].y, z = o.z + d.y, a = o.get("a", 0.0) + q[2]}


func _tient(o: Dictionary, sauf: Array) -> bool:
	match genre(o):
		"tapis":
			return s.bornes.has_point(Vector2(o.x, o.z))
		"trou":
			return _trou_tient(o)
		"mur":
			return _au_mur_tient(o, sauf)
	if not s.bornes.grow(0.012).encloses(entoure(o)):
		return false
	var lui := volumes(o)
	for m in s.meubles:
		if m.o in sauf:
			continue
		if (m.ce.pose == "plafond") != (genre(o) == "plafond"):
			continue
		var d := Vector2(m.o.x - o.x, m.o.z - o.z).length()
		if d > _rayon(m.o) + _rayon(o):
			continue
		for b: Array in volumes(m.o):
			for c: Array in lui:
				if _se_genent(b, c):
					return false
	return true


static func _rayon(o: Dictionary) -> float:
	var r := rect(o)
	return maxf(r.position.length(), r.end.length()) + 0.02


## Ce qu'il couvre du mur : de u à u, de bas en haut.
static func sur_le_mur(o: Dictionary) -> Rect2:
	var ce := Meubles.fiche(o.i)
	if o.has("u"):
		return Rect2(o.u - ce.large * 0.5, o.get("bas", ce.bas), ce.large, ce.haut)
	var u: float = o.x if Salle.en_travers(int(o.m)) else o.z
	var c: float = ce.coin[0]
	if int(o.m) in [1, 3]:  # vu de ce côté, sa droite est à gauche
		c = -c - ce.taille[0]
	return Rect2(u + c, o.y + ce.coin[1], ce.taille[0], ce.taille[1])


func _trou_tient(o: Dictionary) -> bool:
	var r := sur_le_mur(o)
	var b := s.bouts(int(o.m))
	if r.position.x < b.x + BOUT or r.end.x > b.y - BOUT or r.end.y > s.haut - 0.04:
		return false
	for t: Dictionary in s.plan.trous:
		if not is_same(t, o) and int(t.m) == int(o.m):
			var q := sur_le_mur(t)
			if r.position.x < q.end.x + BOUT and q.position.x < r.end.x + BOUT:
				return false
	for m in s.meubles:  # ni par-dessus un cadre
		if m.o.has("m") and int(m.o.m) == int(o.m) and sur_le_mur(m.o).intersects(r.grow(0.02)):
			return false
	return true


func _au_mur_tient(o: Dictionary, sauf: Array) -> bool:
	var r := sur_le_mur(o).grow(-0.01)
	var b := s.bouts(int(o.m))
	if r.position.x < b.x or r.end.x > b.y or r.position.y < 0.0 or r.end.y > s.haut:
		return false
	for t: Dictionary in s.plan.trous:
		if int(t.m) == int(o.m) and sur_le_mur(t).grow(0.03).intersects(r):
			return false
	var lui := volumes(o)
	for m in s.meubles:
		if m.o in sauf or m.ce.pose == "plafond":
			continue
		if m.o.has("m") and int(m.o.m) == int(o.m) and sur_le_mur(m.o).grow(-0.01).intersects(r):
			return false
		if m.ce.pose != "mur" and Vector2(m.o.x - o.x, m.o.z - o.z).length() < _rayon(m.o) + 1.5:
			for v: Array in volumes(m.o):
				for c: Array in lui:
					if _se_genent(v, c):
						return false
	return true


## Ce qui n'a rien à faire ici : un arbre au salon, un lustre au jardin. Vide : il est le bienvenu.
func refuse(quoi: String) -> String:
	var ce := Foyer.fiche(quoi)
	if s.a_ciel_ouvert():
		return "Dehors, il n'y a pas de plafond !" if ce.get("pose", "") == "plafond" else ""
	return "Ça, c'est pour le jardin." if ce.get("jardin", false) else ""


# ---------------------------------------------------------------- le mener quelque part


## Le doigt le mène là : un rayon de la caméra vise l'endroit où l'on veut son pied.
## Faux s'il ne vise rien. libre : on l'a tourné à la main, il ne se tourne plus tout seul.
func mene(o: Dictionary, de: Vector3, dir: Vector3, libre: bool, sauf: Array) -> bool:
	match genre(o):
		"mur", "trou":
			return _mene_au_mur(o, de, dir)
		"plafond":
			return _mene_a_plat(o, de, dir, s.haut)
		"dessus":
			return _mene_dessus(o, de, dir, sauf)
	if not _mene_a_plat(o, de, dir, 0.0):
		return false
	if genre(o) == "sol":
		aimante(o, libre)
	return true


func _mene_a_plat(o: Dictionary, de: Vector3, dir: Vector3, y: float) -> bool:
	if absf(dir.y) < 1e-4 or (y - de.y) / dir.y < 0.0:
		return false
	var p := de + dir * ((y - de.y) / dir.y)
	o.x = p.x
	o.z = p.z
	rentre(o)
	return true


## Il reste entre les murs.
func rentre(o: Dictionary) -> void:
	var r := entoure(o)
	var b := s.bornes
	if genre(o) == "tapis":  # un tapis peut passer un peu dessous les plinthes, pas au travers
		b = b.grow(0.0)
	for axe in 2:
		var c := "x" if axe == 0 else "z"
		if r.size[axe] >= b.size[axe]:
			o[c] = b.get_center()[axe]
		else:
			o[c] += maxf(b.position[axe] - r.position[axe], 0.0)
			o[c] -= maxf(r.end[axe] - b.end[axe], 0.0)


## Près d'un mur, il lui tourne le dos et se colle à lui.
func aimante(o: Dictionary, libre: bool) -> void:
	var r := entoure(o)
	var pres := TOURNE
	var k := -1
	for i in 4:
		var d := _loin_du_mur(i, r)
		if d < pres:
			pres = d
			k = i
	if k < 0:
		return
	if not libre and Meubles.fiche(o.i).rayon not in LIBRES:
		o.a = Salle.TOURS[k]
		rentre(o)
		r = entoure(o)
	for i in 4:
		var d := _loin_du_mur(i, r)
		if d < AIMANT and absf(wrapf(o.a * 2.0 / PI, -0.5, 0.5)) < 0.02:
			var v := Salle.VERS[i] as Vector3
			o.x -= v.x * d
			o.z -= v.z * d
	rentre(o)


func _loin_du_mur(k: int, r: Rect2) -> float:
	var b := s.bornes
	return [
		r.position.y - b.position.y,
		r.position.x - b.position.x,
		b.end.x - r.end.x,
		b.end.y - r.end.y
	][k]


## Le dessus de meuble que le doigt montre, le plus près de l'œil ; sinon, par terre.
func _mene_dessus(o: Dictionary, de: Vector3, dir: Vector3, sauf: Array) -> bool:
	var mieux := INF
	var la := Vector3.INF
	var sur: Meuble
	for m in s.meubles:
		if m.o in sauf or not m.visible:
			continue
		for d: Array in m.ce.get("dessus", []):
			var y: float = m.o.get("y", 0.0) + d[0]
			var t := (y - de.y) / dir.y if absf(dir.y) > 1e-4 else -1.0
			if t < 0.0 or t > mieux:
				continue
			var p := de + dir * t
			var q := tourne(Vector2(p.x - m.o.x, p.z - m.o.z), -(m.o.get("a", 0.0) as float))
			var r := Rect2(d[1], d[2], d[3] - d[1], d[4] - d[2])
			if r.grow(0.03).has_point(q):
				mieux = t
				q = q.clamp(r.position, r.end)
				var v := tourne(q, m.o.get("a", 0.0))
				la = Vector3(m.o.x + v.x, y, m.o.z + v.y)
				sur = m
	if sur == null:
		o.y = 0.0
		return _mene_a_plat(o, de, dir, 0.0)
	o.x = la.x
	o.y = la.y
	o.z = la.z
	return true


func _mene_au_mur(o: Dictionary, de: Vector3, dir: Vector3) -> bool:
	for k in s.vrais_murs():
		var n := Salle.VERS[k] as Vector3
		var plan := s.sur_le_mur(k, 0.0, 0.0)
		if dir.dot(n) >= -1e-4 or (de - plan).dot(n) <= 0.0:
			continue  # un mur qu'on ne voit pas
		var p := de + dir * ((plan - de).dot(n) / dir.dot(n))
		var u := p.x if Salle.en_travers(k) else p.z
		var b := s.bouts(k)
		if u < b.x - 0.3 or u > b.y + 0.3 or p.y < -0.4 or p.y > s.haut + 0.6:
			continue
		met_au_mur(o, k, u, p.y)
		return true
	return false


## Il glisse le long du mur sans en sortir.
func met_au_mur(o: Dictionary, k: int, u: float, y: float) -> void:
	var b := s.bouts(k)
	var ce := Meubles.fiche(o.i)
	o.m = k
	if o.has("u"):
		var l: float = ce.large * 0.5 + BOUT + 0.001
		o.u = clampf(u, b.x + l, maxf(b.x + l, b.y - l))
		return
	o.a = Salle.TOURS[k]
	o.y = clampf(y, -ce.coin[1] + 0.02, s.haut - ce.coin[1] - ce.taille[1] - 0.02)
	_au_mur(o, u)
	var r := sur_le_mur(o)
	_au_mur(o, u + maxf(b.x + 0.01 - r.position.x, 0.0) - maxf(r.end.x - b.y + 0.01, 0.0))


func _au_mur(o: Dictionary, u: float) -> void:
	var p := s.sur_le_mur(int(o.m), u, 0.0)
	o.x = p.x
	o.z = p.z


# ---------------------------------------------------------------- lui trouver une place


## Une place libre, la plus près de là. contre : d'abord le long des murs que l'on voit.
func cherche(o: Dictionary, pres: Vector3, sauf: Array = [], contre := false) -> bool:
	match genre(o):
		"tapis":
			o.x = pres.x
			o.z = pres.z
			rentre(o)
			return true
		"mur", "trou":
			return _cherche_au_mur(o, pres, sauf)
		"dessus":
			if _cherche_dessus(o, pres, sauf):
				return true
			o.y = 0.0
		"plafond":
			o.y = s.haut
		_:
			if contre and _cherche_contre(o, pres, sauf):
				return true
	var a: float = o.get("a", 0.0)
	for tour: float in [0.0, PI * 0.5]:
		o.a = wrapf(a + tour, -PI, PI)
		for i in 700:  # une spirale serrée
			var r := 0.085 * sqrt(i as float)
			o.x = pres.x + r * cos(i * 2.39996)
			o.z = pres.z + r * sin(i * 2.39996)
			rentre(o)
			if tient(o, sauf):
				return true
	o.a = a
	return false


func _cherche_contre(o: Dictionary, pres: Vector3, sauf: Array) -> bool:
	var mieux := INF
	var bon := {}
	for k in 4:
		if not s.mur_visible(k):
			continue
		o.a = Salle.TOURS[k]
		var b := s.bouts(k)
		var p := s.sur_le_mur(k, 0.0, 0.0, 0.0)
		var milieu := (b.x + b.y) * 0.5
		for i in 49:
			var u := milieu + (b.y - b.x) * 0.5 * (i / 24.0 - 1.0)
			o.x = u if Salle.en_travers(k) else p.x
			o.z = p.z if Salle.en_travers(k) else u
			rentre(o)
			var note := Vector2(o.x - pres.x, o.z - pres.z).length()
			note += 0.6 * float(_bouche(o, k))
			if note < mieux and tient(o, sauf):
				mieux = note
				bon = {x = o.x, z = o.z, a = o.a}
	o.merge(bon, true)
	return not bon.is_empty()


## Est-ce qu'il boucherait une porte ou une fenêtre ?
func _bouche(o: Dictionary, k: int) -> bool:
	var r := entoure(o)
	var haut: float = Meubles.fiche(o.i).taille[1]
	var de := r.position.x if Salle.en_travers(k) else r.position.y
	var a := r.end.x if Salle.en_travers(k) else r.end.y
	return s.trous(k).any(
		func(t: Dictionary) -> bool:
			var q := sur_le_mur(t)
			return q.position.y < haut and q.position.x < a and de < q.end.x
	)


func _cherche_dessus(o: Dictionary, pres: Vector3, sauf: Array) -> bool:
	var mieux := INF
	var bon := {}
	for m in s.meubles:
		if m.o in sauf:
			continue
		for d: Array in m.ce.get("dessus", []):
			if m.o.get("y", 0.0) + d[0] > 1.5:
				continue
			for i in 7:
				for j in 3:
					var q := Vector2(
						lerpf(d[1], d[3], (i + 0.5) / 7), lerpf(d[2], d[4], (j + 1) / 4.0)
					)
					var v := tourne(q, m.o.get("a", 0.0))
					o.x = m.o.x + v.x
					o.z = m.o.z + v.y
					o.y = m.o.get("y", 0.0) + d[0]
					var note := Vector2(o.x - pres.x, o.z - pres.z).length() + 0.1 * absf(o.y - 0.7)
					if note < mieux and tient(o, sauf):
						mieux = note
						bon = {x = o.x, y = o.y, z = o.z}
	o.merge(bon, true)
	return not bon.is_empty()


func _cherche_au_mur(o: Dictionary, pres: Vector3, sauf: Array) -> bool:
	var ce := Meubles.fiche(o.i)
	var mieux := INF
	var bon := {}
	for k in s.vrais_murs():
		var b := s.bouts(k)
		for i in 60:
			for y: float in [ce.get("y", 1.5), 1.0, 1.9]:
				met_au_mur(o, k, lerpf(b.x, b.y, (i + 0.5) / 60.0), y)
				var u: float = sur_le_mur(o).get_center().x
				var note := s.sur_le_mur(k, u, 0.0).distance_to(pres * Vector3(1, 0, 1))
				note += (0.0 if s.mur_visible(k) else 9.0) + absf(y - ce.get("y", 1.5)) * 2.0
				if note < mieux and tient(o, sauf):
					mieux = note
					bon = o.duplicate()
				if o.has("u"):
					break
	o.merge(bon, true)
	return not bon.is_empty()


# ---------------------------------------------------------------- ce qu'il porte


## Les choses posées dessus : elles le suivent.
func portes(o: Dictionary) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if o.has("t") or o.has("u"):
		return l
	for d: Array in Meubles.fiche(o.i).get("dessus", []):
		var y: float = o.get("y", 0.0) + d[0]
		var r := Rect2(d[1], d[2], d[3] - d[1], d[4] - d[2]).grow(0.04)
		for m in s.meubles:
			if is_same(m.o, o) or m.ce.pose != "dessus" or absf(m.o.get("y", 0.0) - y) > 0.03:
				continue
			var a := -(o.get("a", 0.0) as float)
			if m.o not in l and r.has_point(tourne(Vector2(m.o.x - o.x, m.o.z - o.z), a)):
				l.append(m.o)
	return l


## Ce que le doigt touche en premier : un meuble, puis un tapis, puis une fenêtre. null : rien.
func sous(de: Vector3, dir: Vector3) -> Node3D:
	var mieux := INF
	var quoi: Node3D
	for m in s.meubles:
		if not m.visible:
			continue
		for b: Array in volumes(m.o, true):
			var gros := (b[1] as Vector3) + Vector3.ONE * (0.03 if m.ce.pose != "sol" else 0.012)
			var a := Vector3.UP
			var o: Vector3 = (de - b[0]).rotated(a, -b[2])
			var t := _entre(o, dir.rotated(a, -b[2]), gros)
			if t >= 0.0 and t < mieux:
				mieux = t
				quoi = m
	if quoi:
		return quoi
	var sol := de + dir * (-de.y / dir.y) if dir.y < -1e-4 else Vector3.INF
	for i in range(s.tapis.size() - 1, -1, -1):
		var o: Dictionary = s.tapis[i].get_meta("o")
		var q := tourne(Vector2(sol.x - o.x, sol.z - o.z), -(o.get("a", 0.0) as float))
		if rect(o).has_point(q):
			return s.tapis[i]
	return s.trou_sous(de, dir)


## Là où un rayon entre dans une boîte ; -1 : il passe à côté.
static func _entre(o: Vector3, d: Vector3, demi: Vector3) -> float:
	var t0 := 0.0
	var t1 := INF
	for i in 3:
		if absf(d[i]) < 1e-6:
			if absf(o[i]) > demi[i]:
				return -1.0
			continue
		var a := (-demi[i] - o[i]) / d[i]
		var b := (demi[i] - o[i]) / d[i]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	return t0 if t0 <= t1 else -1.0
