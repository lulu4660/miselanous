class_name Copains
extends RefCounted
## Ce que Wisti et Bibou font ensemble : ils se saluent nez à nez, se courent après, et parfois
## ils s'endorment l'un contre l'autre. L'un en a l'idée ; l'autre suit, s'il veut bien.

## Ce qui peut leur passer par la tête quand ils se voient, et combien ils en ont envie.
const IDEES := {
	salue = 1.3, contre = 2.2, poursuite = 1.0, lave = 1.2, lutte = 1.3, embuscade = 1.0, suit = 1.1
}
const REPOS := {
	salue = 45.0,
	contre = 60.0,
	poursuite = 110.0,
	lave = 70.0,
	lutte = 60.0,
	embuscade = 80.0,
	suit = 35.0
}  ## avant de recommencer (s)
const NEZ := 0.30  ## du milieu de l'un au visage de l'autre, quand leurs nez se touchent
const COTE := 0.31  ## d'un dos à l'autre, quand ils dorment côte à côte

var duo: Duo

var _t_idee := {
	salue = 20.0,
	contre = 20.0,
	poursuite = 30.0,
	lave = 25.0,
	lutte = 18.0,
	embuscade = 25.0,
	suit = 12.0
}  ## avant qu'elle puisse revenir
var _presse := ""  ## ce qu'ils feront dès qu'ils le pourront


func _init(d: Duo) -> void:
	duo = d


func maj(delta: float) -> void:
	for quoi: String in IDEES:
		_t_idee[quoi] -= delta
	for c: Chat in duo.chats:
		_guette(c, delta)


## Il attend que l'autre ait fini sa toilette ou trouvé sa place, au lieu de faire autre chose.
func _guette(c: Chat, delta: float) -> void:
	var e := c._etape
	if e.get("guette", 0.0) <= 0.0 or _presse == "":
		return
	e.guette -= delta
	if not peut(c, _presse):
		e.dure = maxf(e.dure, c._t_etape + 0.3)


## Ce sera l'une de leurs prochaines idées.
func bientot(quoi: String) -> void:
	_t_idee[quoi] = 0.0
	_presse = quoi


## L'autre y est déjà, ou il y va.
func pris(e: Dictionary, c: Chat) -> bool:
	var l := c.compagnon
	if l == null or duo.salon.promenade:
		return false
	var va := Duo.cible(l)
	if e.etage != Lieux.SOL:
		return e.etage in [l.etage, va.etage]
	for p: Vector3 in [l.position, va.ou]:
		if Vector2(p.x - e.ou.x, p.z - e.ou.z).length() < Duo.PRES:
			return true
	return false


## Ce qu'il voulait faire, mais l'autre est là : la place prise ne le tente plus, et l'autre, si.
func penche(c: Chat, envies: Dictionary) -> void:
	var l := c.compagnon
	if duo.salon.promenade or l == null:  # l'autre est au jardin
		return
	for lieu: String in envies.keys():
		var la: Array = Lieux.les(lieu)
		if lieu == "lumiere":
			la = Lieux.les("lampe")
		elif lieu == "rouleau":
			la = [{etage = Lieux.bords.rouleau.get("id", Lieux.SOL), ou = Vector3.INF}]
		if not la.is_empty() and la.all(pris.bind(c)):
			envies.erase(lieu)
	if l._caresse > 0.2 and envies.has("toi"):  # et lui, alors ?
		envies.toi += 3.0
	if _presse != "" and peut(c, _presse):  # ils n'attendaient que ça
		envies.clear()
		c._dernier = ""
	for quoi: String in IDEES:
		if peut(c, quoi):
			# plus ça fait longtemps, plus ils en ont envie
			var tarde := clampf(1.0 - _t_idee[quoi] / 25.0, 1.0, 4.0)
			envies[quoi] = IDEES[quoi] * (1000.0 if quoi == _presse else tarde)
	if envies.has("contre"):  # le voir dormir, ça donne sommeil
		envies.contre *= (1.6 - c.energie) * Heure.sommeil()


func sait(quoi: String) -> bool:
	return IDEES.has(quoi)


func peut(c: Chat, quoi: String) -> bool:
	var l := c.compagnon
	if l == null or _t_idee[quoi] > 0.0 or l.etage != Lieux.SOL or l.allure.saut > 0.0:
		return false
	match quoi:
		"salue":
			var pose := l.etat in ["assis", "debout", "campe", "couche", "allonge", "pain"]
			return pose and not l._joue() and _devant(c).is_finite()
		"contre":
			return (
				c.energie < 0.95
				and l.etat in ["rond", "pain", "etale"]
				and _a_cote(c).ou.is_finite()
			)
		"lave":
			return Duo.dispo(l) and l.allure.progres >= 1.0 and not Lechage.place(c, l).is_empty()
		"poursuite":
			return peut_courir(c)
		"lutte", "embuscade":
			return _d_humeur_a_jouer(c) and not Lutte.place(c, l).is_empty()
		"suit":
			return l.etat == "marche" and Duo.cible(l).ou.distance_to(c.position) > 0.9
	return false


