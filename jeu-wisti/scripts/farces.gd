class_name Farces
extends Node
## Ses bêtises qui dépendent de l'heure et de ce qui traîne : éteindre la lumière, dérouler le
## papier, chasser le papillon, toquer à l'écran, se pendre au rideau. Il en a l'idée tout seul.

signal raconte(quoi: String)

## Ce qui peut lui passer par la tête, et combien il en a envie.
const IDEES := {rouleau = 0.9, papillon = 0.8, rideau = 0.6, lumiere = 1.5}
const REPOS := 75.0  ## entre deux de ces bêtises (s)
const DORT := 200.0  ## dans le noir, au bout de ce temps, il rallume lui-même (s)
const PATIENCE := 24.0  ## tu ne touches à rien depuis ce temps : il vient toquer
const TOC := [0.95, 1.35, 2.75, 3.05]  ## quand sa patte tape la vitre
const PRES := 0.54

var salon: Node3D
var chat: Chat  ## celui qui les fait en ce moment
var rouleau: Rouleau
var papillon: Papillon

var _repos := 40.0  ## avant la prochaine
var _t := 0.0
var _noir := 0.0  ## depuis quand il fait noir
var _t_toque := 30.0  ## avant qu'il puisse revenir toquer
var _recul := -1.0  ## la vue d'avant, pendant qu'il est tout contre la vitre
var _touche := 0
var _au_rideau := false
var _ici_le_rideau := {}
var _court_apres := false  ## il chasse le rouleau
var _t_jeu := 0.0
var _jeux := 0  ## une seule poursuite par rouleau


func _init(s: Node3D) -> void:
	salon = s
	chat = s.chat
	for c: Chat in s.duo.chats:
		c.farces = self
	rouleau = Rouleau.new(chat)
	papillon = Papillon.new(chat)
	s.add_child(rouleau)
	s.add_child(papillon)
	rouleau.tombe.connect(
		func() -> void:
			_jeux = 0
			raconte.emit("rouleau")
	)
	papillon.sur_le_nez.connect(raconte.emit.bind("papillon"))
	papillon.sur_le_nez.connect(func() -> void: salon.effets.brille(papillon.ou()))


# ---------------------------------------------------------------- il en a l'idée


## Aucune n'est en cours : l'un ou l'autre peut s'y mettre.
func libre() -> bool:
	var farce := func(e: Dictionary) -> bool: return e.get("fais", "") == "farce"
	if farce.call(chat._etape) or chat._plan.any(farce) or _court_apres or _au_rideau:
		return false
	var file := rouleau.amuse() and _jeux < 1 and rouleau._chute < 8.0
	return not (papillon.la() or file or _recul > 0.0)


func _lie(c: Chat) -> void:
	chat = c
	rouleau.chat = c
	papillon.chat = c


## On s'occupe d'un autre chat : c'est lui qui viendra toquer à la vitre.
func reprend() -> void:
	if chat != salon.chat and libre():
		_lie(salon.chat)


## Ce que ce chat pourrait bien faire comme bêtise, là, maintenant.
func tente(c: Chat, envies: Dictionary) -> void:
	if _repos > 0.0 or salon.promenade or c.energie < 0.35 or (c != chat and not libre()):
		return
	for quoi: String in IDEES:
		if peut(quoi, c):
			envies[quoi] = IDEES[quoi]


func peut(quoi: String, c := chat) -> bool:
	match quoi:
		"rouleau":
			var b := {etage = Lieux.bords.rouleau.get("id", Lieux.SOL)}
			var la: bool = rouleau.visible and Lieux.bords.rouleau.has("siege")
			return la and rouleau.etat == Rouleau.RANGE and ASaTaille.atteint(c, b)
		"papillon":
			return not papillon.la() and salon.objets.sorti == ""
		"lumiere":
			return Piece.il_fait_nuit() and ASaTaille.a(c, "lampe")
		"rideau":
			return c.energie > 0.5 and Lieux.a("rideau")
	return false


func sait(quoi: String) -> bool:
	return IDEES.has(quoi)


