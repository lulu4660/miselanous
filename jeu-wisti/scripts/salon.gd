extends Node3D
## La pièce de Wisti et de Bibou : décor, lumière, caméra et gestes du joueur.

signal installe  ## tout est en place : l'intro peut s'ouvrir

const ABSENCE := 300.0  ## au bout de 5 minutes sans toi, il vient te retrouver, tout content
## Il dort et tu ne touches à rien depuis ce temps (s) : une image sur deux suffit.
const SIESTE := 120.0
const CADENCE := 60  ## images par seconde

## D'où l'on regarde : toute la pièce à la maison, plus près avec lui, et son visage.
const LOIN := 2.75
const AVEC := 1.72
const VISAGE := 0.62

var chat: Chat  ## celui dont on s'occupe
var duo: Duo  ## eux deux
var piece: Piece
var camera: Camera3D
var partie := Partie.new()
var ui: Interface
var objets: Objets
var bruitages: Bruitages
var ciel: Ciel  ## le temps qu'il fait dehors
var effets: Effets
var betises: Betises
var carton: Carton
var gobelet: Gobelet
var farces: Farces
var finesse := Finesse.new(self)
var refuge: Refuge  ## le tout début : on y choisit ses deux chats
var maison: Maisonnee  ## les pièces, les meubles, et le mode « Aménager »
var vie: Vie
var promenade: Promenade  ## quand on est dehors, tous les deux
var pres_de_lui := false  ## son portrait est touché : la vue est tout près

var _lacet := 0.0
var _tangage := 0.16
var _lacet_voulu := 0.0
var _tangage_voulu := 0.16
var _elan := Vector2.ZERO  ## la vue continue un peu sur sa lancée quand le doigt se lève
var _recul := LOIN
var _bond := 0.0  ## 1 pendant un saut
var _recul_voulu := LOIN
var _vise := Vector3(0, 0.24, 0)
var _doigts := {}
var _index := -1  ## celui qui fait le geste ; un autre peut traîner au bord de l'écran
var _mode := ""
var _ecran := Vector2.ZERO
var _dernier_point := Vector3.INF
var _t_vibre := 0.0
var _calme := 0.0  ## depuis quand tu ne touches à rien
var _sieste := false
var _appui := 0.0  ## depuis quand le doigt est posé
var _patients := {}  ## les doigts posés trop tôt, qui attendent que l'image soit prête
var _depart := Vector2.ZERO  ## où il s'est posé, sur l'écran
var _ecart := 0.0  ## le plus loin qu'il s'en soit éloigné
var _doigt := Vector2.ZERO  ## où il est sur l'écran
var _ancre := Vector2.ZERO  ## là où il s'est arrêté
var _immobile := 0.0  ## et depuis combien de temps
var _sur_lui := false  ## il s'est posé sur Wisti
var _t_vue := 99.0  ## temps depuis que tu as tourné la vue toi-même
## La caméra contourne ce qui cache Wisti : de combien elle tourne, monte et s'approche.
var _detour := Vector3.ZERO
var _detour_voulu := Vector3.ZERO
var _t_detour := 0
var _vit_vise := Vector3.ZERO
var _vit_large := Vector3.ZERO
var _large := 0.0  ## elle prend un peu de recul quand il se déplace
var _endroit := ""
var _parti := 0.0  ## quand tu es sorti du jeu


func _ready() -> void:
	_regle_cadence()
	var connu := partie.charge()
	if Intro.vrai(self):
		Heure.choix = partie.heure
	elif Heure.choix == "" and Heure.forcee < 0.0:
		Heure.choix = "or"  # les essais voient toujours la même lumière
	piece = Piece.new()
	await _souffle()
	add_child(piece)
	await _souffle()
	if Refuge.debute(self, connu):
		refuge = Refuge.new(self)
	piece.habite(Refuge.plan() if refuge else partie.foyer.ici())
	await _souffle()
	chat = Chat.new()
	chat.rotation.y = 0.35
	add_child(chat)
	await _souffle()
	duo = Duo.new(self)
	duo.installe(partie.qui)
	piece.lumiere_changee.connect(_il_reflete)
	_il_reflete()
	for i in duo.chats.size():
		var c := duo.chats[i]
		c.vivant.modification_processed.connect(_colle_a_lui.bind(c, i))
	maison = Maisonnee.new(self)
	add_child(maison)
	vie = Vie.new(self)
	vie.commence(connu)
	add_child(vie)
	await _souffle()
	ui = Interface.new(self, partie)
	add_child(ui)
	await _souffle()
	camera = Objectif.new(func() -> bool: return maison.en_main() != null)
	camera.fov = 30.0
	camera.near = 0.05
	maison.regarde_au_loin.call_deferred()
	ui.vue.add_child(camera)
	for c in duo.chats:
		c.camera = camera
		c.affection = partie.besoins[c.qui].affection
		c.content.connect(func(p: Vector3) -> void: effets.brille(p + camera.global_basis.z * 0.05))
	objets = Objets.new(chat, partie, camera)
	add_child(objets)
	bruitages = Bruitages.new(self)
	add_child(bruitages)
	add_child(Musique.new(self))
	ciel = Ciel.new(self)
	add_child(ciel)
	effets = Effets.new()
	add_child(effets)
	betises = Betises.new(self)
	add_child(betises)
	carton = Carton.new(self)
	add_child(carton)
	if partie.carton:
		carton.deja_la()
	gobelet = Gobelet.new(chat)
	add_child(gobelet)
	gobelet.tombe.connect(betises.note.bind("gobelet"))
	for c in duo.chats:
		c.farce = gobelet.pousse
	farces = Farces.new(self)
	add_child(farces)
	farces.raconte.connect(betises.note)
	applique()
	maison.allees.commence(partie.dehors)
	finesse.retient(partie.nettete, partie.reglee)
	await _souffle()
	var parti := _absence(partie.vu)
	if refuge:
		add_child(refuge)
		refuge.installe()
		refuge.filme(0.0)
		ui.ouvre_le_titre(_commence.bind(connu, parti))
	elif Intro.vrai(self):  # le vrai jeu, pas un essai
		ouvre(parti, connu)
	else:
		if parti:
			chat.retrouve(true)
		duo.commence()
		_place_camera(1.0)
		_bonjour(connu)
	RenderingServer.viewport_set_measure_render_time(ui.vue.get_viewport_rid(), true)
	regle_qualite(finesse.niveau)
	Reserve.oublie()
	installe.emit()


