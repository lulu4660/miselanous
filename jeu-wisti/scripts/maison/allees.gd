class_name Allees
extends Node
## Chacun sa vie : par la chatière, ils vont au jardin et rentrent quand ils veulent. Toi, tu es
## d'un côté du mur ou de l'autre ; il en reste toujours un avec toi.

signal passe(c: Chat, sort: bool)  ## il vient d'arriver de l'autre côté

const TRANQUILLE := 25.0  ## tu t'occupes de lui : il ne s'en va pas (s)
const RESTE := Vector2(80.0, 210.0)  ## ce qu'il reste au même endroit avant de vouloir bouger
const LA_BAS := Vector2(70.0, 190.0)
const DEVANT := 0.60  ## il s'arrête là, devant le battant (m)
const DERRIERE := 0.76  ## tout entier de l'autre côté
const VITE := 0.42
const EN_FUITE := 1.6

var salon: Node3D
var maison: Maisonnee
var tous: Array[Chat] = []  ## les deux, où qu'ils soient
var dehors := {}  ## qui est au jardin
var panique := false  ## Balou est là : on rentre ventre à terre, et tous à la fois

var _t := {}  ## l'envie d'aller voir ailleurs : dans combien de temps
var _qui: Chat  ## celui qui est en travers
var _sens := 1.0  ## 1 : il s'en va ; -1 : il arrive
var _trou := {}
var _cadre: Meuble
var _image := 0
var _attendu: Chat  ## tu l'as appelé : dès qu'il est là, on s'occupe de lui


func _init(m: Maisonnee) -> void:
	maison = m
	salon = m.salon
	name = "Allees"


## Le jeu s'ouvre : celui qui était de l'autre côté y est encore.
func commence(ou_ils_etaient: Dictionary) -> void:
	tous = salon.duo.chats.duplicate()
	var ici := au_jardin()
	for c in tous:
		dehors[c.qui] = ou_ils_etaient.get(c.qui, ici) == true
		_t[c.qui] = randf_range(RESTE.x, RESTE.y) * (0.6 if c.qui == "bibou" else 1.0)
	if tous.all(func(c: Chat) -> bool: return not est_la(c)):
		dehors[salon.chat.qui] = ici
	if not est_la(salon.chat):
		salon.duo.prend(tous[1 - tous.find(salon.chat)])
	for c in tous:
		if not est_la(c):
			_disparait(c)


## Tu reviens après un moment : l'autre a pu changer de côté.
func retrouve_les(ou_ils_sont: Dictionary) -> void:
	var c := l_autre()
	if c == null or en_travers() or c.porter.actif:
		return
	var loin: bool = ou_ils_sont.get(c.qui, au_jardin()) != au_jardin()
	if loin and est_la(c) and not Sorties.la_chatiere(maison.foyer.ici()).is_empty():
		dehors[c.qui] = not au_jardin()
		_disparait(c)
		_t[c.qui] = randf_range(20.0, 60.0)
	elif not loin and not est_la(c):
		_t[c.qui] = randf_range(2.0, 6.0)


func au_jardin() -> bool:
	return maison.foyer.ici().genre == Foyer.JARDIN


## Du même côté du mur que toi ?
func est_la(c: Chat) -> bool:
	return dehors.get(c.qui, false) == au_jardin()


## Celui qui est de l'autre côté, ou rien.
func absent() -> Chat:
	for c in tous:
		if not est_la(c):
			return c
	return null


## L'autre chat de la maison, où qu'il soit ; rien s'il est seul.
func l_autre() -> Chat:
	for c in tous:
		if c != salon.chat:
			return c
	return null


func en_travers() -> bool:
	return _qui != null


# ---------------------------------------------------------------- ce qu'ils décident


func _process(delta: float) -> void:
	if _qui and Engine.get_process_frames() - _image > 2:
		_lache()  # tu l'as pris, ou il a changé d'avis
	if not _libres():
		return
	for c in tous:
		_t[c.qui] -= delta * (_vite_a_l_abri() if est_la(c) or _attendu != c else 40.0)
		if _t[c.qui] > 0.0 or _qui:
			continue
		if not est_la(c):
			revient(c)
		elif not _peut_partir(c) or not _en_a_envie(c):
			_t[c.qui] = randf_range(12.0, 30.0)
		else:
			envoie(c)
		return


## Ni en promenade, ni pendant qu'on déplace les meubles, ni derrière le rideau.
func _libres() -> bool:
	return (
		tous.size() > 1
		and not salon.promenade
		and not maison.amenage
		and salon.ui.en_jeu()
		and salon.duo.chats.all(func(c: Chat) -> bool: return c.visible)
	)


## Sous la pluie, on ne traîne pas dehors.
func _vite_a_l_abri() -> float:
	return 2.5 if au_jardin() and Meteo.mouille() else 1.0