## Les étapes d'une bêtise.
func plan(c: Chat, quoi: String, vitesse: float) -> Array[Dictionary]:
	_lie(c)
	_repos = REPOS
	match quoi:
		"rouleau":
			var b: Dictionary = Lieux.bords.rouleau
			var la := {ou = b.siege, cap = b.cap, etage = b.id, vue = Coins.vue(b.cap, 0.18)}
			la = ASaTaille.place(c, "rouleau", la)
			return _la_haut(la, "rouleau", rouleau.pousse, vitesse)
		"lumiere":
			var suite := _la_haut(
				ASaTaille.place(c, "lampe", Lieux.tire("lampe", c.position)),
				"lampe",
				_touche_la_lampe,
				vitesse
			)
			suite.append(Envies.pose("assis", 1.0, 2.5))
			suite.append_array(Envies.vers_toi(chat, 0.7))
			return suite
		"rideau":
			var l := ASaTaille.place(c, "rideau", Lieux.tire("rideau", c.position))
			return [
				{
					fais = "va",
					vers = l.ou,
					allure = vitesse,
					cap = Chat._cap(l.ou, l.la),
					lieu = "rideau",
					chez = l
				},
				Envies.pose("tapi", 0.4, 0.7),
				{fais = "farce", de = _au_rideau_de},
			]
	return [
		{fais = "farce", de = papillon.guette},
		{fais = "reste", dure = 0.2},
	]


## Il monte là, s'assoit, et fait sa bêtise.
func _la_haut(l: Dictionary, lieu: String, farce: Callable, vitesse: float) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if chat.etage != l.etage:
		suite.append_array(Envies.monte(chat, l.etage, "", {}, vitesse))
	suite.append({fais = "va", vers = l.ou, allure = 0.3, cap = l.cap, lieu = lieu, chez = l})
	suite.append(Envies.pose("assis", 1.2, 1.0))
	suite.append({fais = "farce", de = farce})
	return suite


# ---------------------------------------------------------------- la lampe


## La lampe, toi, la lampe... et clic. Vrai quand il a fini.
func _touche_la_lampe(delta: float) -> bool:
	var e := chat._etape
	var p := chat.allure.prise
	var lampe: Vector3 = chat.chez.get("la", Vector3.INF)
	var vers := (chat.position - lampe) * Vector3(1, 0, 1)
	if not e.has("parti"):
		if chat.etat != "assis" or vers.length() > 0.50 or not Piece.il_fait_nuit():
			return true
		e.parti = true
		_t = 0.0
	_t += delta
	if _t < 1.1:
		_montre(lampe)
	elif _t < 2.7:
		_montre(Vector3.INF)
	elif _t < 3.35:
		var u := _t - 2.7
		var cote := vers.normalized()
		var loin := 0.10 * (1.0 - smoothstep(0.10, 0.42, u))
		var la := lampe + cote * ((chat.chez.large as float) + Prise.COUSSIN * chat.taille + loin)
		_montre(lampe)
		p.vise(
			0, la + Vector3(0, 0.02 + loin * 0.5, 0), (cote + Vector3.UP * 0.5).normalized(), 24.0
		)
		if u > 0.42 and u - delta <= 0.42:
			clic(salon.piece.eteint)
			raconte.emit("lumiere")
	else:  # et maintenant, il te regarde. Deux yeux, c'est tout ce qu'on voit
		p.lache(0)
		_montre(Vector3.INF)
	return _t > 5.6


## On allume, ou on éteint : toi comme lui.
func clic(allume: bool) -> void:
	if not salon.piece.allume(allume):
		return
	_noir = 0.0
	Bruitages.joue("clic", 0.8, 1.05 if allume else 0.9)
	Attention.bruit(salon.camera.global_position, 0.5, "clic")
	if salon.partie.vibrations and salon.ui.avec:
		Input.vibrate_handheld(18, 0.35)


## Un petit coup du doigt sur ses bêtises : le papier se rembobine, la lampe se rallume.
func touche(p: Vector2) -> bool:
	if rouleau.touche(salon.camera, p):
		_court_apres = false
		if chat.plumeau.is_finite() and salon.objets.sorti == "" and not papillon.la():
			chat.plumeau = Vector3.INF
		rouleau.rembobine()
		return true
	return touche_une_lampe(p)