## Derrière l'intro, on s'installe morceau par morceau ; ailleurs, tout d'un coup.
func _souffle() -> void:
	if is_instance_valid(Intro.ici):
		await Intro.ici.souffle()


## Le titre : il est là, au soleil. On touche ; s'il t'attendait depuis un moment, il vient à toi.
func ouvre(parti: bool, connu: bool) -> void:
	chat.oublie()
	chat.automatique = false
	chat.etat = "assis"
	chat.place(Lieux.au_chaud, 0.30)
	chat._regard_libre = Vector3.INF
	chat._t_regard = 8.0  # d'abord, c'est toi qu'il regarde
	duo.pose_pour_le_titre(chat.position, chat.rotation.y)
	_place_camera(1.0)
	ui.ouvre_le_titre(_commence.bind(connu, parti))


## Le titre est passé, ou l'on arrive du refuge : à toi de jouer.
func _commence(connu: bool, parti := false) -> void:
	finesse.recommence()
	chat.automatique = true
	chat.oublie()
	chat._attendu = parti
	duo.commence()
	_bonjour(connu)


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_GO_BACK_REQUEST:  # la touche « retour » du téléphone
		if not ui.recule():
			sauve()
			get_tree().quit()
	elif quoi in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		_parti = Time.get_unix_time_from_system()
		_oublie_les_doigts()
		sauve()
		if vie and refuge == null:
			vie.au_revoir()
	elif quoi == NOTIFICATION_APPLICATION_RESUMED:
		finesse.recommence()
		if ciel:
			ciel.reveille()
		if _parti > 0.0 and chat and refuge == null:
			vie.reprend(_parti)
			if promenade == null and maison.en_main() == null:
				if _absence(_parti):
					chat.retrouve()
				if ui.ouverture == null:
					_bonjour(true)
		_parti = 0.0


## Tu n'es pas venu depuis un moment (ou jamais ; ou l'horloge a changé).
static func _absence(depuis: float) -> bool:
	return absf(Time.get_unix_time_from_system() - depuis) > ABSENCE


func sauve() -> void:
	if chat == null or refuge:  # tant qu'on n'a pas choisi, rien n'est commencé
		return
	_note_l_amitie()
	partie.dehors = maison.allees.dehors
	maison.avant_de_garder()
	if promenade:
		partie.nettete_dehors = finesse.niveau
	else:
		partie.nettete = finesse.niveau
		partie.reglee = partie.reglee or finesse.sure()
	partie.sauve()


func _note_l_amitie() -> void:
	for c in duo.chats:
		partie.besoins[c.qui].affection = c.affection


## Le son et les vibrations, comme tu les as réglés.
func applique() -> void:
	AudioServer.set_bus_mute(0, not partie.son)
	ui.compte_les_images(partie.compteur)
	if chat:
		sauve()


## On range cette partie et on en ouvre une autre : tout repart comme à l'ouverture du jeu.
func change_de_partie(ouvre_l_autre: Callable) -> void:
	sauve()
	if not ouvre_l_autre.call():
		ui.message("Je n'ai pas réussi à l'écrire.\nRien n'a changé, ta partie est là.")
		return
	partie.fermee = true
	Parties.oublie()
	if get_tree().current_scene == self and Partie.lit(Partie.CHEMIN) == null:
		get_tree().change_scene_to_file("res://intro.tscn")  # une neuve commence par le chemin
	else:
		get_tree().reload_current_scene()


