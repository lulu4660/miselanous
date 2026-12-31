class_name Solide
extends RefCounted
## Son corps est solide. Ses pattes, son dos, sa tête et sa queue sont des boules de chair : elles
## ne rentrent ni dans un mur, ni dans un meuble, ni dans l'autre chat. La queue se couche le long
## du mur, la tête se détourne, et si cela ne suffit pas, c'est tout le corps qui se pousse.
## Avant de s'installer quelque part, il regarde aussi s'il y tient (loge).

## os (Corps), centre debout au repos, rayon (m), et si c'est au tronc de céder
const BOULES := [
	[1, Vector3(0.024, 0.288, -0.140), 0.068],
	[1, Vector3(-0.024, 0.288, -0.140), 0.068],
	[1, Vector3(0, 0.300, -0.185), 0.050],
	[4, Vector3(0, 0.290, 0.010), 0.078],
	[5, Vector3(0, 0.282, 0.150), 0.076],
	[5, Vector3(0, 0.272, 0.215), 0.056],
	[6, Vector3(0, 0.345, 0.240), 0.050],
	[8, Vector3(0, 0.408, 0.330), 0.056],
	[8, Vector3(0, 0.374, 0.398), 0.030],
	[19, Vector3(0.036, 0.016, 0.232), 0.018],
	[29, Vector3(-0.036, 0.016, 0.232), 0.018],
	[18, Vector3(0.051, 0.170, 0.186), 0.024],
	[28, Vector3(-0.051, 0.170, 0.186), 0.024],
	[23, Vector3(0.030, 0.016, -0.176), 0.018],
	[33, Vector3(-0.030, 0.016, -0.176), 0.018],
	[22, Vector3(0.050, 0.170, -0.080), 0.030],
	[32, Vector3(-0.050, 0.170, -0.080), 0.030],
]
const CRANE := 7
const MUSEAU := 8
const MAIN := 9
## ce qu'il fait justement contre quelque chose
const TOUCHENT := ["gratte", "dresse", "mange", "renifle", "joue", "pacha", "tapi", "saut"]
const AIR := 0.010  ## il commence à céder un peu avant de toucher (m)
const LOIN := 0.99  ## plus loin l'un de l'autre, on ne regarde pas (m)
const CAPS := [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, 3.1]

var corps: Corps
var autre: Solide = null  ## l'autre chat, s'il est là
var present := true  ## il est dans la pièce, sur ses pattes
var actif := true  ## rien ne le tient, il ne passe pas par un trou
var melee := false  ## ils se touchent exprès : le corps ne recule pas devant l'autre
var ici := Vector3.ZERO  ## où il est, dans la pièce (m)
var cap := 0.0
var taille := 1.0
var perche := false
var niche: Meuble = null  ## la cachette où il entre : il est dedans, il ne la traverse pas
var sien: Meuble = null  ## le meuble sur lequel il est
var presse := 0.0  ## coincé depuis un moment, il se fait tout mince et se faufile (0 à 1)
var vole := false  ## il saute : il peut aussi passer par-dessus
var boules := PackedVector3Array()  ## où est sa chair, dans la pièce
var recul := Vector3.ZERO  ## où le corps doit aller pour ne rien traverser (m)
var couple := 0.0  ## quelque chose arrête sa tête : le côté où il peut encore tourner (-1 à 1)
var evite := Vector2.ZERO  ## de combien sa tête se détourne (lacet, tangage)

var _repos := PackedVector3Array()
var _tour := Basis.IDENTITY
var _pres_du_meuble := false
var _pres_de_l_autre := false
var _sens := 1.0  ## de quel côté sa queue se couche, le long d'un mur
var _reste := Vector3.ZERO  ## ce que la tête n'a pas pu éviter
var _vu := PackedVector3Array()  ## où était chaque boule quand on a cherché ce qui la gêne
var _gene_la := PackedVector4Array()  ## et ce qu'on a trouvé : immobile, on ne cherche plus
var _pour := []  ## dans quelles conditions
var _places := {}  ## posture -> ses boules, dans son repère


