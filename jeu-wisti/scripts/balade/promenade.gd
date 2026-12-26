class_name Promenade
extends Node3D
## La balade : Wisti dehors, en laisse, et toi qui le mènes du bout du doigt (voir Manche).
## Le doigt levé, il continue sur sa lancée, puis reprend de lui-même le chemin que tu as tracé.

enum { SUIT, TIENT, FAIT, FIN }

const FLANE := 0.56
const DEPART := Vector3(-3.0, 0.0, 12.75)
const CHAMP := 44.0
const RECUL := 2.45
const ANGLES: Array[float] = [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.35, -1.35]

var salon: Node3D
var partie: Partie
var chat: Chat
var camera: Camera3D
var quartier: Quartier
var rencontres: Rencontres
var trajet := PackedVector2Array()
var trace := PackedVector2Array()  ## par où il est vraiment passé
var bilan := {temps = 0.0, metres = 0.0, rencontres = [], tresors = [], pieces = 0}
var mode := SUIT
var manche: Manche:
	get:
		return salon.ui.outils.manche
var fini := false
var interet := Vector3.INF  ## ce qui se passe à côté de lui : la caméra le garde dans l'image

var _harnais: Harnais
var _laisse: Laisse
var _dt := 0.0
var _sons: Array[AudioStreamPlayer] = []
var _i := 0  ## où il en est de son chemin
var _t := 0.0
var _t_mode := 0.0
var _t_pause := 9.0
var _t_route := 0.0  ## avant de chercher à nouveau comment rejoindre son chemin
var _doigts := {}
var _geste := ""
var _doigt := Vector2.ZERO
var _appui := 0.0
var _depart := Vector2.ZERO  ## où le doigt s'est posé
var _ecart := 0.0  ## le plus loin qu'il s'en soit éloigné
var _vif := 0.0  ## vitesse du doigt vers le bas (pixels par seconde)
var _tire := 0.0  ## depuis quand tu l'arraches à ce qu'il fait
var _bloque := 0.0
var _prevenu := false  ## on a dit qu'on ne le porte pas dehors
var _parti_de_lui := 0.0  ## posé sur lui, le doigt a glissé à côté : c'est pour le guider
var _dernier := Vector3.INF
var _avant := Vector3.ZERO
var _t_vibre := 0.0
var _cote := 0.0
var _cap_main := 0.0  ## la direction voulue, dans le monde
var _lance := 0.0  ## le doigt levé, il continue encore un peu
var _lance_vite := 0.0
# la caméra
var _cap_vue := PI
var _vit_cap := 0.0
var _vise := Vector3.ZERO
var _vit_vise := Vector3.ZERO
var _loin := RECUL
var _vit_loin := 0.0
var _zoom := 1.0
var _vue := 0.0
var _monte := 0.0
var _vers := 0.0  ## 1 : elle cadre aussi ce qui l'intéresse
var _la := Vector3.ZERO
var _detour := 0.0  ## de combien elle glisse de côté quand un mur la gêne


func _init(s: Node3D, chemin: PackedVector2Array, prevues: Array[Dictionary]) -> void:
	salon = s
	partie = s.partie
	chat = s.chat
	camera = s.camera
	trajet = chemin
	quartier = Quartier.new()
	add_child(quartier)
	rencontres = Rencontres.new(self, prevues)