## Le premier mot du jour.
func _bonjour(connu: bool) -> void:
	var eux := "Wisti et Bibou" if duo.deux() else "Wisti"
	if duo.deux() and connu and not partie.sait.has("bibou"):  # il vient d'arriver
		ui.message("Voici Bibou ! Il vient vivre avec Wisti.\nTouche-le pour t'occuper de lui.")
	if not partie.sait.has("maison"):
		maison.bienvenue(connu)
		Luciano.se_presente(ui, not connu)
		ui.luciano(Conseils.bienvenue(connu, eux), "explique")
		Luciano.reste_dans_le_coin(ui)
		if not connu:
			partie.nouveau_jour()  # le premier : demain, ils auront un jour de plus
	elif partie.nouveau_jour():
		maison.nouveau_jour(eux)
		duo.prend_un_jour()
		Luciano.passe_te_voir(ui, partie.dernier_jour)
	if connu and not partie.sait.has("jardin"):
		maison.montre_le_jardin()
	partie.sait["jardin"] = true
	if connu and not partie.sait.has("coin"):
		maison.litiere.montre_le_coin()
	partie.sait["coin"] = true
	if connu and partie.sait.has("maison") and not partie.sait.has("luciano"):
		Luciano.se_presente(ui, false)
		Luciano.reste_dans_le_coin(ui)
	partie.sait["luciano"] = true
	partie.sait["bibou"] = partie.sait.has("bibou") or duo.deux()
	vie.raconte()
	if connu and partie.grandi < 0 and duo.deux() and not partie.sait.has("refuge"):
		Refuge.propose(self)
	sauve()


# ---------------------------------------------------------------- les affaires


## On sort un objet : on va le lui montrer.
func sort_objet(nom: String) -> void:
	if nom == "carton":  # un meuble : on le pose, ou on l'enlève
		carton.bascule()
		ui.avec_wisti()
		return
	objets.range_tout()
	objets.lie(chat)
	objets.sort(nom)
	ui.outils.montre_objet(nom)
	ui.guide.objet(nom)
	if not ui.avec:
		ui.avec_wisti()


func range_objet() -> void:
	objets.range_tout()
	ui.outils.montre_objet("")


## Tu viens le voir : il lève la tête, et vient à ta rencontre.
func appelle_toi() -> void:
	gros_plan(false)
	if chat._attendu or chat.allure.saut > 0.0 or objets.sorti != "" or chat.cascade.actif():
		return
	if chat.etage == Lieux.CARTON:  # il est très bien là
		return
	var tout_pres := chat.position.distance_to(Lieux.centre()) < 0.45
	if chat.etage == Lieux.SOL and (tout_pres or chat.etat in Chat.DORMEUSES):
		return
	chat.va_vers("toi", 0.95)


func gros_plan(oui: bool) -> void:
	pres_de_lui = oui
	_recul_voulu = VISAGE if oui else (AVEC if ui.avec else LOIN)
	_t_vue = 9.0


# ---------------------------------------------------------------- la balade


## On sort tous les deux : le rideau se ferme sur la pièce, et se rouvre dans le quartier.
func part_en_balade(chemin: PackedVector2Array, prevues: Array[Dictionary]) -> void:
	range_objet()
	farces.range_tout()
	ui.rideau.change("On y va, %s ?" % Duo.nom, Quartier.pret, _sort.bind(chemin, prevues))


func _sort(chemin: PackedVector2Array, prevues: Array[Dictionary]) -> void:
	maison.balou.efface()
	partie.nettete = finesse.niveau
	partie.reglee = partie.reglee or finesse.sure()
	sauve()
	_oublie_les_doigts()
	gros_plan(false)
	piece.allume(true)
	piece.visible = false
	piece.process_mode = Node.PROCESS_MODE_DISABLED
	duo.garde_la_maison(true)
	promenade = Promenade.new(self, chemin, prevues)
	add_child(promenade)
	Quartier.oublie()
	finesse.change(partie.nettete_dehors, partie.reglee_dehors)
	ui.en_balade(true)


## La porte est là : on rentre, et on regarde ce qu'il a trouvé.
func revient_de_balade() -> void:
	ui.rideau.change("Nous revoilà !", Callable(), _rentre)


func _rentre() -> void:
	var p := promenade
	promenade = null
	remove_child(p)
	p.queue_free()
	partie.nettete_dehors = finesse.niveau
	partie.reglee_dehors = true
	partie.balades += 1
	_oublie_les_doigts()
	piece.visible = true
	piece.process_mode = Node.PROCESS_MODE_INHERIT
	piece.reprend()
	maison.regarde_au_loin()
	chat.va("debout")
	chat.place(Lieux.centre(), 0.45)
	chat.energie = 0.35
	duo.garde_la_maison(false)
	finesse.change(partie.nettete, partie.reglee)
	_place_camera(1.0)
	ui.en_balade(false)
	ui.va(PageCarnet.new.bind(ui, p.bilan, p.trace))
	Bruits.joue("gagne")
	sauve()


func _oublie_les_doigts() -> void:
	_patients.clear()
	chat.main_dessus = false
	chat.porter.pose()
	_doigts.clear()
	_mode = ""
	_elan = Vector2.ZERO
	if promenade:
		promenade.oublie_les_doigts()


## Dehors et dedans n'en demandent pas autant au téléphone : chacun garde son réglage.
# ---------------------------------------------------------------- gestes