## Le doigt a touché une lampe ; p dans l'image de la pièce. Faux si ce n'en était pas une.
func touche_une_lampe(p: Vector2) -> bool:
	if not Piece.il_fait_nuit():
		return false
	var c: Camera3D = salon.camera
	for q in salon.piece.salle.lampes():
		var l: Vector3 = q.ou
		if q.has("fenetre") or c.is_position_behind(l) or not q.meuble.visible:
			continue
		var t: Array = q.meuble.ce.taille
		var bord := l + c.global_basis.x * clampf(minf(t[0], t[2]) * 0.5, 0.09, 0.22)
		var vu := c.unproject_position(l)
		if vu.distance_to(p) < maxf(vu.distance_to(c.unproject_position(bord)), 55.0):
			clic(salon.piece.eteint)
			return true
	return false


func _montre(quoi: Vector3) -> void:
	chat._regard_libre = quoi
	chat._t_regard = 0.6


# ---------------------------------------------------------------- le rideau


## Il bondit sur le rideau, et ses griffes tiennent.
func _au_rideau_de(_delta: float) -> bool:
	var a := chat.allure
	var l := chat.chez
	if not chat._etape.has("parti"):
		if not l.has("la") or chat.position.distance_to(l.ou) > 0.35:
			return true
		if chat.main_dessus:
			return false
		chat._etape.parti = true
		_montre(l.la)
		chat.etat = "saut"
		_ici_le_rideau = l
		var vers: Vector3 = l.la + ((l.ou - l.la) * Vector3(1, 0, 1)).normalized() * 0.10
		vers.y = 0.70 * chat.taille
		a.saute(vers, Chat._cap(chat.position, vers), true)
		return false
	if a.saut <= 0.0:
		return true
	l = _ici_le_rideau
	var vide: Vector3 = ((l.ou - l.la) * Vector3(1, 0, 1)).normalized()
	if a.decolle() and (a.place - l.la).dot(vide) < 0.30:
		_au_rideau = true
		chat.cascade.grimpe_au_rideau(l.la, vide)
		raconte.emit("rideau")
	return false


# ---------------------------------------------------------------- toc, toc


## Il s'approche tout contre la vitre, et il tape. Vrai quand il a fini.
func _toque(delta: float) -> bool:
	var c: Camera3D = salon.camera
	var p := chat.allure.prise
	if not chat._etape.has("parti"):
		if chat.etat != "assis" or salon._calme < 1.0 or not salon.ui.avec:
			return true
		chat._etape.parti = true
		_t = 0.0
		_touche = 0
		_recul = salon._recul_voulu
	if salon._calme < 0.5 or not salon.ui.avec or _t > 4.6:
		_repart()
		return true
	_t += delta
	_montre(Vector3.INF)
	# il emplit l'image, face à face
	salon._t_vue = 0.0
	salon._recul_voulu = PRES
	salon._lacet_voulu = lerp_angle(salon._lacet_voulu, chat.rotation.y, 1.0 - exp(-delta * 4.0))
	salon._tangage_voulu = lerpf(salon._tangage_voulu, 0.05, 1.0 - exp(-delta * 4.0))
	var k := 1 if _touche < 2 else 0
	var u: float = _t - (TOC[_touche] if _touche < TOC.size() else 99.0)
	var leve := _t > 0.55 and _t < TOC[1] + 0.22 or _t > TOC[2] - 0.45 and _t < TOC[3] + 0.22
	if leve:
		var face := (c.global_position - chat.visage()).normalized()
		var cote := c.global_basis.x * (-0.016 if k == 1 else 0.016)
		var tape := 1.0 - smoothstep(0.0, 0.13, absf(u)) if _touche < TOC.size() else 0.0
		var la := c.global_position - face * (0.155 + 0.055 * (1.0 - tape)) + cote
		la += c.global_basis.y * -0.008
		p.vise(k, la, (-face + Vector3.UP * 0.2).normalized(), 26.0)
	else:
		p.lache()
	if u >= 0.0 and _touche < TOC.size():
		_touche += 1
		_tape_la_vitre(k)
	return false


func _tape_la_vitre(k: int) -> void:
	var c: Camera3D = salon.camera
	var patte := chat._pres("doigts.R" if k == 1 else "doigts.L", Toucher.PATTE)
	salon.ui.traces.pose(c.unproject_position(patte))
	Bruitages.joue("toc", 0.9 if _touche % 2 else 1.0, 1.0)
	if salon.partie.vibrations:
		Input.vibrate_handheld(24, 0.55)
	if _touche == 1:
		raconte.emit("ecran")
	elif _touche == TOC.size():
		chat.miaule(false)