func _ready() -> void:
	chat.lieux = LieuxDehors.new(quartier)
	chat.oublie()
	chat.guide = _apres
	chat.automatique = false
	chat.penombre = 0.26  # au grand jour, des fentes
	chat._attendu = false
	chat.etage = Lieux.SOL
	chat.endroit = ""
	chat._regard_libre = Vector3.INF
	chat.plaisir = 0.0
	chat.energie = 1.0
	chat._t_flane = 6.0  # il est content de sortir : il part d'un bon pas
	chat.va("debout")
	chat.place(DEPART, PI)
	quartier.reflets(chat)
	_harnais = Harnais.new(chat)
	chat.squelette.add_child(_harnais)
	_harnais.porte(true)
	_laisse = Laisse.new()
	add_child(_laisse)
	chat.vivant.modification_processed.connect(_colle_a_lui)
	Rencontres.au_passage(rencontres.liste, trajet, quartier)
	add_child(rencontres)
	camera.fov = CHAMP
	camera.far = 95.0
	_avant = DEPART
	_vise = DEPART + Vector3(0, 0.25, -0.3)
	_filme(0.0)
	quartier.montre_l_herbe(camera.global_position)
	for s: String in ["nuit" if quartier.il_fait_nuit() else "dehors", "fontaine"]:
		var ou := "res://sons/%s.wav" % s
		var v := AudioStreamPlayer.new()
		v.volume_db = -60.0
		add_child(v)
		_sons.append(v)
		if ResourceLoader.exists(ou):
			v.stream = load(ou)
			v.play()


## Tout remettre comme dans la maison.
func _exit_tree() -> void:
	chat.guide = chat._choisit
	chat.lieux = Lieux.new()
	chat.plumeau = Vector3.INF
	chat.oublie()
	chat.automatique = true
	chat.allure.vif = 1.0
	_harnais.porte(false)
	_harnais.queue_free()
	camera.fov = 30.0
	camera.far = 14.0


# ---------------------------------------------------------------- ce que les autres demandent


func dit(mots: String, image := "", bruit := "message") -> void:
	salon.ui.bulle(mots, image)
	Bruits.joue(bruit)


func compte(quoi: String) -> void:
	bilan.rencontres.append(quoi)
	partie.affection = minf(partie.affection + 1.5, 100.0)
	chat.affection = partie.affection
	match quoi:
		"fontaine":
			partie.soif = 1.0
		"banc":
			partie.poil = minf(partie.poil + 0.10, 1.0)


## Le doigt le guide-t-il ?
func tenu() -> bool:
	return mode == TIENT


func pret() -> bool:
	return (
		mode in [SUIT, TIENT]
		and chat.allure.saut <= 0.0
		and chat.etat in ["marche", "debout", "campe", "assis"]
		and _t_mode > 0.8
		and _t > 3.0
	)


## Le même point, posé là où il peut aller.
func sur_terre(p: Vector3) -> Vector3:
	return chat.lieux.accessible(p)


## Il s'arrête pour quelque chose.
func fait(plan: Array[Dictionary], vue := 0.0, monte := 0.0) -> void:
	chat.oublie()
	chat._plan = plan
	chat.automatique = true
	chat.allure.queue_haute = 0.0
	interet = Vector3.INF
	_vue = vue
	_monte = monte
	_tire = 0.0
	_change(FAIT)


## Ramène-le à la maison par le plus court.
func rentre() -> void:
	trajet = Trajet.new().pour_rentrer(_ici())
	_i = 0
	dit("On rentre à la maison.", "maisonnette")


## De 0 à 1 : combien du chemin est fait.
func avance() -> float:
	return clampf(float(_i) / maxf(trajet.size() - 1.0, 1.0), 0.0, 1.0)


func reste_du_chemin() -> PackedVector2Array:
	return trajet.slice(_i)


# ---------------------------------------------------------------- à chaque image


func _process(delta: float) -> void:
	_t += delta
	_t_mode += delta
	_appui += delta
	bilan.temps += delta
	var pas := chat.position.distance_to(_avant)
	if pas < 0.5:
		bilan.metres += pas
	_avant = chat.position
	if trace.is_empty() or trace[-1].distance_to(_ici()) > 0.4:
		trace.append(_ici())
	_main_posee(delta)
	manche.maj(_ce_qu_il_montre(), delta)
	if manche.sait() and not partie.sait_guider:
		partie.sait_guider = true
		salon.sauve()
	chat.allure.vif = 1.7 if mode == TIENT or _lance > 0.0 else 1.0
	match mode:
		SUIT:
			_suit(delta)
		TIENT:
			_mene(delta)
		FAIT:
			if chat.allure.saut <= 0.0 and _geste == "laisse" and _appui > 0.12:
				_insiste(delta)
	if mode != FIN:
		rencontres.vit(delta)
	_filme(delta)
	if Engine.get_process_frames() % 8 == 0:
		quartier.montre_l_herbe(camera.global_position)
	_dt += delta
	_entend(delta)


