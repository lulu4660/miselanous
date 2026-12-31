class_name TapeLa
extends Node
## La caresse secrète : un petit coup sur le nez, sur une oreille, sur une oreille, puis encore sur
## le nez. Les deux chats se mettent face à face, se lèvent et se tapent dans les pattes.

const SUITE := ["nez", "oreille", "oreille", "nez"]
const TROP_TARD := 2.2  ## entre deux petits coups (s)
const NOTES := [0.0, 1.0, 1.122, 1.26]  ## elle monte : c'est la bonne voie
const PRES := 0.060  ## un doigt est large (m, à la taille de sa tête)
const PORTEE := 0.235  ## debout, d'un chat à ses pattes tendues (m)
const HAUT := 0.40  ## où leurs pattes se touchent (m)
const COUPS := [[0.65, 1.0], [1.20, -1.0], [1.95, 0.0]]  ## quand, et de quelle patte (0 : les deux)
const PATIENCE := 9.0  ## il attend l'autre, mais pas toute la nuit

var en_cours := false
var _s: Surprises
var _fait := 0  ## où on en est de la suite
var _t := 0.0
var _la := Vector3.ZERO  ## là où leurs pattes se rencontrent
var _axe := Vector3.RIGHT
var _u := -1.0  ## depuis qu'ils sont debout tous les deux
var _coup := 0
var _places := {}  ## chat : {ou, cap}
var _finis := {}
var _attente := 0.0


func _init(s: Surprises) -> void:
	_s = s
	name = "TapeLa"
	s.doigt.tombe.connect(touche)


func _process(delta: float) -> void:
	_t += delta
	if _t > TROP_TARD:
		_fait = 0
	if en_cours:
		_attente += delta
		_s.montre(_la + Vector3(0, 0.06, 0))
		if _attente > 26.0 or not _s.chez_nous() or _places.keys().all(_a_fini):
			_arrete()


# ---------------------------------------------------------------- le doigt


## Un petit coup vient de tomber là, sur l'image de la pièce.
func touche(p: Vector2) -> void:
	if en_cours or not _s.salon.ui.avec or not _s.libre():
		return
	var ou := _sous(_s.salon.chat, p)
	if ou != SUITE[_fait]:
		_fait = 1 if ou == SUITE[0] else 0
		_t = 0.0
		return
	_t = 0.0
	_fait += 1
	if _fait == SUITE.size():
		_fait = 0
		commence()
	elif _fait > 1:
		Bruits.joue("tinte", NOTES[_fait - 1])


## Son nez, une oreille, ou rien de tout cela.
func _sous(c: Chat, p: Vector2) -> String:
	var cam: Camera3D = _s.salon.camera
	var grand := c.taille * c.tete
	var br := c.vivant.tete_monde * Basis.from_scale(Vector3.ONE * grand)
	var nuque := c.vivant.tete_ou if c.vivant.tete_ou.is_finite() else c._os("tete")
	var crane := nuque + br * Vector3(0, 0.012, 0.055)
	var un := cam.unproject_position(crane).distance_to(
		cam.unproject_position(crane + cam.global_basis.x * PRES * grand)
	)
	var nez := cam.unproject_position(nuque + br * Vector3(0, -0.028, 0.140)).distance_to(p)
	var oreille := INF
	for x: float in [0.054, -0.054]:
		var la := cam.unproject_position(crane + br * Vector3(x, 0.078, -0.02))
		oreille = minf(oreille, la.distance_to(p))
	if minf(nez, oreille) > un:
		return ""
	return "nez" if nez < oreille else "oreille"


# ---------------------------------------------------------------- la scène


func commence() -> void:
	var a: Chat = _s.salon.chat
	var b: Chat = a.compagnon
	_s.trouve("patte")
	if b == null or not b.visible or not Duo.dispo(b) or not _se_place(a, b):
		_s.salon.farces.chat = a  # tout seul, c'est dans ta main qu'il tape
		_s.salon.farces.tape_a_la_vitre()
		return
	en_cours = true
	_u = -1.0
	_coup = 0
	_attente = 0.0
	_finis.clear()
	for c: Chat in [a, b]:
		c.oublie()
		c.energie = maxf(c.energie, 0.6)
		c.plaisir = 0.0
		if c.etat in Chat.PAR_COUCHE:
			c._plan.append(Envies.pose("couche", 0.5, 0.1))
		c._plan.append_array(Envies.descend(c.etage))
		var la: Dictionary = _places[c]
		c._plan.append(
			{fais = "va", vers = la.ou, allure = 0.9, cap = la.cap, queue = 1.0, nez = true}
		)
		c._plan.append({fais = "scene", de = _tape.bind(c), objet = self})
	a.miaule(true)


## Un endroit dégagé, de profil : on les voit bien tous les deux.
func _se_place(a: Chat, b: Chat) -> bool:
	var l := face_a_face(a, b, _s.salon.camera.global_basis.x, PORTEE)
	if l.is_empty():
		return false
	_axe = l.axe
	_la = l.la + Vector3.UP * HAUT * (a.taille + b.taille) * 0.5
	_places = l.places
	return true