func _input(e: InputEvent) -> void:
	_calme = 0.0
	if _sieste:
		_regle_cadence()
	if e is InputEventScreenTouch:
		if not e.pressed:
			_patients.erase(e.index)
		elif promenade == null and ui.pris():
			var vise := not ui.rideau.ferme and _vise_lui(ui.vers_piece(e.position))
			_patients[e.index] = {ou = e.position, lui = vise}
	elif e is InputEventScreenDrag and _patients.has(e.index):
		_patients[e.index].ou = e.position


## Pendant que le titre se range, l'objectif est décalé : on compare sur l'écran, à son corps.
func _vise_lui(p: Vector2) -> bool:
	var a := camera.unproject_position(chat.visage())
	var b := camera.unproject_position(chat.croupe())
	var bas := camera.unproject_position(chat.position)
	var large := maxf(a.distance_to(b), a.distance_to(bas)) * 0.45 + Porter.LARGE
	for bout: Vector2 in [b, bas]:
		if Geometry2D.get_closest_point_to_segment(p, a, bout).distance_to(p) < large:
			return true
	return false


## Le doigt s'est posé pendant que l'image se rangeait, et il est toujours là : il compte aussi.
func _reprend_le_patient() -> void:
	if _patients.is_empty() or ui.pris():
		return
	var i: int = _patients.keys()[0]
	var ou: Vector2 = _patients[i].ou
	var lui: bool = _patients[i].lui
	_patients.clear()
	if (
		_mode != ""
		or not _doigts.is_empty()
		or promenade
		or maison.en_main()
		or not (lui or ui.dans_piece(ou))
	):
		return
	_index = i
	_doigt = ou
	_doigts[i] = ui.vers_piece(ou)
	_debut(_doigts[i])
	_appui = 0.7  # ce n'est plus un petit coup
	_sur_lui = _sur_lui or lui  # l'image a glissé sous le doigt, mais c'est lui qu'il visait


func _unhandled_input(e: InputEvent) -> void:
	if promenade or maison.en_main():
		(promenade if promenade else maison.en_main()).geste(e)
		return
	if e is InputEventScreenTouch:
		var p := ui.vers_piece(e.position)
		if e.pressed and _doigts.has(e.index):  # le téléphone n'a pas dit que ce doigt était parti
			_oublie_les_doigts()
		if _mode == "porte":  # une seule main suffit à le porter
			if not e.pressed and _doigts.erase(e.index) and e.index == _index:
				_leve(p)
			return
		if e.pressed:
			if not ui.dans_piece(e.position):
				return
			var seul := _doigts.is_empty() or _une_paume(p)
			if not seul and _mode != "zoom" and _au_bord(p):
				return
			_doigts[e.index] = p
			if seul:
				_index = e.index
				_doigt = e.position
				_debut(p)
			else:
				objets.lache()
				_mode = "zoom"
		else:
			var geste_fini: bool = e.index == _index and _mode != "zoom"
			_doigts.erase(e.index)
			if geste_fini or _doigts.is_empty():
				_leve(p)
			elif _mode == "zoom" and _doigts.size() == 1:
				_reprend()
	elif e is InputEventScreenDrag and _doigts.has(e.index):
		if _mode == "zoom" and _doigts.size() >= 2:
			var k: Array = _doigts.keys()
			var avant: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_doigts[e.index] = ui.vers_piece(e.position)
			var apres: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_zoome(avant / maxf(apres, 1.0))
			return
		_doigts[e.index] = ui.vers_piece(e.position)
		if e.index != _index:
			return
		_ecran = ui.vers_piece(e.position)
		_doigt = e.position
		_ecart = maxf(_ecart, _depart.distance_to(_doigt))
		if _mode == "tourne":
			_t_vue = 0.0
			var geste := Vector2(-e.relative.x * 0.0032, e.relative.y * 0.0022)
			_tourne_vue(geste)
			_elan = _elan.lerp(geste * 60.0, 0.35)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoome(0.93)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoome(1.07)


func _zoome(k: float) -> void:
	_recul_voulu = clampf(_recul_voulu * k, VISAGE, 2.9)


## Le doigt se lève. Un petit coup : on vient le voir, ou, avec lui, on l'appelle.
func _leve(p: Vector2) -> void:
	var bref := 0.35 if ui.avec else Porter.DELAI + 0.2
	if _mode == "tourne" and _appui < bref and _ecart < Porter.TENU * 1.5:
		if ui.avec:
			_appelle(p)
		elif not (
			vie.surprises.touche(p) or farces.touche_une_lampe(p) or maison.sorties.touche(p)
		):
			ui.avec_wisti()
	elif _mode == "objet":
		objets.lache()
	elif _mode == "porte":
		chat.porter.pose()
	if _mode == "porte":
		effets.marque.hide()
	_mode = ""
	_dernier_point = Vector3.INF


func _tourne_vue(geste: Vector2) -> void:
	_lacet_voulu += geste.x
	_tangage_voulu = clampf(_tangage_voulu + geste.y, minf(0.03, _tangage_voulu), 0.85)