## Ses os sont à leur place pour cette image : l'ombre et la laisse s'y posent, sans retard.
func _colle_a_lui() -> void:
	if not is_inside_tree() or _laisse == null:
		return
	quartier.eclaire(chat)
	_laisse.vit(_dt, _harnais.anneau(), _poignet(), chat)
	_dt = 0.0


func _ici() -> Vector2:
	return Vector2(chat.position.x, chat.position.z)


func _change(m: int) -> void:
	mode = m
	_t_mode = 0.0


## Ce qu'il faisait est fini : il reprend sa route.
func _apres() -> void:
	rencontres.finit(true)
	chat._plan = [{fais = "reste", dure = 0.0}]
	chat.automatique = false
	_vue = 0.0
	_t_pause = randf_range(6.0, 11.0)
	_change(TIENT if _geste == "laisse" else SUIT)


## Le met sur ses pattes. Vrai quand il peut partir.
func _debout() -> bool:
	var e := chat.etat
	if e == "marche":
		return true
	if chat.allure.saut > 0.0:
		return false
	if e == "saut":
		chat.etat = "debout"
		e = "debout"
	if e in Chat.PAR_COUCHE:
		chat.va("couche", 1.1)
		return false
	if e in Chat.COUCHEES and chat.allure.progres < 1.0:
		return false
	var fondu := 0.95
	if e in ["debout", "campe"]:
		fondu = 0.45
	elif e in Chat.COUCHEES:
		fondu = 1.25
	chat.va("marche", fondu)
	return true


## Il suit le trait de la carte, le nez au vent, un peu à gauche, un peu à droite.
func _suit(delta: float) -> void:
	if _lance > 0.0:
		_sur_sa_lancee(delta)
		return
	if not _debout():
		return
	var ici := _ici()
	var n := trajet.size()
	var pres := INF
	var ou := _i
	for k in range(_i, mini(_i + 24, n)):
		var d := ici.distance_to(trajet[k])
		if d < pres - 0.05:
			pres = d
			ou = k
	if pres < 2.0:
		_i = ou
	if _i >= n - 2 and ici.distance_to(trajet[-1]) < 0.7:
		_arrive()
		return
	var pts := PackedVector3Array()
	# trop loin du trait, ou un mur entre les deux : il fait le tour
	if pres > 1.4 or not chat.lieux.voit(ici, trajet[mini(_i + 1, n - 1)]):
		_t_route -= delta
		if _t_route > 0.0 and chat.allure.en_route():
			return
		_t_route = 0.7
		pts = chat.lieux.chemin(chat.position, _au_sol(trajet[mini(_i + 1, n - 1)]))
	else:
		for k in range(_i + 1, mini(_i + 7, n)):
			var sens := (trajet[k] - trajet[k - 1]).normalized()
			var ecart := 0.24 * sin(k * 0.41) + 0.12 * sin(k * 0.97 + 1.0)
			var p := trajet[k] + sens.orthogonal() * ecart
			if quartier.air(p) < 0.24:
				p = trajet[k]
			if (p - ici).dot(sens) > 0.12:
				pts.append(_au_sol(p))
		if pts.is_empty():
			pts.append(_au_sol(trajet[mini(_i + 2, n - 1)]))
	if not chat.allure.en_halte():
		chat.allure.suit(pts, FLANE)
	chat._flane(delta)
	# le plus souvent, il est content
	chat.allure.queue_haute = 0.9 if sin(_t * 0.13) > -0.25 else 0.25
	_t_pause -= delta
	if _t_pause < 0.0 and pret() and n - _i > 6:
		_t_pause = randf_range(9.0, 17.0)
		_petite_pause()