## Les étapes de ce qu'il fait avec l'autre.
func plan(c: Chat, quoi: String, vitesse: float) -> Array[Dictionary]:
	_presse = "" if quoi == _presse else _presse
	_t_idee[quoi] = REPOS[quoi]
	match quoi:
		"salue":
			return _salue(c, vitesse)
		"contre":
			return _dort_contre(c, vitesse)
		"lave":
			return Lechage.new(c, duo).plan(vitesse)
		"lutte":
			return Lutte.new(c, duo).plan()
		"embuscade":
			return _embuscade(c)
		"suit":
			return _le_suit(c)
	return court(c)


func peut_courir(c: Chat) -> bool:
	var l := c.compagnon
	var debout := l.etat in ["assis", "debout", "campe", "marche", "tapi"]
	return debout and Duo.dispo(l) and minf(c.energie, l.energie) > 0.55


## On ne saute pas sur un chat qui dort, ni sur un chat fatigué ; un petit, lui, essaie quand même.
func _d_humeur_a_jouer(c: Chat) -> bool:
	var l := c.compagnon
	if not Duo.dispo(l) or c.etage != Lieux.SOL or l.etat in Chat.DORMEUSES:
		return false
	if l.etat in ["soin", "ventre", "mange", "gratte"] or minf(c.energie, l.energie) < 0.35:
		return false
	return l.humeur.phase in [Humeur.JOUEUR, Humeur.CURIEUX] or c.humeur.petit()


## Il l'a vu sans être vu : il s'aplatit, rampe, s'arrête, tortille des fesses, et lui saute dessus.
func _embuscade(c: Chat) -> Array[Dictionary]:
	var l := c.compagnon
	var d := (l.position - c.position) * Vector3(1, 0, 1)
	var suite: Array[Dictionary] = [Envies.pose("tapi", 0.5, randf_range(1.0, 2.2))]
	if d.length() > 1.0:  # tout doucement, en deux fois
		for part: float in [0.35, 0.6]:
			var p := c.position + d.normalized() * (d.length() - 0.75) * part
			p = c.lieux.accessible(p)
			suite.append(
				{fais = "va", vers = p, allure = 0.24, cap = Duo.vers(p, l.position), rampe = true}
			)
			suite.append(Envies.pose("tapi", 0.4, randf_range(0.7, 1.8)))
	suite.append({fais = "scene", de = _bondit_dessus.bind(c)})
	duo.suit_des_yeux(c, 14.0)
	return suite


func _bondit_dessus(_delta: float, c: Chat) -> bool:
	if not _d_humeur_a_jouer(c) or c.position.distance_to(c.compagnon.position) > 2.2:
		c._plan = [Envies.pose("assis", 0.9, 4.0)]
		return true
	var l := c.compagnon
	c._plan = Lutte.new(c, duo).plan(true)
	l.attention.guette(c.position, 2.0, true)
	l.allure.gestes.fait("sursaut", 0.6)
	return true


## Où il va, l'autre veut y aller aussi : il lui emboîte le pas, et s'assoit à côté de lui.
func _le_suit(c: Chat) -> Array[Dictionary]:
	var va := Duo.cible(c.compagnon)
	var l := c.compagnon
	var d := ((va.ou as Vector3) - l.position) * Vector3(1, 0, 1)
	var cap := atan2(d.x, d.z)
	var cote := Vector3(cos(cap), 0, -sin(cap)) * (0.42 if randf() < 0.5 else -0.42)
	var ou := c.lieux.accessible(Vector3(va.ou.x, 0, va.ou.z) - d.normalized() * 0.25 + cote)
	duo.suit_des_yeux(c, 6.0)
	return [
		{
			fais = "va",
			vers = ou,
			allure = 0.85 if c.humeur.petit() else 0.66,
			queue = 0.8,
			cap = cap
		},
		Envies.pose("assis", 1.1, randf_range(5.0, 11.0)),
	]


## Là où leurs nez se touchent, ou INF si un meuble gêne.
func _devant(c: Chat) -> Vector3:
	var l := c.compagnon
	var face := l.visage() + l.basis.z.normalized() * NEZ * c.taille
	var p := Vector3(face.x, 0, face.z)
	if Lieux.meubles(Vector2(p.x, p.z)) < Lieux.LARGEUR:
		return Vector3.INF
	var gene := c.allure.solide.gene(c.allure, "campe", p, l.rotation.y + PI)
	return p if gene < 0.03 else Vector3.INF