func _debut(p: Vector2) -> void:
	_ecran = p
	_appui = 0.0
	_depart = _doigt
	_ecart = 0.0
	_ancre = _doigt
	_immobile = 0.0
	_elan = Vector2.ZERO
	_dernier_point = Vector3.INF
	if chat.ralenti.actif:  # on touche : le film s'arrête
		chat.ralenti.arrete()
		return
	if objets.sorti not in ["plumeau", "reflet"]:  # ceux-là, on les tient déjà
		_change_de_chat(p)
	_sur_lui = _est_sur_lui(p)
	if ui.avec and chat.porter.rattrape() and _est_sur_lui(p, Porter.LARGE):
		_le_prend()  # il tombait : tu le rattrapes
		betises.note("rattrape")
		return
	if not ui.avec:
		_mode = "tourne"
	elif objets.prend(camera.project_ray_origin(p), camera.project_ray_normal(p)):
		_mode = "objet"
	elif _sur_lui:
		_mode = "caresse"
	else:
		_mode = "tourne"


## Le doigt se pose sur l'autre chat : on s'occupe de lui.
func _change_de_chat(p: Vector2) -> void:
	var o := camera.project_ray_origin(p)
	var d := camera.project_ray_normal(p)
	if not objets.sous_le_doigt(o, d) and duo.vise(o, d):
		occupe_toi_de(duo.autre())


func occupe_toi_de(c: Chat) -> void:
	duo.prend(c)
	_t_vue = maxf(_t_vue, 3.0)
	_endroit = chat.endroit


## De deux doigts, il n'en reste qu'un : il reprend la main, sans compter comme un petit coup.
func _reprend() -> void:
	_index = _doigts.keys()[0]
	_doigt = ui.depuis_piece(_doigts[_index])
	_debut(_doigts[_index])
	_appui = 1.0
	_ecart = Porter.CARESSE * 1.1


func _au_bord(p: Vector2) -> bool:
	return minf(p.x, ui.cadre.size.x - p.x) < Porter.BORD


## Un doigt est large : posé juste à côté de lui, il le touche aussi.
func _est_sur_lui(p: Vector2, large := Porter.TENU) -> bool:
	for i in 9 if chat.visible else 0:
		var q := p if i == 0 else p + Vector2.from_angle(i * PI * 0.25) * large
		if chat.touche(camera.project_ray_origin(q), camera.project_ray_normal(q)):
			return true
	return false


## Un doigt ou une paume traîne déjà sur l'écran sans rien faire, et p se pose sur Wisti :
## c'est le nouveau doigt qui compte, pas les deux ensemble.
func _une_paume(p: Vector2) -> bool:
	if _mode == "":
		return true
	return _mode == "tourne" and _appui > 0.35 and _ecart < Porter.TENU and _est_sur_lui(p)


func _appelle(p: Vector2) -> void:
	if gobelet.par_terre():
		var la := camera.unproject_position(gobelet.ou())
		if la.distance_to(p) < 70.0 and not camera.is_position_behind(gobelet.ou()):
			gobelet.ramasse()
			return
	var b := maison.balou
	if b.touche(p) or farces.touche(p) or maison.sorties.touche(p) or b.appelle(p):
		return
	var ou := Lieux.touche(camera.project_ray_origin(p), camera.project_ray_normal(p))
	if ou.is_empty():
		return
	if ou.has("m") and ou.m.bac and ou.m.bac.combien() > 0:
		maison.litiere.nettoie(ou.m.bac)
		return
	chat.appelle(ou.etage, ou.point)
	Attention.bruit(ou.point, 0.5, "toi", chat)
	ui.guide.fait("appelle")
	if ou.etage == Lieux.SOL:
		effets.appelle(chat.lieux.accessible(ou.point))


func _process(delta: float) -> void:
	_vit(delta)
	_calme += delta
	if _sieste != _dort():
		_regle_cadence(not _sieste)
	if ui.ouverture == null and not _sieste:
		finesse.adapte(delta)
	if promenade:
		return
	if maison.en_main():
		maison.en_main().filme(camera, delta)
		return
	if refuge and refuge.is_inside_tree():
		refuge.filme(delta)
		return
	if ui.ouverture:
		_filme_le_titre(delta)
		return
	_appui += delta
	_t_vue += delta
	_reprend_le_patient()
	_geste(delta)
	if _mode != "tourne":
		_tourne_vue(_elan * delta)
	_elan *= exp(-delta * 4.5)
	var suit := 1.0 - exp(-delta * 18.0)
	_lacet = lerpf(_lacet, _lacet_voulu, suit)
	_tangage = lerpf(_tangage, _tangage_voulu, suit)
	_place_camera(1.0 - exp(-delta * 3.0), delta)


## Le temps passe : la faim, la soif, et le poil qu'il soigne.
func _vit(delta: float) -> void:
	partie.passe(delta)
	for c in duo.chats:
		if c.etat in ["toilette", "soin"]:
			var b: Dictionary = partie.besoins[c.qui]
			b.poil = minf(b.poil + delta * 0.0012, 1.0)
	_note_l_amitie()