## Un chat s'arrête sans arrêt : une odeur, un bruit, ou juste pour voir.
func _petite_pause() -> void:
	var plan: Array[Dictionary] = []
	var tire := randf()
	if tire < 0.55:
		plan = [Envies.pose("renifle", 0.6, randf_range(1.8, 3.2))]
	elif tire < 0.8:
		plan = [Envies.pose("assis", 1.1, randf_range(2.2, 4.0))]
	else:
		plan = [Envies.pose("etire", 0.9, 1.4)]
	plan.append(Envies.pose("debout", 0.5, 0.2))
	fait(plan, 0.7)


# ---------------------------------------------------------------- la laisse dans ta main


## Il va du côté où tu glisses le doigt ; il s'arrête quand le doigt revient au milieu.
func _mene(delta: float) -> void:
	if _geste != "laisse":
		_change(SUIT)
		return
	var vite := manche.vite()
	if vite <= 0.0:
		chat.allure.stoppe()
		_bloque = 0.0
		return
	if not _debout():
		return
	_cap_main = _dans_le_monde(manche.pousse)
	if _va_par_la(_cap_main, vite):
		_bloque = minf(_bloque + delta, 0.0)
		return
	# un mur, une haie : il s'arrête et te regarde
	chat.allure.stoppe()
	_bloque += delta
	if _bloque > 0.8:
		_bloque = -2.5
		chat._regard_libre = Vector3.INF
		chat._t_regard = 2.0
		if randf() < 0.5:
			chat.miaule(true)


## Le doigt vient de se lever : il continue en ralentissant, puis lève la tête un instant.
func _sur_sa_lancee(delta: float) -> void:
	_lance -= delta
	if _lance > 0.0 and _debout() and _va_par_la(_cap_main, _lance_vite * minf(_lance + 0.5, 1.0)):
		return
	_lance = 0.0
	chat.allure.stoppe()
	chat.allure.halte(randf_range(0.5, 1.1), randf() < 0.5)
	_rejoint()


## Le point de son chemin où reprendre : le plus près, sans revenir sur ses pas.
func _rejoint() -> void:
	var ici := _ici()
	var note := INF
	var n := trajet.size()
	var ou := _i
	for k in range(_i, n - 1):
		var d := ici.distance_to(trajet[k]) + 0.02 * (k - _i)
		if d < note:
			note = d
			ou = k
	_i = ou
	_t_route = 0.0


## Avance dans cette direction, en glissant le long de ce qui gêne. Faux s'il n'y a pas de passage.
func _va_par_la(veut: float, vite: float) -> bool:
	var ici := _ici()
	var long := 0.32 + 0.38 * vite
	var sens := _longe(ici, Vector2(sin(veut), cos(veut)), long)
	var cap := _passage(atan2(sens.x, sens.y), minf(long, 0.8))
	if cap == INF:
		return false
	var a := ici + Vector2(sin(cap), cos(cap)) * long
	var suite := _longe(a, Vector2(sin(veut), cos(veut)), long)
	var b := a + suite * long
	if quartier.air(b) < 0.20:
		b = a + Vector2(sin(cap), cos(cap)) * long * 0.5
	# en frottant un mur presque de face, il avance moins vite
	var droit := maxf(cos(angle_difference(veut, cap)), 0.0)
	chat.allure.suit(PackedVector3Array([_au_sol(a), _au_sol(b)]), vite * lerpf(0.55, 1.0, droit))
	return true


## La direction voulue, moins ce qui l'enfoncerait dans un mur ou une haie.
func _longe(de: Vector2, sens: Vector2, long: float) -> Vector2:
	var d := sens
	for l: float in [0.5, 1.0]:
		var q := de + d * long * l
		var air := quartier.air(q)
		if air > 0.36:
			continue
		var n := Vector2(
			quartier.air(q + Vector2(0.08, 0)) - quartier.air(q - Vector2(0.08, 0)),
			quartier.air(q + Vector2(0, 0.08)) - quartier.air(q - Vector2(0, 0.08))
		)
		if n.length() < 0.01:
			continue
		n = n.normalized()
		var dedans := minf(d.dot(n), 0.0)
		var e := d - n * dedans * smoothstep(0.36, 0.22, air)
		if e.length() > 0.18:
			d = e.normalized()
	return d