func _peut_partir(c: Chat) -> bool:
	if absent() or Sorties.la_chatiere(maison.foyer.ici()).is_empty():
		return false
	if c == salon.chat and (salon.ui.avec or salon._calme < TRANQUILLE or salon.objets.sorti != ""):
		return false
	return _disponible(c)


## Par terre, réveillé, et rien d'important en cours.
func _disponible(c: Chat) -> bool:
	return not (
		c.porter.actif
		or c._etape.get("fais", "") in ["farce", "saute"]
		or c._va_sauter()
		or c.cascade.actif()
		or c.allure.saut > 0.0
		or c.etat in Chat.DORMEUSES
		or c.va_au_bol()
		or c.mange()
		or c.etage != Lieux.SOL
		or Litiere.occupe(c)
	)


## La nuit, la pluie, la faim : il n'a pas toujours envie d'y aller.
func _en_a_envie(c: Chat) -> bool:
	var b: Dictionary = salon.partie.besoins[c.qui]
	var k := 0.9
	if not au_jardin():
		k *= lerpf(1.0, 0.35, Heure.nuit())
		k *= 0.25 if minf(b.ventre, b.soif) < 0.25 else 1.0
		k *= 0.2 if Meteo.mouille() else 1.0  # un chat n'aime pas être mouillé
	return randf() < k


## Il va au battant, le renifle, et passe.
func envoie(c: Chat) -> void:
	var t := Sorties.la_chatiere(maison.foyer.ici())
	if t.is_empty() or _qui:
		return
	var s: Salle = salon.piece.salle
	var n: Vector3 = Salle.VERS[int(t.m)]
	c.oublie()
	_t[c.qui] = 30.0  # s'il n'y arrive pas, il réessaiera
	if c.etat in Chat.PAR_COUCHE:
		c._plan.append(Envies.pose("couche", 1.2, 0.2))
	var ou := c.lieux.accessible(Sorties.devant(s, t, DEVANT))
	c._plan.append({fais = "va", vers = ou, allure = 0.55, cap = atan2(-n.x, -n.z)})
	c._plan.append({fais = "farce", de = _traverse.bind(c, 1.0, t)})


## Il pousse le battant de l'autre côté, et le voilà.
func revient(c: Chat) -> void:
	var t := Sorties.la_chatiere(maison.foyer.ici())
	var s: Salle = salon.piece.salle
	_apparait(c)
	c.energie = maxf(c.energie, 0.6)
	if t.is_empty():  # plus de chatière : il s'est glissé par la porte
		var p := Sorties.la_porte(maison.foyer.ici())
		var ou := Lieux.centre() if p.is_empty() else Sorties.devant(s, p, 0.42)
		Duo.met(c, "debout", c.lieux.accessible(ou), 0.0)
		c._plan = [{fais = "reste", dure = 0.4}]
		_arrive(c)
		return
	var n: Vector3 = Salle.VERS[int(t.m)]
	Duo.met(c, "debout", Sorties.devant(s, t, -DERRIERE), atan2(n.x, n.z))
	c._plan = [{fais = "farce", de = _traverse.bind(c, -1.0, t)}]


## Tu l'appelles, ou tu touches la chatière : il arrive.
func appelle(c: Chat) -> void:
	if c == null or est_la(c):
		return
	_attendu = c
	_t[c.qui] = minf(_t[c.qui], randf_range(60.0, 130.0))
	var mots := "%s est %s… Il arrive !"
	var la := "à la maison" if au_jardin() else "au jardin"
	salon.ui.bulle(mots % [Duo.NOMS[c.qui], la], Duo.portrait(c), 3.0)


## On a touché la chatière.
func touchee() -> void:
	if _qui:
		return
	if absent():
		appelle(absent())
	elif tous.size() > 1 and _libres():
		for c: Chat in [l_autre(), salon.chat]:
			if _disponible(c):
				envoie(c)
				return
		salon.ui.bulle("Ils sont trop bien installés pour sortir…", "vu_chatiere", 2.6)


# ---------------------------------------------------------------- à travers le mur