## Le doigt reste posé au même endroit : de 0 à 1, jusqu'à ce qu'on prenne Wisti. Il peut trembler,
## ou s'écraser en se posant ; après une caresse, il faut s'arrêter un peu plus longtemps.
func _se_pose(delta: float) -> float:
	_immobile += delta
	# de loin, il n'y a rien à confondre : le doigt peut glisser davantage
	if _doigt.distance_to(_ancre) > Porter.TENU * (1.6 if _mode == "tourne" else 1.0):
		_ancre = _doigt
		_immobile = 0.0
	if _mode == "objet":  # il gigote sous le doigt : ce qui compte, c'est que le doigt reste là
		return clampf(inverse_lerp(0.5, Porter.JOUET, _appui), 0.0, 1.0)
	var caresse := _ecart > Porter.CARESSE
	# elle a fini à côté de lui, ou on le brosse
	if caresse and (_dernier_point == Vector3.INF or objets.sorti == "brosse"):
		_immobile = 0.0
	var fin := Porter.REPRISE if caresse else Porter.DELAI
	return clampf(inverse_lerp(0.45 if caresse else 0.12, fin, _immobile), 0.0, 1.0)


## Le doigt s'est posé sur lui et n'est pas parti ailleurs : c'est lui qu'on veut. De près comme
## de loin, et même un jouet à la main.
func _le_veut() -> bool:
	if _mode == "caresse":
		return true
	if not _sur_lui or _ecart > Porter.CARESSE * 1.25:
		return false
	return _mode == "objet" or (_mode == "tourne" and not ui.avec)


## Le doigt attend, et Wisti est juste à côté, ou vient d'arriver dessous : c'est lui qu'on veut.
func _vient_sous_le_doigt() -> void:
	if _mode != "tourne" or _sur_lui or _immobile < 0.25 or _ecart > Porter.CARESSE:
		return
	_sur_lui = _est_sur_lui(_ecran, Porter.LARGE)
	if _sur_lui and ui.avec:
		_mode = "caresse"


func _le_prend() -> void:
	if _mode == "objet":
		objets.lache()
		if objets.sorti == "plumeau":
			range_objet()
	_mode = "porte"
	var t := chat.touche(camera.project_ray_origin(_ecran), camera.project_ray_normal(_ecran))
	chat.porter.prend(chat.porter.sous_le_ventre(t.get("point", Vector3.INF)))
	Bruitages.joue("prend", 0.5, 1.0)
	_t_vue = 0.0
	if partie.vibrations:
		Input.vibrate_handheld(38, 0.4)


func _geste(delta: float) -> void:
	if _mode != "":
		_ecran = ui.vers_piece(_doigt)  # l'image peut glisser sous le doigt
	_montre_la_main()
	var pose := _se_pose(delta) if _mode != "" else 0.0
	_vient_sous_le_doigt()
	var veut := _le_veut()
	chat.main_dessus = veut
	veut = veut and chat.porter.peut()
	ui.outils.montre_prise(pose if veut else 0.0, _ecran)
	if veut and pose >= 1.0:
		_le_prend()
	elif _mode != "caresse":
		chat.relache(delta)
	if _mode == "porte":
		var de := camera.project_ray_origin(_ecran)
		chat.porter.suit(_ecran, de, camera.project_ray_normal(_ecran))
		_montre_ou_il_se_pose()
		partie.temps_cajole += delta * chat.porter.tendre
		_vibre_s_il_ronronne(delta)
		return
	if _mode == "caresse":
		var o := camera.project_ray_origin(_ecran)
		var d := camera.project_ray_normal(_ecran)
		var t := chat.touche(o, d)
		if t.is_empty():
			_dernier_point = Vector3.INF
			chat.relache(delta)
			return
		var m: Vector3 = Vector3.ZERO if _dernier_point == Vector3.INF else t.point - _dernier_point
		_dernier_point = t.point
		chat.caresse(t.zone, t.point, m, delta)
		var main := "brosse" if objets.sorti == "brosse" else "caresse"
		bruitages.frotte(main, m.length() / maxf(delta, 0.004))
		partie.temps_cajole += delta
		if objets.sorti == "brosse" and m.length() > 0.0004:
			partie.poil = minf(partie.poil + delta * 0.028, 1.0)
		_vibre_s_il_ronronne(delta)
	elif _mode == "objet":
		objets.suit(camera.project_ray_origin(_ecran), camera.project_ray_normal(_ecran))


func _vibre_s_il_ronronne(delta: float) -> void:
	_t_vibre -= delta
	if chat.plaisir > 0.18 and _t_vibre < 0.0:
		_t_vibre = 0.12
		if partie.vibrations:
			Input.vibrate_handheld(26, (0.10 + 0.22 * chat.plaisir) * Voix.tremble(chat._son))


## Ce qui suit le doigt : la main qui caresse, la brosse, ou la main qui tient la balle.
func _montre_la_main() -> void:
	var nom := ""
	if _mode == "caresse":
		nom = "objet_brosse" if objets.sorti == "brosse" else "main"
	elif _mode == "objet" and objets.sorti == "balle":
		nom = "poing"
	ui.outils.montre_main(nom, _ecran)


## Un anneau, là où il se poserait si tu ouvrais les mains.
func _montre_ou_il_se_pose() -> void:
	var q := chat.porter
	effets.dessous(q.dessous().ou, q.hauteur(), sin(chat._t * 5.0), q.tendre < 0.5)


