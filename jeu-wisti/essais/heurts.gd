class_name Heurts
extends RefCounted
## Ce qui se traverse : à chaque image, la chair de chaque chat (les boules de Pantin, et sa queue)
## contre les murs, les meubles et l'autre chat. On note combien de temps, et de combien.

const TOLERE := 0.012  ## les poils s'écrasent un peu (m)
const PARTS := ["corps", "tete", "patte", "queue"]

var duo: Duo
var temps := {}  ## « contre quoi, quoi, dans quelle posture » -> [secondes, au pire]
var pires := []  ## les pires moments : [profondeur, texte]
var total := {}  ## « contre quoi, quoi » -> secondes
var images := 0
var dt := 1.0 / 30.0
var bavard := false
var _os := PackedInt32Array()
var _ou := PackedVector3Array()
var _r := PackedFloat32Array()
var _part := PackedInt32Array()
var _la := [PackedVector3Array(), PackedVector3Array()]
var _depuis := {}


func _init(d: Duo) -> void:
	duo = d
	var s: Skeleton3D = d.chats[0].squelette
	var n := Pantin.BOULES.size()
	for k in 2:
		for i in range(Pantin.PREMIERE_PATTE if k == 1 else 0, n):
			var b: Array = Pantin.BOULES[i]
			var os: String = Corps.NOMS[Pantin.MORCEAUX[b[0]][0] + 10 * k][0]
			var part := 0 if b[0] < Pantin.COU else (1 if b[0] <= Pantin.CRANE else 2)
			_met(s, os, (b[1] as Vector3) * Vector3(1.0 - 2.0 * k, 1, 1), b[2], part)
	for i in range(2, 8):
		var os := s.find_bone("queue%d" % i)
		_met(s, "queue%d" % i, s.get_bone_global_rest(os).origin, 0.016, 3)


func _met(s: Skeleton3D, os: String, p: Vector3, r: float, part: int) -> void:
	var i := s.find_bone(os)
	_os.append(i)
	_ou.append(s.get_bone_global_rest(i).affine_inverse() * p)
	_r.append(r)
	_part.append(part)


func releve(texte := "") -> void:
	images += 1
	if images < 90:  # les meubles viennent de tomber du ciel
		return
	for k in duo.chats.size():
		var c := duo.chats[k]
		var s := c.squelette
		var g := s.global_transform
		var l := PackedVector3Array()
		for i in _os.size():
			l.append(g * (s.get_bone_global_pose(_os[i]) * _ou[i]))
		_la[k] = l
	for k in duo.chats.size():
		var c := duo.chats[k]
		if not c.visible or c.porter.actif or c.cascade.actif() or c.allure.passage:
			continue
		var vus := {}
		for i in _os.size():
			var p: Vector3 = _la[k][i]
			var r := _r[i] * c.taille
			var o := Relief.mur(p, r)
			var creux := o.w - TOLERE
			var quoi := "mur"
			for b in Relief._pres(p):
				if b.m == c.allure.solide.niche:
					continue
				if b.flou or b.t < 0.06 or p.y > b.t + r or p.y < b.b - r:
					continue
				o = Relief._boite(p, r, b)
				# posé dessus, il s'enfonce dans son coussin
				var mou: bool = b.mou or b.m.ce.rayon in ["assises", "lits", "chats"]
				mou = mou or (c.etage != Lieux.SOL and o.y > 0.5)
				var de := o.w - (0.045 if mou else TOLERE)
				if de > creux:
					creux = de
					quoi = b.m.o.i
			if creux > 0.0:
				_note(vus, quoi, _part[i], creux)
			if k == 0 and duo.chats.size() > 1 and _visible(duo.chats[1]):
				for j in _os.size():
					var t := duo.chats[1].taille
					var e := (r + _r[j] * t) * 0.92 - p.distance_to(_la[1][j]) - TOLERE
					if e > 0.0:
						var pire := maxi(_part[i], _part[j]) if _part[i] != _part[j] else _part[i]
						_note(vus, "CHAT", pire, e)
		for cle: String in vus:
			_compte(c, k, cle, vus[cle], texte)


func _visible(c: Chat) -> bool:
	return c.visible and not c.porter.actif and not c.cascade.actif()


func _note(vus: Dictionary, quoi: String, part: int, de: float) -> void:
	var cle: String = quoi + " " + PARTS[part]
	vus[cle] = maxf(vus.get(cle, 0.0), de)


func _compte(c: Chat, k: int, cle: String, de: float, texte: String) -> void:
	total[cle] = total.get(cle, 0.0) + dt
	var fait: String = c._etape.get("fais", "-")
	var quand := "%s %s%s" % [cle, c.etat, "/" + fait if fait not in ["pose", "va"] else ""]
	if quand.begins_with("CHAT"):
		quand += " + " + c.compagnon.etat
	var t: Array = temps.get(quand, [0.0, 0.0])
	temps[quand] = [t[0] + dt, maxf(t[1], de)]
	if de > 0.02:
		var dernier: int = _depuis.get([k, quand], -1000)
		if images - dernier > 60:
			(
				pires
				. append(
					[
						de,
						(
							"%s %s de %.1f cm à (%.2f, %.2f) cap %.2f, %s, %s, %.2f m/s, reste %.2f, vers %s"
							% [
								c.qui,
								quand,
								de * 100.0,
								c.position.x,
								c.position.z,
								c.rotation.y,
								c._dernier,
								texte,
								c.allure.vitesse,
								c.allure.reste(),
								c._etape.get("vers", "")
							]
						)
					]
				)
			)
		_depuis[[k, quand]] = images


func dit(combien := 14) -> void:
	var tout := images * dt
	print("HEURTS sur %.0f s" % tout)
	var gros := {}
	for cle: String in total:
		var l := cle.split(" ")
		var q := ("chat " if l[0] == "CHAT" else ("mur " if l[0] == "mur" else "meuble ")) + l[1]
		gros[q] = gros.get(q, 0.0) + total[cle]
	var mots := PackedStringArray()
	for q: String in gros:
		mots.append("%s %.1f %%" % [q, 100.0 * gros[q] / tout])
	print("  ", " · ".join(mots))
	var tri := temps.keys()
	tri.sort_custom(func(a: String, b: String) -> bool: return temps[a][0] > temps[b][0])
	for q: String in tri.slice(0, combien):
		print("  %6.1f s  %.1f cm  %s" % [temps[q][0], temps[q][1] * 100.0, q])
	pires.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for p: Array in pires.slice(0, combien):
		print("    pire : ", p[1])


## Ce qui l'arrête en ce moment : le nom des meubles que sa chair touche presque.
static func autour(c: Chat) -> Array:
	var a := c.allure
	var l := [
		(
			"v %.2f presse %.1f voie %.2f progres %.1f recul %.4f arrière %.2f"
			% [
				a.vitesse,
				a.solide.presse,
				a.solide.voie(0.3),
				a.progres,
				a.solide.recul.length(),
				a._arriere
			]
		),
		"%s chemin %s" % [a.nom, a._chemin],
	]
	for i in Solide.BOULES.size():
		var p: Vector3 = c.allure.solide.boules[i]
		var r: float = Solide.BOULES[i][2] * c.taille + 0.03
		if Relief.mur(p, r).w > 0.0:
			l.append("mur %d" % i)
		for b in Relief._pres(p):
			if b.flou or b.t < 0.06 or p.y > b.t + r or p.y < b.b - r:
				continue
			if Relief._boite(p, r, b).w > 0.0:
				l.append("%s%s %d" % [b.m.o.i, "+" if b.fin else "", i])
	return l
