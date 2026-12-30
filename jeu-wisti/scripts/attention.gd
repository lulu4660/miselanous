class_name Attention
extends RefCounted
## Ce qui retient son attention. Un bruit : ses oreilles y vont d'abord, chacune de son côté, et
## elles y restent pendant que sa tête tourne ; puis ses yeux sautent dessus, et sa tête les suit.
## S'il est fort et tout près, il sursaute. Entendu dix fois, il ne l'intéresse plus.

const LAS := 70.0  ## le temps d'oublier qu'un bruit l'avait lassé (s)
const PORTEE := 2.0  ## un bruit y est déjà deux fois moins fort (m)
## Ceux qui peuvent le faire sursauter ; les autres, il les connaît.
const BRUSQUES := ["tombe", "heurt", "claque", "carton", "gobelet"]
const PAISIBLES := ["assis", "debout", "campe", "couche", "allonge", "pain", "pacha"]

static var _bruits: Array[Dictionary] = []
static var _dernier := 0

var chat: Chat
var arriere := 0.0  ## les oreilles couchées pour rire, quand il se bagarre (0 à 1)
var ouvre := 0.0  ## endormi, il entrouvre un œil

var _lu := 0
var _las := {}
var _son := Vector3.INF  ## là d'où venait le dernier bruit
var _t_son := 0.0
var _alerte := Vector3.INF  ## ce qu'il regarde, le temps de comprendre
var _t_alerte := 0.0
var _retard := 0.0  ## ses oreilles y sont déjà ; ses yeux, pas encore
var _t_sursaut := 0.0
var _vague := [Vector3.INF, Vector3.INF]  ## ce que chaque oreille écoute au loin
var _t_vague := [1.0, 2.0]
var _pas := Vector3.INF  ## le point du sol qu'il fixe en marchant
var _leve := [false, false]
var _courait := false
var _t_doux := 6.0  ## avant de te cligner des yeux, tout doucement


func _init(c: Chat) -> void:
	chat = c
	_lu = _dernier


## Quelque chose fait du bruit là. force : 0,1 un frôlement, 1 un fracas ; de : le chat qui l'a fait.
static func bruit(ou: Vector3, force: float, genre: String, de: Chat = null) -> void:
	_dernier += 1
	_bruits.append({n = _dernier, ou = ou, force = force, genre = genre, de = de})
	if _bruits.size() > 12:
		_bruits.pop_front()


func maj(delta: float) -> void:
	for genre: String in _las.keys():
		_las[genre] -= delta / LAS
		if _las[genre] <= 0.0:
			_las.erase(genre)
	for b in _bruits:
		if b.n > _lu and b.de != chat:
			_entend(b)
	_lu = _dernier
	_t_son -= delta
	_t_sursaut -= delta
	_retard -= delta
	if _retard <= 0.0:
		_t_alerte -= delta
	ouvre = move_toward(ouvre, 0.0, delta * 0.45)
	arriere = move_toward(arriere, 0.0, delta * 1.5)
	_epie_l_autre()
	_oreilles(delta)
	_regarde(delta)


## Il s'intéresse à ce point, ce temps-là. vite : sans attendre.
func guette(ou: Vector3, dure: float, vite := false) -> void:
	if _t_alerte <= 0.0 or vite:
		_retard = 0.0 if vite else randf_range(0.10, 0.22)
	_alerte = ou
	_t_alerte = maxf(_t_alerte, dure)
	_son = ou
	_t_son = maxf(_t_son, dure)


func alerte() -> bool:
	return _t_alerte > 0.0


func dort() -> bool:
	return chat.etat in Chat.DORMEUSES