func _init(c: Corps) -> void:
	corps = c
	for b: Array in BOULES:
		_repos.append((b[1] as Vector3) - c.repos(b[0]))
	boules.resize(BOULES.size())
	_vu.resize(BOULES.size())
	_gene_la.resize(BOULES.size())


## Avant de poser ses os : ce qu'il y a autour de lui.
func regarde(ou: Vector3, vers: float, t: float, la_haut: bool) -> void:
	ici = ou
	cap = vers
	taille = t
	perche = la_haut
	_tour = Basis(Vector3.UP, cap)
	_pres_du_meuble = false
	_pres_de_l_autre = false
	if not actif or Lieux.dehors.is_valid() or Lieux.chez == null:
		return
	var p := Vector2(ou.x, ou.z)
	var dos := p - Vector2(sin(cap), cos(cap)) * 0.36 * t
	_pres_du_meuble = la_haut or Lieux.meubles(p) < 0.49 or Lieux.meubles(dos) < 0.32
	_pres_de_l_autre = (autre != null and autre.present and ou.distance_to(autre.ici) < LOIN)


## Une boule de chair contre les murs, les meubles et l'autre chat : d'où elle est repoussée, et de
## combien (w). Le dessus d'un siège où il est posé le porte : ce n'est pas un obstacle.
func heurte(p: Vector3, r: float) -> Vector4:
	return _pire(p, r, _contre_la_maison(p, r))


func _pire(p: Vector3, r: float, pire: Vector4) -> Vector4:
	if _pres_de_l_autre:
		var o := autre.touche(p, r)
		if o.w > pire.w:
			return o
	return pire


## La même chose pour une de ses boules : tant qu'elle n'a pas bougé, la réponse ne change pas.
func _heurte_la(i: int, r: float) -> Vector4:
	if boules[i].distance_squared_to(_vu[i]) > 2.5e-6:
		_vu[i] = boules[i]
		_gene_la[i] = _contre_la_maison(boules[i], r)
	return _pire(boules[i], r, _gene_la[i])


func _contre_la_maison(p: Vector3, r: float) -> Vector4:
	var pire := Vector4.ZERO
	if _pres_du_meuble:
		r *= 1.0 - 0.7 * presse
		pire = Relief.mur(p, r)
		var chez := Lieux.chez
		if chez.lit(chez.tout, Vector2(p.x, p.z)) > r + 0.02:
			return pire  # aucun meuble à cette distance, ni en bas ni en haut
		for b in Relief._pres(p):
			if (
				p.y >= b.t + r
				or p.y <= b.b - r
				or b.flou
				or b.m == niche
				or b.m == sien and presse > 0.5
			):
				continue
			if b.t < 0.06 or b.t - p.y < (0.10 if perche else 0.0):
				continue
			var o := Relief._boite(p, r - 0.035 if b.mou else r, b)
			if o.w > pire.w and (o.y < 0.6 or not perche):
				pire = o
	return pire


## Il entre dans une cachette (igloo, tunnel, case...) ; il n'en est sorti qu'une fois dehors.
func entre(etage: int) -> void:
	var p := Lieux.perche(etage)
	sien = p.get("m")
	if p.get("genre", "") == "nid":
		niche = p.m
	elif niche:
		if not is_instance_valid(niche):
			niche = null
			return
		var loin := Vector2(ici.x - niche.o.x, ici.z - niche.o.z).length()
		var t: Array = niche.ce.taille
		if loin > maxf(t[0], t[2]) * 0.5 + 0.30 * taille:
			niche = null


## Quelqu'un d'autre pousse contre lui.
func touche(p: Vector3, r: float) -> Vector4:
	var pire := Vector4.ZERO
	for i in boules.size():
		var d := p - boules[i]
		var assez: float = r + BOULES[i][2] * taille
		var l := d.length_squared()
		if l >= assez * assez:
			continue
		l = sqrt(l)
		if assez - l > pire.w and l > 1e-4:
			d /= l
			pire = Vector4(d.x, d.y, d.z, assez - l)
	return pire