## Chaque image, tant qu'il est en travers ; vrai quand il est passé.
func _traverse(delta: float, c: Chat, sens: float, t: Dictionary) -> bool:
	var s: Salle = salon.piece.salle
	var n: Vector3 = Salle.VERS[int(t.m)] * -sens  # là où il va
	var seuil := s.sur_le_mur(int(t.m), t.u, 0.0)
	if _qui == null:
		if sens > 0.0 and absent() and not panique:
			return true  # l'autre vient de sortir : il reste avec toi
		_qui = c
		_sens = sens
		_trou = t
		_cadre = s.cadre_de(t)
		c.allure.passage = true
		c.allure.tout_droit = true
		if c.etat != "marche":
			c.va("marche", 0.14 if panique else 0.40)
		var vite := EN_FUITE if panique else VITE
		c.allure.suit(
			PackedVector3Array([seuil - n * 0.16, seuil + n * 1.05]), vite, atan2(n.x, n.z)
		)
	elif _qui != c:
		return false  # l'autre est en travers : chacun son tour
	_image = Engine.get_process_frames()
	var p := c.allure.place - seuil
	var fait := p.dot(n)
	# il se baisse pour passer, et vise le milieu du trou
	c.allure.affut = lerpf(
		c.allure.affut, 1.0 - smoothstep(0.30, 0.55, absf(fait)), 1.0 - exp(-delta * 7.0)
	)
	c.allure.queue_haute = 0.0
	c._regard_libre = seuil + n * 1.6 + Vector3(0, 0.16, 0)
	c._t_regard = 0.3
	var cote := n.rotated(Vector3.UP, PI * 0.5)
	c.allure.place -= cote * p.dot(cote) * (1.0 - exp(-delta * 5.0))
	if is_instance_valid(_cadre) and _cadre.battant:
		_cadre.battant.pousse(sens, fait + 0.27, fait - 0.17)
	if fait < (DERRIERE if sens > 0.0 else 0.50):
		return false
	_finit(c)
	if sens > 0.0 and panique:
		maison.balou.fuite.a_l_abri(c)
	elif sens > 0.0:
		dehors[c.qui] = not au_jardin()
		_disparait(c)
		_t[c.qui] = randf_range(LA_BAS.x, LA_BAS.y)
		passe.emit(c, true)
	else:
		_arrive(c)
	return true


func _finit(c: Chat) -> void:
	c.allure.passage = false
	c.allure.tout_droit = false
	c.allure.affut = 0.0
	_qui = null
	_trou = {}


## On l'a interrompu au milieu : il est du côté où tu l'as vu.
func _lache() -> void:
	var c := _qui
	_finit(c)
	if not is_instance_valid(c) or c.porter.actif:
		return
	var n: Vector3 = Salle.VERS[int(Sorties.la_chatiere(maison.foyer.ici()).get("m", 0))]
	if Lieux.air(Vector2(c.position.x, c.position.z)) < 0.05:
		Duo.met(c, "debout", c.lieux.accessible(c.position), atan2(n.x, n.z))


## Il est rentré : quelques pas, et il te dit bonjour.
func _arrive(c: Chat) -> void:
	dehors[c.qui] = au_jardin()
	_t[c.qui] = randf_range(RESTE.x, RESTE.y)
	c.allure.stoppe()
	if _attendu == c:
		_attendu = null
		c.miaule(true)
		salon.occupe_toi_de(c)
		c._plan.append_array(Envies.vers_toi(c, 0.9))
	elif randf() < 0.5:
		c._plan.append_array(Envies.vers_toi(c, 0.6))
	passe.emit(c, false)


# ---------------------------------------------------------------- là, ou pas là


func _disparait(c: Chat) -> void:
	if c == salon.chat:
		salon.occupe_toi_de(tous[1 - tous.find(c)])
	c.allure.stoppe()
	c.oublie()
	c.visible = false
	c.process_mode = PROCESS_MODE_DISABLED
	salon.piece.sans_lui(tous.find(c))
	_compte()


func _apparait(c: Chat) -> void:
	dehors[c.qui] = au_jardin()
	c.visible = true
	c.process_mode = PROCESS_MODE_INHERIT
	_compte()


## Qui est avec toi ; chacun ne connaît l'autre que s'il est là.
func _compte() -> void:
	salon.duo.chats.assign(tous.filter(est_la))
	var ensemble: bool = salon.duo.chats.size() > 1
	for i in tous.size():
		tous[i].compagnon = tous[1 - i] if ensemble else null


## Tu passes dans une autre pièce, et ceux qui étaient avec toi te suivent. Rend celui qui t'y
## attendait déjà.
func change_de_cote() -> Chat:
	maison.balou.fuite.tous_la()
	for c: Chat in salon.duo.chats:
		dehors[c.qui] = au_jardin()
	for c in tous:
		if est_la(c) and not c.visible:
			_apparait(c)
			_attendu = null
			_t[c.qui] = randf_range(RESTE.x, RESTE.y)
			return c
	return null


## Il était là avant toi, occupé à ses affaires.
func installe(c: Chat) -> void:
	for quoi: String in ["soleil", "herbe", "coussin", "tapis", "fauteuil"]:
		var l := Lieux.tire(quoi)
		if l.is_empty() or l.get("etage", Lieux.SOL) != Lieux.SOL:
			continue
		Duo.met(c, ["couche", "assis", "allonge"].pick_random(), c.lieux.accessible(l.ou), l.cap)
		c._plan = [{fais = "reste", dure = randf_range(3.0, 7.0)}]
		return
	Duo.met(c, "assis", c.lieux.accessible(Lieux.autour(Vector3(0.7, 0, -0.6))), 0.0)
	c._plan = [{fais = "reste", dure = 3.0}]