func _entend(b: Dictionary) -> void:
	var d: float = chat.position.distance_to(b.ou)
	var deja: float = _las.get(b.genre, 0.0)
	var f: float = b.force / (1.0 + (d / PORTEE) ** 2) * (1.0 - 0.85 * deja)
	_las[b.genre] = minf(deja + 0.22, 1.0)
	if dort():
		f *= 0.6
	elif chat._joue() or chat.etat == "mange" or chat._caresse > 0.3:
		f *= 0.45
	if f < 0.05 or chat.cascade.actif():
		return
	_son = b.ou
	_t_son = 0.4 + 2.2 * f
	if dort():
		if f > 0.20:
			ouvre = 0.75
		if f > 0.45:
			chat.humeur.reveille(b.ou)
		return
	if f > 0.75 and b.genre in BRUSQUES and _t_sursaut <= 0.0:
		_sursaute(b.ou)
	elif f > 0.15 and not chat._joue():
		guette(b.ou, 0.6 + 2.0 * f)
		if f > 0.28 and chat.etat == "marche" and chat.allure.vitesse < 0.9:
			if not chat.allure.en_halte():  # il s'arrête net, une patte en l'air
				chat.allure.halte(0.5 + 1.2 * f, randf() < 0.6)


## Tout son corps se ramasse d'un coup ; les yeux ronds, il fixe ce qui a fait ça.
func _sursaute(ou: Vector3) -> void:
	_t_sursaut = 25.0
	guette(ou, randf_range(2.0, 3.2), true)
	var fuit := ((chat.position - ou) * Vector3(1, 0, 1)).normalized()
	chat.allure.choc(fuit * 1.1 + Vector3(0, -0.9, 0))
	chat.excitation = maxf(chat.excitation, 0.8)
	chat.allure.gestes.fait("sursaut", 0.7)
	if chat.porter.actif or chat.etage != Lieux.SOL or not Duo.dispo(chat):
		return
	if chat.etat not in ["marche", "debout", "campe", "assis", "renifle"] or randf() < 0.35:
		return
	# il file un peu plus loin, puis se retourne pour voir ce que c'était
	var la := chat.lieux.accessible(chat.position + fuit * randf_range(0.7, 1.1))
	if la.distance_to(chat.position) < 0.35:
		return
	chat.oublie()
	chat._plan.append(Envies.pose("tapi", 0.14, 0.12))
	chat._plan.append({fais = "va", vers = la, allure = 1.7, cap = Chat._cap(la, ou), avant = 0.0})
	chat._plan.append(Envies.pose("tapi", 0.4, randf_range(1.0, 2.2)))
	chat._plan.append(Envies.pose("assis", 1.0, randf_range(2.0, 4.0)))


## L'autre se met à courir, saute, ou joue : ça le regarde.
func _epie_l_autre() -> void:
	var l := chat.compagnon
	if l == null or not l.visible or chat._joue():
		return
	var court := l.allure.vitesse > 0.85 or l.allure.saut > 0.0 or l._joue() or l.cascade.actif()
	if court and not _courait:
		var d := chat.position.distance_to(l.position)
		_son = l.position
		_t_son = maxf(_t_son, 1.0)
		if d < 3.5 and not dort() and randf() < 0.85 and chat.duo:
			chat.duo.suit_des_yeux(chat, randf_range(1.6, 3.5))
	_courait = court


# ---------------------------------------------------------------- oreilles


func _oreilles(delta: float) -> void:
	var v := chat.vivant
	for k in 2:
		_t_vague[k] -= delta
		if _t_vague[k] <= 0.0:  # un bruit que nous n'entendons pas, quelque part dehors
			var calme := 2.2 if dort() else 1.0
			if _vague[k].is_finite() or randf() < 0.45:
				_vague[k] = Vector3.INF
				_t_vague[k] = randf_range(1.0, 5.0) * calme
			else:
				var a := chat.rotation.y + (1.0 - 2.0 * k) * randf_range(0.5, 2.6)
				_vague[k] = chat.position + Vector3(sin(a), 0.2, cos(a)) * 3.0
				_t_vague[k] = randf_range(0.5, 1.8)
		v.entend[k] = _son if _t_son > 0.0 else _vague[k]
		v.ecoute_fort[k] = 1.0 if _t_son > 0.0 else 0.42
	if _t_alerte > 0.0 and _alerte.is_finite():  # la plus proche y reste ; l'autre écoute aussi
		v.entend[0] = _alerte
		v.entend[1] = _alerte
		v.ecoute_fort.fill(1.0)