## Un anneau de la queue : s'il entre quelque part, il se couche le long.
func anneau(d: Vector3, de: Vector3, long: float, rayon: float) -> Vector3:
	if not (_pres_du_meuble or _pres_de_l_autre):
		return d
	var depart := ici + _tour * (de * taille)
	var w := _tour * d
	var l := long * taille
	for k in 2:
		var o := heurte(depart + w * l, rayon * taille + 2.0 * AIR)
		if o.w <= 0.0:
			break
		# elle s'arrondit avant de toucher
		var creux := o.w * o.w / (4.0 * AIR) if o.w < 2.0 * AIR else o.w - AIR
		var n := Vector3(o.x, o.y, o.z)
		var droit := w.dot(n)
		var veut := clampf(droit + creux / l, -1.0, 0.85)
		var plat := w - n * droit
		var cote := n.cross(Vector3.UP)
		var vers := plat.dot(cote)
		if absf(vers) > 0.25:
			_sens = signf(vers)
		plat += cote * _sens * maxf(0.35 - plat.length(), 0.0)
		if plat.length() < 1e-3:
			break
		w = n * veut + plat.normalized() * sqrt(1.0 - veut * veut)
	return w * _tour


## Ses os sont posés : où est sa chair, et de combien elle gêne.
func releve(delta: float, vite := 0.0) -> void:
	for i in BOULES.size():
		var os: int = BOULES[i][0]
		boules[i] = ici + _tour * ((corps.lieu[os] + corps.tour[os] * _repos[i]) * taille)
	recul = Vector3.ZERO
	if not (_pres_du_meuble or _pres_de_l_autre):
		return
	var pour := [Lieux.version, niche, sien, perche, _pres_du_meuble, snappedf(presse, 0.1), taille]
	if pour != _pour:
		_pour = pour
		_vu.fill(Vector3.INF)
	var trop := Vector3.ZERO
	var combien := 0.0
	for i in BOULES.size():
		if i == CRANE or i == MUSEAU:
			continue  # la tête sait se détourner toute seule (voir tete)
		var r: float = BOULES[i][2] * taille
		var o := _heurte_la(i, r)
		if o.w < 0.004:
			continue
		var n := Vector3(o.x, 0, o.z)
		if vole and i < MAIN:
			n.y = o.y
		if n.length() < 0.3:
			continue
		if melee and i >= MAIN and _pres_de_l_autre and autre.touche(boules[i], r).w >= o.w:
			continue
		trop += n.normalized() * o.w * o.w
		combien += o.w
	if combien > 0.0:
		recul = trop / combien
	if _reste.length() > 0.004:
		recul += _reste
	var assez := 0.5 if melee else 0.3 + 1.3 * vite
	recul = recul.limit_length(0.08) * (1.0 - exp(-delta * (9.0 + 14.0 * vite)))
	recul = recul.limit_length(assez * delta)