## Nez à nez, la queue dressée ; puis il frotte sa joue, et s'installe à côté de lui.
func _salue(c: Chat, vitesse: float) -> Array[Dictionary]:
	var l := c.compagnon
	var ou := _devant(c)
	var cap := l.rotation.y + PI
	var nez := Envies.pose("debout", 0.6, randf_range(1.2, 2.0))
	nez.merge({la = ou, cap = cap})
	var joue := Envies.campe(randf_range(2.0, 3.2), 1.0 if randf() < 0.5 else -1.0)
	joue.voix = "douce"
	if Duo.dispo(l):  # l'autre l'attend, et le regarde venir
		if not l._etape.is_empty():
			var vient := 9.0 if c.etage == Lieux.SOL else 16.0
			l._etape.dure = maxf(l._etape.get("dure", 0.0), l._t_etape + vient)
		duo.suit_des_yeux(l, 9.0)
	duo.suit_des_yeux(c, 9.0)
	var suite: Array[Dictionary] = [
		{fais = "va", vers = ou, allure = minf(vitesse, 0.6), cap = cap, queue = 1.0, nez = true},
		nez,
		joue,
	]
	suite.append(Envies.pose("assis", 1.2, randf_range(3.0, 6.0)))
	if randf() < 0.5:
		suite.append_array(Envies.toilette())
	return suite


## Contre lui, du côté où il y a la place : {ou, cap}.
func _a_cote(c: Chat) -> Dictionary:
	var l := c.compagnon
	var milieu := l.position.lerp((l.croupe() + l.visage()) * 0.5, 0.7)
	var mieux := {ou = Vector3.INF, cap = 0.0}
	var ecart := COTE * (c.taille + l.taille) * 0.5
	for i in 8:
		var a := TAU * i / 8.0
		var p := Vector3(milieu.x + sin(a) * ecart, 0, milieu.z + cos(a) * ecart)
		if Lieux.meubles(Vector2(p.x, p.z)) < 0.20:
			continue
		if not mieux.ou.is_finite() or p.distance_to(c.position) < mieux.ou.distance_to(c.position):
			mieux = {ou = p, cap = a + PI * 0.5}
	return mieux


## Il se couche tout contre lui, et s'endort aussi.
func _dort_contre(c: Chat, vitesse: float) -> Array[Dictionary]:
	var l := c.compagnon
	var la := _a_cote(c)
	var cap: float = la.cap
	if absf(angle_difference(c.rotation.y, cap)) > PI * 0.5:
		cap += PI
	var pose := Envies.pose("couche", 1.4, randf_range(1.5, 3.0))
	pose.merge({la = la.ou, cap = cap})
	if Duo.dispo(l) and not l._etape.is_empty():  # il ne se lève pas quand l'autre arrive
		l._etape.dure = maxf(l._etape.get("dure", 0.0), l._t_etape + randf_range(24.0, 40.0))
	return [
		{fais = "va", vers = la.ou, allure = vitesse * 0.8, cap = cap, nez = true},
		{fais = "reste", dure = 0.5},
		pose,
		Envies.pose(
			["rond", "pain", "rond"].pick_random(), 1.7, randf_range(20, 34) * Heure.sommeil()
		),
	]


## Il part en courant ; l'autre ne résiste pas, et lui court après.
func court(c: Chat) -> Array[Dictionary]:
	var l := c.compagnon
	var tour: Array[Vector3] = []
	var ou := c.position
	for i in randi_range(3, 4):
		ou = c.folie._loin_de(ou)
		tour.append(ou)
	var fuit: Array[Dictionary] = []
	var suit: Array[Dictionary] = [
		Envies.pose("tapi", 0.35, 0.5),
	]
	for i in tour.size():
		fuit.append({fais = "va", vers = tour[i], allure = 1.95, court = true})
		if i < tour.size() - 1:
			suit.append({fais = "va", vers = tour[i], allure = 1.8, court = true})
	# il s'arrête net et se retourne ; l'autre freine devant lui
	var fin := tour[-1].lerp(tour[-2], minf(0.62 / maxf(tour[-1].distance_to(tour[-2]), 0.7), 0.9))
	suit.append(
		{fais = "va", vers = fin, allure = 1.3, cap = Duo.vers(fin, tour[-1]), court = true}
	)
	fuit.append({fais = "tourne", cap = Duo.vers(tour[-1], tour[-2])})
	fuit.append(Envies.pose("tapi", 0.4, 1.2))
	fuit.append(Envies.pose("assis", 0.9, randf_range(4.0, 7.0)))
	suit.append(Envies.pose("tapi", 0.4, 0.8))
	suit.append(Envies.pose("assis", 0.9, randf_range(2.0, 4.0)))
	suit.append_array(Envies.toilette())
	l.oublie()
	l._plan = suit
	duo.suit_des_yeux(c, 7.0)
	duo.suit_des_yeux(l, 7.0)
	return fuit