## On le porte : la vue recule, et ne tourne que doucement avec la main.
func _filme_le_porter(k: float, delta: float) -> void:
	var ici := chat.porter.ici
	var c := Lieux.bornes().get_center()
	var but := Vector3(lerpf(c.x, ici.x, 0.76), 0.58 + 0.20 * (ici.y - 0.7), 0.0)
	but.z = lerpf(c.y - 0.3, chat.porter._fond, 0.45)
	var pres := smoothstep(0.0, 1.0, chat.porter.tendre)
	but = but.lerp(Vector3(ici.x, ici.y - 0.06, ici.z), pres)
	_vise = _glisse(_vise, but, 0.55, delta)
	_lacet_voulu = _tour(0.0, k)
	_tangage_voulu = lerpf(_tangage_voulu, 0.17, k)
	_recul = lerpf(_recul, lerpf(2.95, 1.85, pres), k)
	_large = _glisse(Vector3(_large, 0, 0), Vector3.ZERO, 0.8, delta, true).x
	_detour = _detour.lerp(Vector3.ZERO, k)
	camera.look_at_from_position(_vise + _dir() * (_recul + _large), _vise)
	piece.salle.regarde_de(camera.position, duo.chats)


## Le titre : la vue respire autour de lui, puis rejoint sa place pendant que l'image se range.
func _filme_le_titre(delta: float) -> void:
	_t_vue = 0.0
	_lacet_voulu = sin(Time.get_ticks_msec() * 0.00025) * 0.16 * ui.ouverture.plein
	_lacet = lerpf(_lacet, _lacet_voulu, 1.0 - exp(-delta * 3.0))
	_place_camera(1.0 - exp(-delta * 3.0), delta)


## La caméra suit Wisti comme quelqu'un qui le filme : elle part et s'arrête en douceur,
## et recule juste assez pour le garder en entier dans l'image.
func _place_camera(k: float, delta := 0.0) -> void:
	if chat.porter.actif:
		_filme_le_porter(k, delta)
		return
	var haut := 0.255 * chat.taille
	if chat.etat in Chat.COUCHEES:
		haut = 0.13 * chat.taille
	var avant := chat.global_basis.z
	var tete := maison.balou.a_sa_place(chat.visage())
	var croupe := maison.balou.a_sa_place(chat.croupe())
	var but := chat.position.lerp((tete + croupe) * 0.5, 0.75)
	but.y = chat.position.y + haut
	# elle regarde un peu devant lui quand il avance
	but += avant * chat.allure.vitesse * 0.36
	if chat.etat in ["gratte", "etire", "renifle", "mange"]:
		but.y -= 0.05 * chat.taille
	var saute := chat.allure.saut > 0.0
	if saute:  # et elle anticipe l'endroit où il va retomber
		but = but.lerp(chat.allure.cible_du_saut() + Vector3(0, haut, 0), 0.65)
	if objets.sorti in Objets.JOUETS and objets.sorti != "plumeau":  # le jouet roule devant lui
		but.y -= 0.07
	var tombe := gobelet.a_voir() and gobelet.chat == chat
	tombe = tombe or farces.rouleau.a_voir() and farces.chat == chat
	if tombe:
		but = but.lerp(gobelet.ou() if gobelet.a_voir() else farces.rouleau.ou(), 0.58)
	but = vie.surprises.cadre(maison.balou.cadre(duo.cadre(but, smoothstep(AVEC, LOIN, _recul))))
	# de loin, on voit un peu plus la pièce et un peu moins le parquet
	but.y += 0.10 * smoothstep(AVEC, LOIN, _recul)
	# de près, on cadre son visage
	var pres := 1.0 - smoothstep(0.85, 1.6, _recul)
	but = but.lerp(tete, pres * 0.85)
	# un bond est bref : elle suit alors plus vivement, puis se calme
	_bond = move_toward(_bond, 1.0 if saute else 0.0, delta * (6.0 if saute else 1.2))
	if k < 1.0:
		_vise = _glisse(_vise, but, lerpf(0.36, 0.17, _bond), delta)
	else:
		_vise = but
		_vit_vise = Vector3.ZERO
	_recul = lerpf(_recul, _recul_voulu, k)
	# un chaton : on s'approche, sans cacher qu'il est petit
	var petit := lerpf(lerpf(chat.taille, 1.0, 0.3), 1.0, smoothstep(AVEC, LOIN, _recul))
	var veut := _pour_tout_voir(tete + avant * 0.135, croupe - avant * 0.07) / petit
	veut = maxf(veut - _recul, 0.0)
	if chat.etat == "marche":  # il se met en route : on lui laisse déjà de la place
		veut = maxf(veut, 0.60 if _recul > 1.2 else 0.0)
	veut = maxf(veut, 0.55 if tombe else 0.0)
	var loin := smoothstep(AVEC, LOIN, _recul) * duo.avec_lui()
	for p in duo.points_a_voir():
		veut = maxf(veut, (_pour_tout_voir(p, p) + 0.15 - _recul) * loin)
	veut *= 1.0 - pres * float(chat.etat not in Allure.DEBOUTS)
	veut = clampf(maxf(veut, 0.42 if objets.sorti in Objets.JOUETS else 0.0), 0.0, 1.7)
	# elle prend du recul sans tarder, et revient sans se presser
	if k < 1.0:
		var t := 0.22 if veut > _large else 0.95
		_large = _glisse(Vector3(_large, 0, 0), Vector3(veut, 0, 0), t, delta, true).x
	else:
		_large = veut
		_vit_large = Vector3.ZERO
	_montre(k)
	var recul := (_recul + _large) * petit
	var lui := tete.lerp(croupe, 0.3)
	_t_detour -= 1
	if _t_detour <= 0 or k >= 1.0:  # chercher coûte cher : pas à chaque image
		_t_detour = 5
		_detour_voulu = Lieux.chez.point_de_vue(
			_vise,
			Vector3(_lacet, _tangage, recul),
			lui,
			Lieux.perche(chat.etage).get("m"),
			_detour_voulu
		)
	_detour = _detour.lerp(_detour_voulu, k * 0.8)
	camera.look_at_from_position(_vise + _dir() * recul * (1.0 - _detour.z), _vise)
	piece.salle.regarde_de(camera.position, duo.chats, false, lui)