## Sa tête, tournée vers ce qu'il regarde : de combien la détourner pour qu'elle ne touche rien.
## cou : la base du cou ; tour : l'orientation de la tête ; droite : l'axe pour la lever.
func tete(cou: Vector3, ou: Vector3, tour: Basis, delta: float) -> Vector2:
	var veut := Vector2.ZERO
	_reste = Vector3.ZERO
	couple = 0.0
	var g := corps.tete
	if _pres_du_meuble or _pres_de_l_autre:
		var ps := PackedVector3Array()
		var rs := PackedFloat32Array()
		for i: int in [CRANE, MUSEAU]:
			ps.append(ou + tour * (_repos[i] * taille * g) - cou)
			rs.append(BOULES[i][2] * taille * g + AIR)
		if melee:
			rs[1] = 0.012  # il lèche, il mordille : son nez est dans les poils de l'autre
		var droite := (tour.x * Vector3(1, 0, 1)).normalized()
		for k in 3:
			var b := Basis(droite, -veut.y) * Basis(Vector3.UP, veut.x)
			var fini := true
			for i in 2:
				var a := b * ps[i]
				var o := heurte(cou + a, rs[i])
				if o.w <= 0.0:
					continue
				fini = false
				var creux := o.w * o.w / (4.0 * AIR) if o.w < 2.0 * AIR else o.w - AIR
				var n := Vector3(o.x, o.y, o.z)
				var x := a.cross(n)
				if k == 0:
					couple += (
						signf(x.y) * minf(creux / 0.03, 1.0) * absf(x.y) / maxf(a.length(), 0.01)
					)
				var bras := maxf(x.length(), 0.35 * a.length())
				var angle := creux / bras
				veut.x += angle * x.y / maxf(x.length(), 1e-4)
				veut.y -= angle * x.dot(droite) / maxf(x.length(), 1e-4)
			veut = veut.clamp(Vector2(-0.8, -0.35), Vector2(0.8, 0.45))
			if fini:
				break
		var fin := Basis(droite, -veut.y) * Basis(Vector3.UP, veut.x)
		for i in 2:
			var o := heurte(cou + fin * ps[i], rs[i] - AIR)
			if o.w > _reste.length():
				_reste = Vector3(o.x, 0, o.z) * o.w
			boules[CRANE + i] = cou + fin * ps[i]
	couple = clampf(couple, -1.0, 1.0)
	evite = evite.lerp(veut, 1.0 - exp(-delta * 16.0))
	return evite


# ---------------------------------------------------------------- avant de s'installer


## De combien il rentrerait quelque part, là, dans cette posture (m).
func gene(allure: Allure, posture: String, p: Vector3, vers: float) -> float:
	var seul := autre
	autre = null
	var l := loge(allure, [posture], p, vers, false, false)
	autre = seul
	return l.pire


## Il se met en route : là où il va s'arrêter, y aura-t-il la place pour ce qu'il veut y faire ?
## Vrai tant qu'on y réfléchit.
func prevoit(c: Chat) -> bool:
	var e := c._etape
	if e.has("prevu"):
		return false
	if Lieux.mon_tour(e):
		e.prevu = true
		_prevoit(c, e)
	return true


func _prevoit(c: Chat, e: Dictionary) -> void:
	if not c._plan.is_empty() and c._plan[0].has("monte"):  # il ne s'arrête pas : il enjambe le bord
		return
	if c.etage != Lieux.SOL or Lieux.dehors.is_valid() or (e.vers as Vector3).y > 0.01:
		return
	if ["monte", "nez", "bol", "court", "fou", "descend", "place"].any(
		func(k: String) -> bool: return e.has(k)
	):
		return
	var suite := []
	for q in c._plan:
		if q.fais not in ["pose", "reste"] or q.has("la"):
			break
		if q.fais == "pose" and q.nom not in suite:
			suite.append(q.nom)
	if suite.is_empty():
		if not c._plan.is_empty() and c._plan[0].fais in ["saute", "scene", "farce"]:
			return
		suite.append("debout")
	var veut: Variant = e.get("cap", null)
	var vers := atan2(e.vers.x - ici.x, e.vers.z - ici.z)
	if veut is String:
		vers = c._vers_camera(e.vers)
	elif veut != null:
		vers = veut
	var touche := suite.any(func(n: String) -> bool: return n in TOUCHENT)
	var l := loge(c.allure, suite, e.vers, vers, not touche)
	if l.prix > 0.008:
		e.vers = l.ou
		e.cap = l.cap


## Il va sauter : là où il retombe, il ne se cogne pas le nez.
func retombe(c: Chat) -> void:
	var e := c._etape
	if e.has("nez") or Lieux.dehors.is_valid():
		return
	var vers: float = e.get("cap", atan2(e.vers.x - ici.x, e.vers.z - ici.z))
	if e.etage != Lieux.SOL:  # là-haut, il se tourne seulement, du côté où sa tête a la place
		perche = true
		var h := loge(c.allure, ["debout"], e.vers, vers, true, false)
		if h.pire < 0.03 or absf(angle_difference(h.cap, vers)) < 1.2:
			e.cap = h.cap
		return
	perche = false
	var l := loge(c.allure, ["debout"], e.vers, vers)
	if l.prix > 0.008 and l.ou.distance_to(e.vers) < 0.3:
		e.vers = l.ou
		e.cap = l.cap