func _repart() -> void:
	chat.allure.prise.lache()
	if _recul > 0.0:
		if salon._recul_voulu == PRES:
			salon._recul_voulu = _recul
		_recul = -1.0


## Il te voit, là, derrière la vitre. Pourquoi tu ne joues pas ?
func tape_a_la_vitre() -> void:
	_t_toque = 170.0
	chat.oublie()
	var ou := chat.lieux.accessible(Lieux.autour(Vector3(0, 0, 0.40)))
	chat._plan = [
		{fais = "va", vers = ou, allure = 0.7, cap = "toi", queue = 1.0},
		Envies.pose("assis", 1.0, 0.6),
		{fais = "farce", de = _toque},
		Envies.pose("assis", 1.0, 5.0),
	]


# ---------------------------------------------------------------- et le temps passe


func _process(delta: float) -> void:
	if salon.promenade:
		return
	_repos -= delta
	_t_toque -= delta
	reprend()
	_suit_le_rouleau()
	_suit_le_rideau(delta)
	if papillon.la() and salon.objets.sorti in Objets.JOUETS:
		papillon.file()
	if _recul > 0.0 and chat._etape.get("de", Callable()) != _toque:  # on l'a interrompu
		_repart()
	if salon.piece.eteint:
		_noir += delta
		if _noir > DORT:
			clic(true)
	if (
		_t_toque < 0.0
		and salon._calme > PATIENCE
		and chat == salon.chat
		and _il_s_ennuie()
		and salon.ui.avec
		and not salon.ui.occupe()
		and salon.objets.sorti == ""
		and chat.automatique
		and chat.etage == Lieux.SOL
		and chat.etat in ["assis", "debout", "marche", "campe", "couche"]
		and not chat._joue()
		and not (chat.porter.actif or chat.cascade.actif() or chat.folie.actif())
	):
		tape_a_la_vitre()


## Il n'a rien d'autre en tête : ni toi qui rentres, ni son bol, ni une bêtise en cours.
func _il_s_ennuie() -> bool:
	if chat._attendu or chat.joie > 0.05 or not chat._plan.is_empty():
		return false
	var e := chat._etape
	return e.get("fais", "") != "farce" and not e.has("repas") and not e.has("emoi")


## Le rouleau file : Wisti ne va quand même pas le laisser partir.
func _suit_le_rouleau() -> void:
	if not _court_apres:
		if (
			rouleau.amuse()
			and rouleau._chute > 2.7
			and rouleau._chute < 60.0
			and chat._etape.get("fais", "") != "farce"
			and salon.objets.sorti == ""
			and not chat._joue()
			and not (chat.porter.actif or chat.cascade.actif() or papillon.la())
			and _jeux < 1
			and not chat._attendu
			and chat.joie < 0.05
		):
			_court_apres = true
			_jeux += 1
			_t_jeu = 0.0
		return
	_t_jeu += get_process_delta_time()
	var fini := not rouleau.amuse() or _t_jeu > 16.0 or chat.main_dessus or chat.porter.actif
	if fini or salon.objets.sorti != "" or chat.cascade.actif():
		_court_apres = false
		if salon.objets.sorti == "":
			chat.plumeau = Vector3.INF
			if not chat.porter.actif and not chat.cascade.actif():
				chat._plan = [Envies.pose("assis", 0.9, 1.2)]  # qui, moi ?
				chat._plan.append_array(Envies.toilette())
		return
	chat.plumeau = rouleau.ou()


func _suit_le_rideau(_delta: float) -> void:
	if not _au_rideau:
		return
	var c := chat.cascade
	var tenu := c.actif() and c.sorte == "rideau" and c.phase == Cascade.ACCROCHE
	if tenu:
		var p: Dictionary = chat.allure.pantin.prises[0]
		salon.piece.tire_le_rideau(p.la, 1.0)
	else:
		_au_rideau = false
		salon.piece.tire_le_rideau(Vector3.ZERO, 0.0)


## Tout se range : on part en balade.
func range_tout() -> void:
	rouleau.range_le()
	papillon.disparait()
	_court_apres = false
	_jeux = 0