## La pièce qu'on voit dans son poil et dans ses yeux.
func _il_reflete() -> void:
	Lieux.au_chaud = Lieux.coins.au_chaud()
	duo.reflete(piece)


## Ses os sont à leur place pour cette image : les ombres s'y posent, sans retard sur ses pattes.
func _colle_a_lui(c: Chat, lequel: int) -> void:
	if refuge:
		lequel = refuge.rang(c)
	if piece.visible and c.visible and lequel >= 0:
		piece.eclaire(c, lequel)


## Un ressort bien amorti : ni à-coup au départ, ni dépassement à l'arrivée.
func _glisse(de: Vector3, vers: Vector3, temps: float, delta: float, large := false) -> Vector3:
	var v := _vit_large if large else _vit_vise
	var w := 2.0 / temps
	var e := exp(-w * delta)
	var ecart := de - vers
	var elan := (v + ecart * w) * delta
	v = (v - elan * w) * e
	if large:
		_vit_large = v
	else:
		_vit_vise = v
	return vers + (ecart + elan) * e


## Le recul qu'il faut pour que ces deux points tiennent dans la largeur de l'écran.
func _pour_tout_voir(a: Vector3, b: Vector3) -> float:
	var taille := ui.cadre.size
	var demi := tan(deg_to_rad(camera.fov) * 0.5) * minf(taille.x / taille.y, 1.0) * 0.90
	var vers := _dir()
	var cote := Vector3(cos(_lacet + _detour.x), 0, -sin(_lacet + _detour.x))
	var d := 0.0
	for p: Vector3 in [a, b]:
		var e := p - _vise
		d = maxf(d, absf(e.dot(cote)) / demi + e.dot(vers))
	return d


func _dir() -> Vector3:
	return Habitat.vers(_lacet + _detour.x, _tangage + _detour.y)


## Quand il s'installe, la vue glisse vers le bon angle, sauf si tu viens de la tourner.
func _montre(k: float) -> void:
	if chat.endroit != _endroit:
		_endroit = chat.endroit
		_t_vue = maxf(_t_vue, 3.0)
	if _t_vue < 6.0 or _mode != "":
		return
	var vue := Vector2(_lacet_voulu, 0.16)
	if chat.chez.has("vue") and _endroit != "":
		vue = chat.chez.vue
	if chat.etat in Chat.DORMEUSES:  # d'un peu plus haut, pour voir son visage endormi
		vue.y = maxf(vue.y, 0.60)
	var force := k * 0.22
	_lacet_voulu = _tour(vue.x, force)
	_tangage_voulu = lerpf(_tangage_voulu, vue.y, force)


## Vers cet angle, par le plus court.
func _tour(vers: float, force: float) -> float:
	return _lacet_voulu + angle_difference(_lacet_voulu, vers) * force


## Tout le monde dort et tu ne touches à rien : le téléphone peut souffler.
func _dort() -> bool:
	if _calme < SIESTE or promenade or ui.ouverture:
		return false
	return duo.chats.all(func(c: Chat) -> bool: return c.etat in Chat.DORMEUSES)


## Soixante images par seconde, ni plus ni moins : c'est la régularité qui rend le mouvement fluide.
## On ne se fie pas à la vitesse de l'écran : celui d'un téléphone en change sans prévenir. S'ils
## dorment tous les deux et qu'on ne touche à rien, la moitié suffit, et le téléphone se repose.
func _regle_cadence(sieste := false) -> void:
	_sieste = sieste
	finesse.mesure_encore()
	Engine.max_fps = roundi(CADENCE * (0.5 if sieste else 1.0))
	finesse.cadence = CADENCE


## De 0 (téléphone modeste) à 6 (tout) : voir ETAGES.
func regle_qualite(niveau: int) -> void:
	finesse.niveau = clampi(niveau, 0, Finesse.ETAGES.size() - 1)
	piece.qualite(finesse.niveau)
	if promenade:
		promenade.quartier.qualite(finesse.niveau)
	finesse.regle(ui.vue)