## Ce qui l'attend s'il continue tout droit : 1, la voie est libre ; 0, il a le nez dessus.
func voie(vite: float) -> float:
	if not (_pres_du_meuble or _pres_de_l_autre) or perche:
		return 1.0
	var pire := 0.0
	var loin := 0.40 + 0.16 * vite
	for q: Vector3 in [Vector3(0, 0.36, loin), Vector3(0, 0.16, loin - 0.08)]:
		pire = maxf(pire, heurte(ici + _tour * (q * taille), 0.06 * taille).w)
	return 1.0 - clampf(pire / (0.10 * taille), 0.0, 1.0)


## Une posture à une place précise : s'il y rentrait dans quelque chose, il se met juste à côté.
func ajuste(c: Chat) -> void:
	var e := c._etape
	if Lieux.dehors.is_valid():
		return
	if c.etage != Lieux.SOL:
		if e.nom in Chat.COUCHEES and not e.get("cap", 0.0) is String:
			_cale(c, e)
		return
	if not e.has("la") or not e.cap is float:
		return
	var l := loge(c.allure, [e.nom], e.la, e.cap, false)
	if l.ou.distance_to(e.la) < 0.2:
		e.la = l.ou


## Couché là-haut, un mur ou un dossier contre lui : il se tourne ou se décale, sans en tomber.
func _cale(c: Chat, e: Dictionary) -> void:
	var p := Lieux.perche(c.etage)
	if p.is_empty() or p.get("genre", "") == "nid" or e.nom in ["pacha", "rond"]:
		return
	perche = true
	var ou: Vector3 = e.get("la", c.position)
	ou.y = c.position.y
	var vers: float = e.get("cap", c.rotation.y)
	var tel := loge(c.allure, [e.nom], ou, vers, false, false)
	if tel.pire < 0.02:
		return
	var l := loge(c.allure, [e.nom], ou, vers)
	var la := Lieux.chez.depuis2(p, Vector2(l.ou.x, l.ou.z))
	if absf(angle_difference(vers, l.cap)) > 1.2:
		return
	if l.pire < tel.pire - 0.01 and (p.dedans as Rect2).grow(0.03).has_point(la):
		e.la = l.ou
		e.cap = l.cap


## En boule, il montre son visage et se cale au creux du fauteuil ; mais jamais le dos dans le mur.
func enroule(c: Chat) -> void:
	if c._etape.get("nom", "") == "rond" and c._etape.has("la"):
		return
	var p := Lieux.perche(c.etage)
	var ici := c.position
	var creux: Vector3 = p.contre if Lieux.mou(c.etage) else ici
	var essais := [[creux, -1.2], [ici, -1.2], [ici, 0.0], [creux, 0.0], [ici, 1.2], [creux, 1.2]]
	_tourne_vers(c, "rond", essais.map(func(e: Array) -> Array: return [e[0], c.rotation.y + e[1]]))


## Il se déroule et revient là où il était couché, si l'autre ne s'y est pas mis entre-temps.
func deroule(c: Chat, vers: float, la: Vector3) -> void:
	var ici := c.position
	var ca := c.rotation.y
	_tourne_vers(
		c, "couche", [[la, vers], [ici, vers], [ici, lerp_angle(ca, vers, 0.5)], [ici, ca]]
	)


func _tourne_vers(c: Chat, nom: String, essais: Array) -> void:
	var ici := c.position
	var mieux := {pire = INF}
	for e: Array in essais:
		var l := loge(c.allure, [nom], e[0], e[1], false, false)
		if l.pire < mieux.pire - 0.015:
			mieux = l
		if mieux.pire < 0.015 or Lieux.dehors.is_valid():
			break
	c.allure.pivote(mieux.cap, mieux.ou if mieux.ou != ici else Vector3.INF)