## Ce que pousse le doigt (à droite, devant), vu de la caméra : la direction dans le monde.
func _dans_le_monde(pousse: Vector2) -> float:
	var b := camera.global_basis
	return atan2(-b.z.x, -b.z.z) - atan2(pousse.x, pousse.y)


## Le doigt posé sans glisser : la direction du point qu'il montre, vue de la caméra.
func _ce_qu_il_montre() -> Vector2:
	if _geste != "laisse":
		return Vector2.ZERO
	var ou := _sous_le_doigt()
	var v := Vector2(ou.x, ou.z) - _ici()
	var d := v.length()
	if d < 0.34:
		return Vector2.ZERO
	var b := camera.global_basis
	var a := angle_difference(atan2(v.x, v.y), atan2(-b.z.x, -b.z.z))
	return Vector2(sin(a), cos(a)) * lerpf(0.35, 1.0, smoothstep(0.4, 3.0, d))


## La direction libre la plus proche de celle que tu veux ; INF s'il n'y en a pas.
func _passage(cap: float, long: float) -> float:
	var ici := _ici()
	var serre := quartier.air(ici) < 0.19
	for a in ANGLES:
		var c := cap + a * (1.0 if _cote >= 0.0 else -1.0)
		var libre := true
		for l: float in [0.24, 0.46, 0.80]:
			if l > long + 0.05:
				break
			var q := ici + Vector2(sin(c), cos(c)) * l
			if quartier.air(q) < (0.13 if serre and l < 0.3 else 0.19):
				libre = false
				break
		if libre:
			if absf(a) > 0.1:  # il continue du même côté au lieu d'hésiter
				_cote = a * (1.0 if _cote >= 0.0 else -1.0)
			return c
	return INF


## Tu tires alors qu'il est occupé : il résiste un peu, puis il vient.
func _insiste(delta: float) -> void:
	if manche.pousse.length() < 0.4:
		return
	_tire += delta
	if _tire < (0.12 if rencontres.en_cours.is_empty() else 0.6):
		return
	if chat.position.distance_to(Rencontres.CARTON) < 0.4:  # d'abord, sortir du carton
		if chat._plan.size() > 1:
			var fin: Dictionary = chat._plan[-1]
			chat.oublie()
			chat._plan = [Envies.pose("debout", 0.8, 0.0), fin]
		return
	rencontres.finit(false)
	chat.oublie()
	chat.automatique = false
	_vue = 0.0
	_change(TIENT)


## Le point du sol que montre ton doigt.
func _sous_le_doigt() -> Vector3:
	var o := camera.project_ray_origin(_doigt)
	var d := camera.project_ray_normal(_doigt)
	var plat := Vector3(d.x, 0, d.z)
	var loin := 9.0
	if d.y < -0.02:
		loin = minf(-o.y / d.y * plat.length(), 9.0)
	return Vector3(o.x, 0, o.z) + plat.normalized() * loin


## L'autre bout de la laisse : dans ta main, juste sous l'image. Elle suit un peu ton doigt.
func _poignet() -> Vector3:
	var b := camera.global_basis
	var p := manche.pousse.limit_length(1.2)
	var cote := 0.14 + 0.09 * p.x
	return camera.global_position - b.y * (0.23 - 0.03 * p.y) + b.x * cote - b.z * 0.24


func geste(e: InputEvent) -> void:
	var ui: Interface = salon.ui
	if e is InputEventScreenTouch:
		if e.pressed:
			if not ui.dans_piece(e.position) or mode == FIN:
				return
			_doigts[e.index] = ui.vers_piece(e.position)
			if _doigts.size() == 1:
				_debut(_doigts[e.index])
			else:
				_geste = "zoom"
				_lache()
		elif _doigts.has(e.index):
			_doigts.erase(e.index)
			if _doigts.is_empty():
				_leve(ui.vers_piece(e.position))
	elif e is InputEventScreenDrag and _doigts.has(e.index):
		var p := ui.vers_piece(e.position)
		if _geste == "zoom" and _doigts.size() >= 2:
			var k: Array = _doigts.keys()
			var avant: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_doigts[e.index] = p
			var apres: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_zoom = clampf(_zoom * avant / maxf(apres, 1.0), 0.55, 1.7)
			return
		_doigts[e.index] = p
		_doigt = p
		manche.glisse(p)
		_ecart = maxf(_ecart, p.distance_to(_depart))
		_vif = lerpf(_vif, e.velocity.y, 0.4)