# ---------------------------------------------------------------- regard


## Ce qu'il regarde, et à quel point sa tête s'en mêle.
func _regarde(delta: float) -> void:
	var c := chat
	c._t_regard -= delta
	if c._t_regard < 0.0:
		c._t_regard = randf_range(2.0, 5.5)
		c._regard_libre = Envies.regarde(c)
	var toi := c.camera.global_position if c.camera else Vector3(0, 0.3, 2)
	var vise := toi
	var att := 1.0
	var guet := _t_alerte > 0.0 and _retard <= 0.0 and _alerte.is_finite()
	if c._joue():
		vise = toi if c.jeu.te_regarde else c.plumeau
	elif guet and c._caresse < 0.5:
		vise = _alerte
	elif c._caresse < 0.2 and c._regard_libre != Vector3.INF:
		vise = c._regard_libre
	elif c.etat in PAISIBLES:
		_te_sourit(delta)
	if c.porter.actif:
		vise = toi
		att = 0.85 if c.etat == "pendu" else 0.7
	elif c.etat == "chute":  # il ne regarde rien : il cherche le sol
		att = 0.0
	elif c.etat == "saut" and not c._joue():
		vise = c.allure.cible_du_saut() + Vector3(0, 0.05, 0)
		att = 0.55
		if not vise.is_finite():
			vise = c.global_position + c.global_basis.z + Vector3(0, 0.25, 0)
	elif c.etat == "marche" and not c._joue():
		vise = _devant_ses_pas()
		att = 0.6
		# il vient vers toi sans te quitter des yeux
		if c.allure.queue_haute > 0.5 and c.camera and c.endroit == "":
			var d := toi - c.global_position
			if absf(angle_difference(c.rotation.y, atan2(d.x, d.z))) < 0.9:
				vise = toi
				att = 0.9
		c._t_curieux -= delta
		if guet:
			vise = _alerte
			att = 1.0 if c.allure.en_halte() else 0.7
		elif c._t_curieux > 0.0:
			vise = c._curieux
			att = 1.0 if c.allure.en_halte() else 0.7
	elif (
		c.allure.gestes.se_frotte()
		or c.etat in ["soin", "toilette", "ventre", "etire", "renifle", "gratte", "mange"]
		or dort()
	):
		att = 0.0
	elif c.etat == "patte":
		att = 0.7
	if c.jeu.fait in ["gueule", "pose"]:
		att = 0.3
	elif c.jeu.fait == "tient" and c.etat == "joue":  # le cou reste dans la ligne du dos
		att = 0.45
	att *= 1.0 - c.allure.prise.penche
	c.vivant.cible = vise
	c.vivant.vif = lerpf(
		0.45, 1.0, clampf(c.excitation + (0.55 if guet or c._joue() else 0.0), 0.0, 1.0)
	)
	c.vivant.attention = move_toward(c.vivant.attention, att, delta * 1.6)


## En marchant, un chat fixe un point du sol, à trois quarts de mètre ; à chaque patte avant qu'il
## lève, son regard saute au suivant.
func _devant_ses_pas() -> Vector3:
	var a := chat.allure
	var neuf := not _pas.is_finite()
	for k in 2:
		var leve: bool = a._etat[k] == Allure.LEVEE
		neuf = neuf or (leve and not _leve[k])
		_leve[k] = leve
	var la := a.regarde_devant()
	if neuf or _pas.distance_to(chat.position) < 0.35 * chat.taille:
		_pas = la
	elif _pas.distance_to(la) > 0.5:  # il tourne
		_pas = la
	return _pas


## Détendu, il te regarde et ferme les yeux tout doucement : chez lui, c'est un sourire.
func _te_sourit(delta: float) -> void:
	_t_doux -= delta
	if _t_doux > 0.0 or chat.excitation > 0.35 or chat.allure.gestes.occupe():
		return
	_t_doux = randf_range(9.0, 22.0)
	chat.allure.gestes.fait("sourit", randf_range(1.8, 2.6))


static func oublie() -> void:
	_bruits.clear()