## Où les mettre l'un devant l'autre, de part et d'autre d'un même point, avec de la place derrière
## eux : {la, axe, places = {chat : {ou, cap}}}, ou rien. ecart : de ce point à chacun.
static func face_a_face(
	a: Chat, b: Chat, droite: Vector3, ecart: float, de := Vector3.INF
) -> Dictionary:
	var ici := de if de.is_finite() else Lieux.autour(a.position * Vector3(1, 0, 1))
	ici = a.lieux.accessible(ici)
	droite = (droite * Vector3(1, 0, 1)).normalized()
	for loin: float in [0.0, 0.35, 0.7, 1.1]:
		for i in 1 if loin <= 0.0 else 8:
			var p := ici + Vector3(cos(i * PI * 0.25), 0, sin(i * PI * 0.25)) * loin
			for tour: float in [0.0, 0.35, -0.35, 0.7, -0.7]:
				var axe := droite.rotated(Vector3.UP, tour)
				if (b.position - a.position).dot(axe) < 0.0:
					axe = -axe  # personne ne passe derrière l'autre
				if _tient(a, p, -axe, ecart) and _tient(b, p, axe, ecart):
					return {
						la = p,
						axe = axe,
						places =
						{
							a: {ou = p - axe * ecart * a.taille, cap = atan2(axe.x, axe.z)},
							b: {ou = p + axe * ecart * b.taille, cap = atan2(-axe.x, -axe.z)},
						}
					}
	return {}


static func _tient(c: Chat, p: Vector3, cote: Vector3, ecart: float) -> bool:
	for l: float in [ecart, ecart + 0.22]:
		var q := p + cote * l * c.taille
		var la := Vector2(q.x, q.z)
		if Lieux.meubles(la) < 0.17 or not c.lieux.on_y_va(la):
			return false
	return true


func _y_sont() -> bool:
	return _places.keys().all(
		func(c: Chat) -> bool: return c._etape.get("objet", null) == self and not c.porter.actif
	)


func _a_fini(c: Chat) -> bool:
	if _finis.has(c):
		return true
	return ([c._etape] + c._plan).all(
		func(e: Dictionary) -> bool: return e.get("objet", null) != self
	)


## L'un des deux : il attend l'autre, se dresse, tape une patte, l'autre patte, puis les deux.
func _tape(delta: float, c: Chat) -> bool:
	var a := c.allure
	var la: Dictionary = _places[c]
	c._regard_libre = c.compagnon.visage()
	c._t_regard = 0.4
	c.excitation = maxf(c.excitation, 0.35)
	var seul := not _y_sont() and (c._t_etape > PATIENCE or _a_fini(c.compagnon))
	if not en_cours or _finis.has(c) or seul:
		return _repose(c)
	if not _y_sont():
		if c.etat != "assis" and a.vitesse < 0.1:
			c.va("assis", 0.5)
		a.s_ajuste(la.ou, la.cap, delta)
		return false
	a.s_ajuste(la.ou, la.cap, delta)
	if c.etat != "dresse":
		if a.vitesse < 0.1 and a.progres >= 1.0:
			c.va("dresse", 0.45)
	elif _u < 0.0:
		if _places.keys().all(_est_dresse):
			_u = 0.0
	elif _u > COUPS[-1][0] + 0.55:
		_finis[c] = true
		return _repose(c)
	else:
		if c == _places.keys()[0]:  # un seul des deux bat la mesure
			_u += delta
			_bat()
		_mains(c)
	return false


func _est_dresse(c: Chat) -> bool:
	return c.etat == "dresse" and c.allure.progres >= 0.8


## Où vont ses deux pattes en ce moment.
func _mains(c: Chat) -> void:
	var p := c.allure.prise
	var face := (_la - (_places[c] as Dictionary).ou as Vector3) * Vector3(1, 0, 1)
	face = face.normalized()
	p.pli = 6.0
	for k in 2:
		var s := signf(c.global_basis.x.dot(_travers())) * (1.0 - 2.0 * k)
		var tape := 0.0
		for q: Array in COUPS:
			if q[1] == 0.0 or q[1] == s:
				tape = maxf(tape, 1.0 - smoothstep(0.0, 0.17, absf(_u - q[0])))
		var ou := _la + _travers() * s * 0.045 * c.taille
		ou -= face * (0.012 + 0.125 * (1.0 - tape)) * c.taille
		ou += Vector3.UP * (0.035 * tape - 0.045 * (1.0 - tape)) * c.taille
		p.vise(k, ou, (-face + Vector3.UP * 0.25).normalized(), 26.0)


## Le même côté du monde pour les deux.
func _travers() -> Vector3:
	return _axe.cross(Vector3.UP)


func _bat() -> void:
	if _coup >= COUPS.size() or _u < COUPS[_coup][0]:
		return
	_coup += 1
	var fini := _coup == COUPS.size()
	Bruitages.joue("tape_la", 1.0 if fini else 0.8, 1.0 if fini else 1.12)
	if _s.salon.partie.vibrations:
		Input.vibrate_handheld(30 if fini else 16, 0.6)
	if fini:
		_s.salon.effets.brille(_la)
		for c: Chat in _places:
			c.affection = minf(c.affection + 1.0, 100.0)


## C'est fait : ils retombent sur leurs pattes et te regardent, l'air de rien.
func _repose(c: Chat) -> bool:
	c.allure.prise.lache()
	if c.etat == "dresse":
		c.va("debout", 0.42)
	c._plan.clear()
	c._plan.append(Envies.pose("debout", 0.5, 0.1))
	var suite := Envies.pose("assis", 0.9, 4.5)
	suite.geste = {quoi = "sourit", dure = 1.8, sens = 1.0}
	c._plan.append(suite)
	c._regard_libre = _s.salon.camera.global_position
	c._t_regard = 4.0
	return true


func _arrete() -> void:
	en_cours = false
	if _coup >= COUPS.size():
		_s.salon.chat.miaule(false)
		_s.salon.ui.bulle("Et tape là !")