## Plus aucun doigt ne le mène : il finit son élan, puis il reprend son chemin.
func _lache() -> void:
	manche.finit()
	if mode != TIENT:
		return
	_change(SUIT)
	_lance_vite = maxf(chat.allure.vitesse, 0.45)
	_lance = 0.5 if chat.allure.vitesse > 0.2 else 0.0
	if _lance <= 0.0:
		chat.allure.stoppe()
		_rejoint()


## Un appel, un autre jeu : les doigts posés ne comptent plus.
func oublie_les_doigts() -> void:
	_doigts.clear()
	_geste = ""
	salon.ui.outils.montre_main("", Vector2.ZERO)
	_lache()


func _debut(p: Vector2) -> void:
	_doigt = p
	_appui = 0.0
	_depart = p
	_ecart = 0.0
	_vif = 0.0
	_tire = 0.0
	_dernier = Vector3.INF
	_parti_de_lui = 0.0
	if chat.touche(camera.project_ray_origin(p), camera.project_ray_normal(p)):
		_geste = "caresse"
		manche.prepare(p)
	else:
		_geste = "laisse"
		_lance = 0.0
		manche.commence(p)
		if mode == SUIT:
			_change(TIENT)


func _leve(p: Vector2) -> void:
	var g := _geste
	_geste = ""
	salon.ui.outils.montre_main("", p)
	manche.finit()
	if g != "laisse" or mode == FIN:
		return
	if _appui < 0.30 and _ecart < Porter.TENU * 1.5:
		_envoie()
	elif _appui < 0.35 and _vif > 900.0:
		_rappelle()
	else:
		_lache()


## Un petit coup de doigt sur le sol : il y va, et s'y arrête un instant.
func _envoie() -> void:
	if mode == FAIT and not rencontres.en_cours.is_empty():
		return
	var ou := sur_terre(_sous_le_doigt())
	var loin := ou.distance_to(chat.position)
	if loin < 0.35 or loin > 7.0:
		_change(SUIT)
		return
	var plan: Array[Dictionary] = [{fais = "va", vers = ou, allure = 0.9 if loin > 1.5 else 0.62}]
	plan.append(Envies.pose("debout", 0.5, 1.2))
	fait(plan)


## Un petit coup sec de la laisse vers toi : il lève la tête et te regarde.
func _rappelle() -> void:
	rencontres.finit(false)
	chat.plumeau = Vector3.INF
	chat._regard_libre = Vector3.INF
	chat._t_regard = 3.0
	if chat._t_voix < 40.0:
		chat.miaule(randf() < 0.5)
	fait([Envies.pose("debout", 0.5, 1.8)], PI * 0.8)


## Le doigt posé sur lui part d'un coup à côté : on voulait le guider. S'il revient, on le caresse.
func _de_lui_a_la_laisse(delta: float) -> void:
	if _geste == "" or mode == FIN or (_geste == "laisse" and _parti_de_lui <= 0.0):
		return
	var o := camera.project_ray_origin(_doigt)
	var dessus := not chat.touche(o, camera.project_ray_normal(_doigt)).is_empty()
	if _geste == "caresse" and not dessus and _appui < 0.7 and manche.a_glisse():
		_parti_de_lui += delta
		if _parti_de_lui > 0.08:
			_geste = "laisse"
			_lance = 0.0
			manche.reprend()
			if rencontres.en_cours.is_empty():
				chat.oublie()
				chat.automatique = false
				_vue = 0.0
				_change(TIENT)
	elif _geste == "laisse":
		_parti_de_lui += delta
		if _parti_de_lui > 0.6:
			_parti_de_lui = 0.0
		elif dessus:
			_parti_de_lui = 0.0
			manche.finit()
			_geste = "caresse"
	else:
		_parti_de_lui = 0.0