## Il va s'installer ici même : s'il n'y tient pas, il se place d'abord comme il faut.
func se_place(c: Chat) -> bool:
	var e := c._etape
	if c.etage != Lieux.SOL or Lieux.dehors.is_valid() or e.has("la") or e.has("place"):
		return false
	if c.etat not in ["debout", "campe", "assis", "marche"] or e.nom in TOUCHENT or e.nom == c.etat:
		return false
	e.place = true
	var suite := [e.nom]
	for q in c._plan:
		if q.fais != "pose" or q.nom in TOUCHENT or suite.size() > 2:
			break
		suite.append(q.nom)
	var l := loge(c.allure, suite, c.position, c.rotation.y)
	if l.prix < 0.03 or (l.pire as float) > 0.03:
		return false
	c._plan.push_front(e)
	c._etape = {fais = "va", vers = l.ou, allure = 0.35, cap = l.cap, place = true}
	return true


func _boules_de(allure: Allure, posture: String) -> PackedVector3Array:
	if not _places.has(posture):
		var f := allure.forme(posture)
		var l := PackedVector3Array()
		for i in BOULES.size():
			var os: int = BOULES[i][0]
			l.append(f.lieu[os] + f.tour[os] * _repos[i])
		_places[posture] = l
	return _places[posture]


## De combien il rentrerait quelque part, dans cette posture : [vers où se pousser, au pire].
## pattes : elles comptent aussi, sauf s'il les pose justement contre quelque chose.
func _gene(l: PackedVector3Array, p: Vector3, tour: Basis, pattes: bool) -> Array:
	var vers := Vector3.ZERO
	var pire := 0.0
	for i in l.size() if pattes else MAIN:
		var o := heurte(p + tour * (l[i] * taille), BOULES[i][2] * taille)
		if o.w <= 0.0:
			continue
		var n := Vector3(o.x, 0, o.z)
		if n.length() < 0.3:
			continue
		pire = maxf(pire, o.w)
		vers += n.normalized() * o.w
	return [vers, pire]


## L'endroit et le sens les plus proches où toutes ces postures tiennent : {ou, cap, pire}.
func loge(
	allure: Allure, postures: Array, p: Vector3, vers: float, tourne := true, bouge := true
) -> Dictionary:
	var formes: Array[PackedVector3Array] = []
	for q: String in postures:
		formes.append(_boules_de(allure, q))
	var pattes := not postures.any(func(q: String) -> bool: return q in TOUCHENT)
	_pres_du_meuble = true
	_pres_de_l_autre = autre != null and autre.present and p.distance_to(autre.ici) < LOIN
	var mieux := {ou = p, cap = vers, pire = INF, prix = INF}
	for d: float in CAPS if tourne else [0.0]:
		if 0.05 * absf(d) >= mieux.prix:
			break
		var tour := Basis(Vector3.UP, vers + d)
		var q := p
		var pire := 0.0
		for k in 7:
			var pousse := Vector3.ZERO
			pire = 0.0
			for l in formes:
				var g := _gene(l, q, tour, pattes)
				pousse += g[0]
				pire = maxf(pire, g[1])
			if pire < 0.005 or k == 6 or not bouge:
				break
			q += pousse.limit_length(pire + 0.004)
			if q.distance_to(p) + 0.05 * absf(d) >= mieux.prix:
				break  # déjà plus loin que ce qu'on a trouvé
		var prix := q.distance_to(p) + 0.05 * absf(d) + 5.0 * maxf(pire - 0.005, 0.0)
		if Lieux.meubles(Vector2(q.x, q.z)) < 0.05:
			prix += 1.0
		if prix < mieux.prix:
			mieux = {ou = q, cap = wrapf(vers + d, -PI, PI), pire = pire, prix = prix}
	return mieux