## Ce que fait la main posée sur l'écran : elle caresse, ou elle tient la laisse.
func _main_posee(delta: float) -> void:
	_de_lui_a_la_laisse(delta)
	if _geste != "caresse":
		chat.relache(delta)
		salon.ui.outils.montre_main("", _doigt)
		return
	salon.ui.outils.montre_main("main", _doigt)
	if not _prevenu and _appui > 1.1 and _ecart < Porter.TENU * 1.5:
		_prevenu = true
		salon.ui.bulle("Dehors, il préfère marcher. À la maison, tu pourras le porter.", "main")
	var o := camera.project_ray_origin(_doigt)
	var d := camera.project_ray_normal(_doigt)
	var t := chat.touche(o, d)
	if t.is_empty():
		_dernier = Vector3.INF
		chat.relache(delta)
		return
	if mode in [SUIT, TIENT] and _appui > 0.15:
		chat.allure.stoppe()
		fait([{fais = "reste", dure = 1.5}], 0.9)
	var m: Vector3 = Vector3.ZERO if _dernier == Vector3.INF else t.point - _dernier
	_dernier = t.point
	chat.caresse(t.zone, t.point, m, delta)
	salon.bruitages.frotte("caresse", m.length() / maxf(delta, 0.004))
	partie.temps_cajole += delta
	_t_vibre -= delta
	if chat.plaisir > 0.18 and _t_vibre < 0.0 and partie.vibrations:
		_t_vibre = 0.12
		Input.vibrate_handheld(26, 0.10 + 0.22 * chat.plaisir)


func _au_sol(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)


func _arrive() -> void:
	if fini:
		return
	fini = true
	_change(FIN)
	chat.allure.stoppe()
	chat.va("assis", 1.2)
	salon.revient_de_balade()


# ---------------------------------------------------------------- la caméra


## Elle marche derrière lui, à ta place. Quand il s'arrête, elle le contourne pour voir sa tête.
func _filme(delta: float) -> void:
	var a := chat.allure
	var couche := chat.etat in Chat.COUCHEES
	var but := chat.position.lerp((chat.visage() + chat.croupe()) * 0.5, 0.7)
	but.y = 0.17 if couche else 0.30
	but += chat.global_basis.z * (0.22 + 0.42 * minf(a.vitesse, 1.3)) * float(_vue == 0.0)
	var occupe := mode == FAIT or mode == FIN
	if not occupe:
		interet = Vector3.INF
	var loin_de_lui := 0.0
	if interet != Vector3.INF:
		_la = interet if _vers < 0.02 else _la.lerp(interet, 1.0 - exp(-delta * 3.0))
	_vers = move_toward(_vers, float(interet != Vector3.INF), delta * 0.9)
	if _vers > 0.0:
		var ecart_la := (_la - but).limit_length(1.5)
		loin_de_lui = ecart_la.length() * smoothstep(0.0, 1.0, _vers)
		but += ecart_la * 0.42 * smoothstep(0.0, 1.0, _vers)
	var voulu := chat.rotation.y + (_vue * (1.0 if _cote_libre() else -1.0) if occupe else 0.0)
	var ecart := angle_difference(_cap_vue, voulu)
	var mou := 0.55 * smoothstep(0.05, 0.5, a.vitesse) * (1.0 + 0.5 * minf(a.vitesse, 2.0))
	if mode == TIENT or _lance > 0.0:  # tout doux ; s'il vient vers toi, elle recule sans tourner
		var e := absf(ecart)
		mou = 0.85 * smoothstep(0.0, 1.0, e) * (1.0 - smoothstep(1.9, 2.8, e)) / maxf(e, 0.05)
		mou *= smoothstep(0.05, 0.6, a.vitesse)
	elif occupe:
		mou = 0.42 if _vue != 0.0 else 0.0
	if delta <= 0.0:
		_cap_vue = voulu
		_vise = but
	else:
		_vit_cap = lerpf(_vit_cap, clampf(ecart * mou, -1.1, 1.1), 1.0 - exp(-delta * 3.0))
		_cap_vue = wrapf(_cap_vue + _vit_cap * delta, -PI, PI)
		var w := 2.0 / 0.32
		var e := exp(-w * delta)
		var reste := _vise - but
		var elan := (_vit_vise + reste * w) * delta
		_vit_vise = (_vit_vise - elan * w) * e
		_vise = but + (reste + elan) * e
	var veut := RECUL * _zoom + 0.35 * smoothstep(0.7, 1.6, a.vitesse)
	if occupe and _vue != 0.0:
		veut *= 0.84
	veut += 0.45 * loin_de_lui
	var haut := lerpf(0.25, 0.36, smoothstep(0.7, 1.4, _zoom)) + (_monte - 0.05 if occupe else 0.0)
	var cote := _meilleur_cote(veut)
	_detour = cote if delta <= 0.0 else lerpf(_detour, cote, 1.0 - exp(-delta * 2.2))
	var arriere := _derriere(_cap_vue + _detour)
	var libre := _degage(arriere, veut)
	var vite := 7.0 if libre < _loin else 1.1
	_loin = libre if delta <= 0.0 else lerpf(_loin, libre, 1.0 - exp(-delta * vite))
	# serrée contre un mur, elle monte pour mieux voir
	var court := 1.0 - smoothstep(0.8, 1.9, _loin)
	var leve := haut + 0.40 * court
	var oeil := _vise + arriere * _loin * cos(leve) + Vector3(0, _loin * sin(leve), 0)
	oeil.y = maxf(oeil.y, 0.22) + 0.10 * court
	camera.look_at_from_position(oeil, _vise + Vector3(0, 0.14 * (1.0 - court), 0))


static func _derriere(cap: float) -> Vector3:
	return Vector3(-sin(cap), 0, -cos(cap))


## De combien tourner autour de lui pour garder assez de recul ; le moins possible.
func _meilleur_cote(veut: float) -> float:
	var mieux := 0.0
	var note := -INF
	for i: int in [0, -1, 1, -2, 2, -3, 3, -4, 4, -5, 5]:
		var d := i * 0.25
		var perd := 0.55 * absf(d) + 0.22 * absf(d - _detour)
		if veut - perd <= note:  # même sans rien derrière, ce ne serait pas mieux
			continue
		var n := _degage(_derriere(_cap_vue + d), veut) - perd
		if n > note:
			note = n
			mieux = d
	return mieux


## Jusqu'où reculer sans entrer dans une maison, un mur ou une haie.
func _degage(arriere: Vector3, veut: float) -> float:
	var l := 0.35
	while l < veut:
		var p := _vise + arriere * l
		var d := quartier.vue(Vector2(p.x, p.z))
		if d < 0.20:
			return maxf(l - 0.12, 0.55)
		l += maxf(0.10, floorf((d - 0.20) * 10.0) * 0.10)  # aussi loin que rien ne peut gêner
	return veut


## De quel côté y a-t-il la place de le contourner ?
func _cote_libre() -> bool:
	var c := chat.rotation.y
	var gauche := c + _vue
	var droite := c - _vue
	var a := _degage(_derriere(gauche), RECUL)
	var b := _degage(_derriere(droite), RECUL)
	if absf(a - b) > 0.4:
		return a > b
	return absf(angle_difference(_cap_vue, gauche)) < absf(angle_difference(_cap_vue, droite))


func _entend(delta: float) -> void:
	if _sons.size() < 2:
		return
	var k := 1.0 - exp(-delta * 1.5)
	_sons[0].volume_db = lerpf(_sons[0].volume_db, -17.0, k)
	var d := camera.global_position.distance_to(
		Vector3(Quartier.FONTAINE.x, 0.8, Quartier.FONTAINE.y)
	)
	var fort := linear_to_db(clampf(1.6 / maxf(d, 1.0) - 0.10, 0.0005, 0.7)) - 6.0
	_sons[1].volume_db = lerpf(_sons[1].volume_db, fort, k)
