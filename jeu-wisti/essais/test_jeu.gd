extends Node
## Test automatique : on joue avec Wisti comme le ferait un doigt, et on vérifie ses réactions.

var salon: Node3D
var chat: Chat
var echecs := 0


func _ready() -> void:
	Partie.efface()
	preload("res://essais/test_mains.gd").ecran_du_telephone(get_window())
	Meteo.forcee = "soleil"
	seed(4 + int(OS.get_environment("GRAINE")))
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false  # sans la scène des retrouvailles
	salon.chat.place(Vector3.ZERO, 0.35)
	chat = salon.chat
	await _attend(1.0)
	_verifie("%d postures" % Poses.TOUTES.size(), Poses.TOUTES.size() >= 14)
	_formes("au démarrage")
	# des parties indépendantes, pour les lancer en même temps : « -- caresses » par exemple
	var quoi := OS.get_cmdline_user_args()
	if quoi.is_empty():
		quoi = [
			"ouverture",
			"pages",
			"caresses",
			"appel",
			"jeu",
			"porter",
			"prises",
			"poses",
			"pattes",
			"doux",
			"siestes",
			"vie"
		]
	for q in quoi:
		salon.ui._mots.passe_tout()
		match q:
			"ouverture":
				await _ouverture()
				await _premiers_pas()
			"pages":
				await _boutons()
				await _pages()
			"caresses":
				await _va_le_voir()
				await _caresses()
				await _camera()
				_sauvegarde()
			"appel":
				await _va_le_voir()
				await _appel()
			"jeu":
				await _va_le_voir()
				await _jeu()
				await _balle()
				await _repas()
			"porter":
				await _va_le_voir()
				await _porter()
			"prises":
				await _va_le_voir()
				await _prises()
			"poses":
				await _va_le_voir()
				chat.automatique = false
				await _dans_toutes_les_poses()
			"pattes":
				await _va_le_voir()
				await _poignets()
			"doux":
				_en_douceur()
			"siestes":
				await _va_le_voir()
				await _siestes()
			"vie":
				await _va_le_voir()
				await _vie_libre()
				_formes("après une vie de chat")
				await _retrouvailles()
			_:
				_verifie("partie inconnue : %s" % q, false)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _se_voit(m: MeshInstance3D) -> bool:
	return m.visible and m in chat._souples


## Peau et poils portent toujours la même forme, dès la première image.
func _formes(quand: String) -> void:
	# une peau et des mèches, à la finesse qu'il faut de là où on le regarde
	var ok := chat._peaux.any(_se_voit) and chat._poils.any(_se_voit)
	for m in chat._souples:
		for k in chat.FORMES.size():
			if m.visible and absf(m.get_blend_shape_value(k) - chat._poids[k]) > 0.001:
				ok = false
	_verifie("peau et poils ont la même forme " + quand, ok)


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	if not ok:
		echecs += 1


## Le titre s'ouvre, se range au toucher, et l'image de Wisti ne saute pas au dernier moment.
func _ouverture() -> void:
	var ui: Interface = salon.ui
	salon.ouvre(false, true)
	_verifie("le titre prend tout l'écran", ui.cadre.size.y > ui._taille.y - 1.0 and ui.occupe())
	while ui.rideau.ferme:
		await get_tree().process_frame
	await _attend(1.0)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	ui.ouverture._gui_input(e)
	var saut := 0.0
	var avant := Vector2.INF
	for i in 90:
		var ici := ui.depuis_piece(salon.camera.unproject_position(chat.visage()))
		if avant != Vector2.INF:
			saut = maxf(saut, ici.distance_to(avant))
		avant = ici
		if i == 40:
			_verifie("le panneau monte", ui._bas.position.y < ui._taille.y)
		await get_tree().process_frame
	print("      son visage a glissé au plus de %.0f points par image" % saut)
	_verifie("rien ne saute", saut < 60.0)
	var en_place := ui.ouverture == null and ui.a_la_maison()
	_verifie("puis tout est à sa place", en_place and ui.cadre.size.y < ui._taille.y - Ui.HAUT)
	_verifie(
		"il se remet à vivre",
		chat.automatique and salon.camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	)


## La main montre chaque geste dans l'ordre, et se tait dès qu'on l'a fait.
func _premiers_pas() -> void:
	var ui: Interface = salon.ui
	var g := ui.guide
	salon.partie.sait = {amenager = true, litiere = true}  # avant : test_maison
	while ui._mots.ouvert():
		ui._mots.passe()
	await _attend(2.5)
	_verifie("elle montre le rond doré", g.montre == "voir" and ui._bulle.visible)
	ui.avec_wisti()
	await _attend(0.5)
	chat.automatique = false
	chat.oublie()
	chat.va("assis")
	await _attend(6.0)
	_verifie("puis la caresse", g.montre == "caresse")
	salon.partie.temps_cajole += 3.0
	await _attend(5.0)
	_verifie("puis l'appel", g.montre == "appelle" and salon.partie.sait.has("caresse"))
	var vue := Rect2(ui.cadre.position, ui.cadre.size)
	_verifie("sur le tapis, dans l'image", vue.has_point(g._ou))
	g.fait("appelle")
	await _attend(5.0)
	_verifie("puis les bras", g.montre == "porte")
	g.fait("porte")
	await _attend(5.0)
	_verifie("puis ses jouets", g.montre == "joue")
	salon.sort_objet("plumeau")
	await _attend(0.5)
	_verifie("on a sorti un jouet : elle se tait", g.montre == "" and salon.partie.sait.has("joue"))
	salon.range_objet()
	ui.maison()
	await _attend(5.0)
	_verifie("à la maison, la balade", g.montre == "sortir")
	ui.ouvre_sortir()
	await _attend(0.5)
	_verifie("tout est su", g.montre == "" and salon.partie.sait.size() >= Guide.PAS.size())
	ui.retour()
	chat.automatique = true


func _attend(t: float) -> void:
	for i in int(t * 30.0):
		await get_tree().process_frame


func _appuie(p: Vector2, bas: bool, doigt := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = doigt
	e.position = p
	e.pressed = bas
	get_viewport().push_input(e, true)


func _glisse(p: Vector2, rel: Vector2, doigt := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = doigt
	e.position = p
	e.relative = rel
	get_viewport().push_input(e, true)


func _ecran(os: String, haut := 0.0) -> Vector2:
	return _point(chat._os(os) + Vector3(0, haut, 0))


## Où se trouve un point de la pièce sur l'écran du téléphone.
func _point(p: Vector3) -> Vector2:
	return salon.ui.depuis_piece(salon.camera.unproject_position(p))


func _frotte(os: String, haut: float, duree: float) -> void:
	_appuie(_ecran(os, haut), true)
	for i in int(duree * 30.0):
		_glisse(_ecran(os, haut) + Vector2(sin(i * 0.45) * 55.0, cos(i * 0.3) * 14.0), Vector2.ZERO)
		await get_tree().process_frame
	_appuie(_ecran(os, haut), false)


func _caresses() -> void:
	await _attend(2.0)
	_appuie(_ecran("tete", 0.03), true)
	_verifie("le doigt trouve la tête", salon._mode == "caresse")
	_appuie(Vector2.ZERO, false)
	await _frotte("tete", 0.03, 5.0)
	print("      plaisir %.2f, paupières %.2f" % [chat.plaisir, chat.vivant.paupieres])
	_verifie("il aime les caresses", chat.plaisir > 0.5)
	_verifie("il plisse les yeux", chat.vivant.paupieres > 0.35)
	_verifie("il ronronne", chat._son.volume_db > -12.0)
	_verifie(
		"le ronron tourne en boucle", chat._son.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
	)
	_verifie("l'affection monte", chat.affection > 0.5)
	await _frotte("dos2", 0.0, 6.0)
	_verifie("il se couche de plaisir (%s)" % chat.etat, chat.etat in ["couche", "ventre"])
	await _frotte("dos3", 0.0, 16.0)
	_verifie("il montre son ventre (%s)" % chat.etat, chat.etat == "ventre")
	var avant := chat.plaisir
	await _attend(8.0)
	_verifie("il se calme ensuite", chat.plaisir < avant)


func _camera() -> void:
	var coin: Vector2 = salon.ui.cadre.position
	var l: float = salon._lacet
	_appuie(coin + Vector2(300, 60), true)
	for i in 10:
		_glisse(coin + Vector2(300 + i * 10, 60), Vector2(10, 0))
	_appuie(coin + Vector2(400, 60), false)
	# la vue rejoint le doigt en glissant, puis finit de s'arrêter toute seule
	await _attend(0.4)
	_verifie("on tourne autour de lui", absf(salon._lacet - l) > 0.1)
	await _attend(2.5)
	var pose: float = salon._lacet
	await _attend(0.5)
	_verifie("la vue s'arrête", absf(salon._lacet - pose) < 0.002)
	var r: float = salon._recul_voulu
	_appuie(coin + Vector2(400, 90), true, 0)
	_appuie(coin + Vector2(600, 90), true, 1)
	_glisse(coin + Vector2(800, 90), Vector2(200, 0), 1)
	_appuie(coin + Vector2(400, 90), false, 0)
	_appuie(coin + Vector2(800, 90), false, 1)
	_verifie("on zoome à deux doigts", salon._recul_voulu < r)


## On touche le sol, puis un meuble : il y va, en contournant ce qui le gêne.
func _touche_du_doigt(but: Vector3) -> void:
	for i in 30 * 12:  # la caméra le suit : on attend que le but soit à l'écran
		var p := _point(but)
		var dans: bool = Rect2(salon.ui.cadre.position, salon.ui.cadre.size).grow(-40.0).has_point(
			p
		)
		if dans and not salon.camera.is_position_behind(but):
			_appuie(p, true)
			await _attend(0.1)
			_appuie(p, false)
			return
		salon._lacet_voulu += 0.05
		await get_tree().process_frame


func _attend_que(ok: Callable, secondes: float) -> bool:
	for i in int(30.0 * secondes):
		if ok.call():
			return true
		await get_tree().process_frame
	return false


## Ses façons à lui de se coucher, celles de ses photos, et le coussin contre lequel il s'affale.
func _siestes() -> void:
	var fois := {couche = 0, allonge = 0, etale = 0}
	for i in 200:
		fois[Envies.couche(8.0, 0.3)[-1].nom] += 1
	_verifie(
		"les pattes devant le plus souvent, parfois étalé %s" % fois,
		fois.allonge > 90 and fois.etale > 25 and fois.couche > 15
	)
	for nom: String in ["allonge", "etale"]:
		chat.oublie()
		chat._plan.append(Envies.pose(nom, 1.5, 3.0))
		var installe := func() -> bool: return chat.etat == nom and chat.allure.progres >= 1.0
		_verifie("il se couche « %s »" % nom, await _attend_que(installe, 12.0))
		await _attend(1.0)
		var devant := chat._os("main.L") - chat._os("tete")
		var bas := chat._os("tete").y < 0.14 * chat.taille
		_verifie("la tête à sa place (%s)" % nom, bas == (nom == "etale"))
		_verifie("une patte devant lui (%s)" % nom, devant.dot(chat.global_basis.z) > 0.0)
	if salon.duo.deux():  # l'autre dort au fauteuil : le coussin est libre
		var f := Lieux.tire("fauteuil")
		Duo.met(salon.duo.autre(), "rond", f.contre, f.cap, f.etage)
	chat.va_vers("coussin")
	var affale := func() -> bool: return chat.etat == "pacha" and chat.allure.progres >= 1.0
	_verifie("il va s'affaler contre le coussin", await _attend_que(affale, 25.0))
	var epaule := chat._os("omo.R")
	var loin := Vector2(epaule.x, epaule.z)
	var ecart := Lieux.meubles(loin)
	_verifie("son dos s'appuie dessus (%.0f mm)" % (ecart * 1000.0), ecart < 0.07)
	await _frotte("dos3", 0.0, 3.0)
	_verifie("il aime qu'on le caresse là", chat.plaisir > 0.2)
	await _attend(2.0)  # la main est partie
	chat.va_vers("toi")
	_verifie("il se relève", await _attend_que(func() -> bool: return chat.etat == "marche", 14.0))
	var libre := Lieux.air(Vector2(chat.position.x, chat.position.z))
	_verifie("sans rester dans le coussin (%.0f mm)" % (libre * 1000.0), libre > 0.04)


## D'une position couchée à l'autre, en tournant ou non : son corps glisse, il ne saute jamais.
func _en_douceur() -> void:
	const DT := 1.0 / 30
	for n: Node in [chat, salon, salon.objets, salon.betises, salon.farces]:
		n.set_process(false)
	chat.automatique = false
	var noms := ["rond", "couche", "allonge", "pacha", "etale", "pain", "assis"]
	var ou := Vector3(0, 0, 0.1)
	for de: String in noms:
		var pire := 0.0
		var lequel := ""
		for vers: String in noms:
			for tour: float in [0.0, 1.2, -1.2]:
				if vers == de:
					continue
				chat.oublie()
				chat.va(de)
				chat.place(ou, -0.8)
				for i in 40:
					chat._process(DT)
				chat.va(vers, 1.5)
				if tour != 0.0:
					chat.allure.pivote(-0.8 + tour)
				var hier := chat._os("bassin")
				var allait := Vector3.ZERO
				for i in 60:
					chat._process(DT)
					var va := (chat._os("bassin") - hier) / DT
					if i > 0 and (va - allait).length() > pire:
						pire = (va - allait).length()
						lequel = vers
					allait = va
					hier = chat._os("bassin")
		_verifie("de %s, rien ne saute (%.2f m/s, vers %s)" % [de, pire, lequel], pire < 0.36)
	for n: Node in [chat, salon, salon.objets, salon.betises, salon.farces]:
		n.set_process(true)
	chat.automatique = true


## Quand on revient, il fait le gros dos, le poil dressé, puis tout se calme.
func _retrouvailles() -> void:
	chat.plaisir = 0.0
	chat.retrouve(true)
	var emu := func() -> bool: return chat.etat == "campe" and chat.joie > 0.95
	_verifie("il nous retrouve, le dos rond", await _attend_que(emu, 15.0))
	_verifie("sa crête se dresse", chat._robe[1].get_shader_parameter("crete") > 0.95)
	var assis := func() -> bool: return chat.etat == "assis"
	_verifie("puis il s'assoit", await _attend_que(assis, 20.0))
	_verifie("sa crête retombe", await _attend_que(func() -> bool: return chat.joie == 0.0, 12.0))
	salon.sauve()
	var p := Partie.new()
	p.charge()
	_verifie("pas de fête s'il vient de nous voir", not salon._absence(p.vu))


func _appel() -> void:
	chat.plaisir = 0.0
	chat._caresse = 0.0
	salon._recul_voulu = 2.4
	await _attend(1.0)
	var but := Vector3(0.45, 0.0, 0.55)
	await _touche_du_doigt(but)
	var la := func() -> bool: return chat.position.distance_to(but) < 0.30
	_verifie("il vient où on touche le sol", await _attend_que(la, 14.0))
	chat.appelle(Lieux.tire("fauteuil").etage, Vector3.ZERO)
	var perche := func() -> bool: return Lieux.mou(chat.etage) and chat.allure.saut <= 0.0
	_verifie("il saute sur le fauteuil", await _attend_que(perche, 20.0))
	_verifie(
		"il est posé dessus (%s, %d)" % [chat.position.snappedf(0.01), chat.etage],
		absf(chat.position.y - 0.45) < 0.07
	)
	chat.appelle(Lieux.tire("buffet").etage, Vector3.ZERO)
	var buffet := func() -> bool: return Lieux.bois(chat.etage) and chat.allure.saut <= 0.0
	_verifie("il change de meuble", await _attend_que(buffet, 30.0))
	chat.appelle(Lieux.SOL, Vector3(0.1, 0, 0.3))
	var au_sol := func() -> bool: return chat.etage == Lieux.SOL and chat.position.y < 0.01
	_verifie("il redescend", await _attend_que(au_sol, 20.0))


func _jeu() -> void:
	salon.sort_objet("plumeau")
	var vus := {}
	var c := _milieu()
	_appuie(c, true)
	for i in 30 * 100:  # au moins 40 s, et le temps que l'envie de bondir lui vienne
		_glisse(c + Vector2(sin(i * 0.05) * 260.0, cos(i * 0.08) * 90.0), Vector2.ZERO)
		vus[chat.etat] = true
		if i > 30 * 40 and vus.has("tapi") and vus.has("saut"):
			break
		await get_tree().process_frame
	_appuie(c, false)
	print("      états en jouant : ", vus.keys())
	_verifie("il guette et bondit", vus.has("tapi") and vus.has("saut"))
	print(
		"      ",
		chat.jeu.coups,
		" coups de patte, ",
		chat.jeu.prises,
		" prises, ",
		chat.jeu.vus.keys()
	)
	_verifie("il le touche de la patte et l'attrape", chat.jeu.coups + chat.jeu.prises > 2)
	_verifie("il se dresse pour l'attraper", vus.has("dresse"))
	_verifie("ses pupilles s'arrondissent", chat._pupille > 0.7)
	salon.range_objet()
	_verifie("plumeau rangé", chat.plumeau == Vector3.INF)


func _vie_libre() -> void:
	var vus := {}
	var pres := INF
	var etages := {}
	var marche := 0
	var longue := 0
	var duree := 0
	var hier: Vector3 = chat._os("bassin")
	var vole := 0.0
	var depuis := 0
	# il choisit lui-même quand grimper : une fois sur dix, il lui faut plus de 4 minutes
	while duree < 30 * 240 or (etages.size() < 2 and duree < 30 * 960):
		duree += 1
		marche = marche + 1 if chat.etat == "marche" else 0
		longue = maxi(longue, marche)
		vus[chat.etat] = true
		etages[chat.etage] = true
		var libre := chat.allure.saut <= 0.0 and not chat.cascade.actif()
		if chat.endroit == "coussin":  # là, il se laisse aller contre lui : c'est fait pour
			libre = false
		var ici: Vector3 = chat._os("bassin")
		depuis = depuis + 1 if libre and not chat.etat in ["marche", "debout"] else 0
		if chat.allure._d_change < 0.5 and chat.allure.progres < 1.0:
			depuis = 0  # il se tapit d'un coup, exprès
		if depuis > 6:  # un bond qui finit n'est pas un vol
			vole = maxf(vole, ici.distance_to(hier) * 30.0)
		hier = ici
		if chat.etage == Lieux.SOL and libre:
			pres = minf(pres, Lieux.meubles(Vector2(chat.position.x, chat.position.z)))
		await get_tree().process_frame
	print("      en %d s : " % (duree / 30), vus.keys(), " au plus près d'un meuble %.2f m" % pres)
	_verifie("il vit sa vie", vus.size() >= 8)
	_verifie("il grimpe sur les meubles", etages.size() >= 2)
	_verifie("il arrive toujours où il va, sans tourner en rond", longue < 30 * 25)
	_verifie("posé, il reste où il est (%.2f m/s au plus)" % vole, vole < 0.6)
	# son dos en reste à 7 cm : à moins, son flanc entrerait dedans
	_verifie("il ne traverse aucun meuble", pres > 0.07 and chat.position.is_finite())


func _sauvegarde() -> void:
	salon.partie.son = false
	salon.applique()
	_verifie("on peut couper le son", AudioServer.is_bus_mute(0))
	salon.partie.son = true
	salon.applique()
	salon.partie.pieces = 77
	salon.sauve()
	var p := Partie.new()
	p.charge()
	var pareil := is_equal_approx(p.affection, chat.affection) and p.affection > 0.0
	_verifie("il se souvient de toi", pareil and p.pieces == 77 and p.son)


# ---------------------------------------------------------------- l'interface


func _milieu() -> Vector2:
	return salon.ui.cadre.position + salon.ui.cadre.size * 0.5


func _clique(p: Vector2) -> void:
	for bas: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = bas
		get_viewport().push_input(e, true)
		await _attend(0.07)


## On touche le grand rond doré : tout glisse, et on est avec lui.
func _va_le_voir() -> void:
	await _touche("rond_caresser")
	await _attend(0.8)
	var haut: bool = salon.ui.cadre.position.y > 600.0
	_verifie("le rond doré mène à lui", salon.ui.avec and haut)


## Tous les boutons qu'on voit et qu'on peut toucher.
func _touches() -> Array[Touche]:
	var l: Array[Touche] = []
	for t: Touche in salon.ui.find_children("*", "Touche", true, false):
		if t.is_visible_in_tree() and not t.is_queued_for_deletion() and not t.disabled:
			l.append(t)
	return l


func _nom(t: Touche) -> String:
	var noms := PackedStringArray()
	for l: Label in t.find_children("*", "Label", true, false):
		noms.append(l.text)
	for c in [t] + t.find_children("*", "TextureRect", true, false):
		var i: Texture2D = c.texture_normal if c is TextureButton else c.texture
		if i:
			noms.append(i.resource_path.get_file().get_basename())
	return " ".join(noms)


## Touche le bouton qui porte ce mot ou ce dessin.
func _touche(mot: String) -> bool:
	for t in _touches():
		if mot in _nom(t):
			await _clique(t.get_global_rect().get_center())
			await _attend(0.4)
			return true
	_verifie("bouton « %s »" % mot, false)
	return false


## Chaque bouton de chaque page répond quand on le touche en son milieu.
func _boutons() -> void:
	var ui: Interface = salon.ui
	var pages := {
		"maison": ui.maison,
		"avec lui": ui.avec_wisti,
		"affaires": ui.ouvre_affaires,
		"soins": func() -> void: ui.va(PageListe.new.bind(ui, "soins")),
		"trésors": func() -> void: ui.va(PageListe.new.bind(ui, "tresors")),
		"livres": func() -> void: ui.va(PageListe.new.bind(ui, "livres")),
		"épicerie": func() -> void: ui.va(PageListe.new.bind(ui, "", "epicerie")),
		"fiche": ui.ouvre_fiche,
		"sortir": ui.ouvre_sortir,
		"magasin": func() -> void: ui.va(PageMagasin.new.bind(ui)),
		"infos": func() -> void: ui.va(PageInfos.new.bind(ui)),
		"balade": func() -> void: ui.va(PageCarte.new.bind(ui)),
	}
	var tout := 0
	var muets := PackedStringArray()
	var coupes := {}
	for nom: String in pages:
		var k := 0
		while true:
			await _attend_que(ui.en_jeu, 4.0)  # un bouton a pu nous changer de pièce
			ui.maison()
			salon.range_objet()
			salon.partie.tresors = {plume = 1, ruban = 1, marron = 1, caillou = 1, feuille = 2}
			while ui._mots.ouvert():
				ui._mots.passe()
			await _attend(0.65)
			pages[nom].call()
			await _attend(0.65)
			while ui._mots.ouvert():
				ui._mots.passe()
			Lecture.coupes(ui, coupes)
			var l := _touches()
			if k >= l.size():
				break
			var t := l[k]
			var qui := _nom(t)
			var vu := [false]
			t.pressed.connect(func() -> void: vu[0] = true)
			await _clique(t.get_global_rect().get_center())
			Lecture.coupes(ui, coupes)
			tout += 1
			if not vu[0]:
				muets.append("%s : %s" % [nom, qui])
			k += 1
	_verifie("aucun texte n'est coupé %s" % [coupes], coupes.is_empty())
	ui.maison()
	salon.partie.tresors = {}
	while ui._mots.ouvert():
		ui._mots.passe()
	print("      ", tout, " boutons touchés", "" if muets.is_empty() else " ; muets : %s" % muets)
	_verifie("tous les boutons répondent", muets.is_empty() and tout > 60)


func _pages() -> void:
	var p: Partie = salon.partie
	salon.partie.pieces = 120
	salon.partie.affaires = Partie.new().affaires.duplicate()
	await _attend(0.7)
	await _touche("Sortir")
	await _touche("rond_magasin")
	await _touche("objet_jouets")
	await _touche("Souris")
	await _touche("Oui")
	_verifie("on achète la souris", p.a("souris") == 1 and p.pieces == 30)
	salon.ui._mots.passe()
	await _touche("Souris")
	_verifie("pas deux fois la même", p.pieces == 30 and p.a("souris") == 1)
	salon.ui._mots.passe()
	await _touche("retour")
	await _touche("objet_chansons")
	await _touche("Boîte")
	_verifie("on n'achète pas sans sous", p.a("musique") == 0 and salon.ui._mots.ouvert())
	salon.ui.maison()
	salon.ui._mots.passe()
	await _attend(0.5)
	await _touche("Affaires")
	await _touche("Horloge")
	await _touche("chiffres")
	_verifie("on change d'horloge", not p.ronde)
	salon.ui._mots.passe()
	for k in 3:
		salon.ui.recule()
	await _attend(0.7)
	_verifie("la touche retour ramène à la maison", not salon.ui.recule())
	await _touche("Affaires")
	await _touche("Jouets")
	await _touche("Balle")
	await _attend(0.8)
	_verifie("on sort la balle", salon.objets.sorti == "balle" and salon.ui.avec)
	await _touche("ranger")
	_verifie("on la range", salon.objets.sorti == "" and chat.plumeau == Vector3.INF)
	salon.ui.maison()
	await _attend(0.7)


## Au sol, le poignet ne se casse jamais vers l'arrière, et le coude plie toujours du même côté.
func _poignets() -> void:
	var co: Corps = chat.allure.corps
	var pese := 0
	var casse := 0
	var envers := 0
	var pire := {}
	for t in 30 * 200:
		if t % 1200 == 300:
			salon.partie.ventre = 0.1
			salon.partie.soif = 0.1
			salon.sort_objet(["eau", "croquettes", "balle"][int(t / 1200.0) % 3])
		if t % 1200 == 1000:  # et il s'étire
			chat.oublie()
			chat._plan.append(Envies.pose("etire", 0.4, 4.0))
		await get_tree().process_frame
		if chat.etat in Chat.PAR_COUCHE:  # les pattes sont repliées sous lui
			continue
		for k in 2:
			# une patte en l'air, elle, se plie comme elle veut
			if co.libres[k] > 0.01 or chat.allure._etat[k] == Allure.LEVEE:
				continue
			var c := 16 + 10 * k
			var haut := co.lieu[c + 2] - co.lieu[c + 1]
			var bras := (co.lieu[c + 3] - co.lieu[c + 2]).normalized()
			var main := (co.lieu[c + 4] - co.lieu[c + 3]).normalized()
			var h := haut.cross(bras).normalized()
			var angle := rad_to_deg(asin(clampf(-bras.cross(main).dot(h), -1, 1)))
			pese += 1
			casse += int(angle > 8.0)
			envers += int(h.dot(Vector3.LEFT) < 0.0)
			pire[chat.etat] = maxf(pire.get(chat.etat, -99.0), snappedf(angle, 0.1))
	print("      poignets : %d sur %d, au pire " % [casse, pese], pire)
	_verifie("ses poignets ne se cassent pas vers l'arrière", pese > 3000 and casse < pese * 0.01)
	_verifie("ses coudes plient dans le bon sens", envers == 0)
	for e: String in ["mange", "etire"]:
		_verifie("même en posture « %s »" % e, pire.get(e, 99.0) < 8.0)


## On lance la balle : elle roule, reste dans la pièce, et il court après.
func _balle() -> void:
	salon.sort_objet("balle")
	await _attend(2.0)
	var o: Objets = salon.objets
	var prise := false
	var bouge := 0.0
	var court := false
	var dehors := false
	for n in 5:
		_appuie(_point(o._pos), true)
		prise = prise or o.tient()
		var c := _point(o._pos)
		for i in 8:
			c += Vector2(18, -26) * (1.0 if n % 2 == 0 else -0.6)
			_glisse(c, Vector2(18, -26))
			await get_tree().process_frame
		_appuie(c, false)
		var de := o._pos
		for i in 30 * 6:
			await get_tree().process_frame
			bouge = maxf(bouge, o._pos.distance_to(de))
			court = court or chat.etat in ["marche", "tapi", "saut"]
			var p := Vector2(o._pos.x, o._pos.z)
			var perdue := not o._pos.is_finite() or Lieux.meubles(p) < -0.02 or o._pos.y < 0.0
			if perdue and not dehors:
				print("      perdue : ", o._pos, " ", Lieux.meubles(p), " ", chat.etat)
			dehors = dehors or perdue
	_verifie("on attrape la balle", prise)
	_verifie("elle part", bouge > 0.25)
	_verifie("elle reste dans la pièce", not dehors)
	_verifie("il lui court après", court)
	print(
		"      ",
		chat.jeu.coups,
		" coups de patte, ",
		chat.jeu.prises,
		" prises, ",
		chat.jeu.vus.keys()
	)
	_verifie("il joue vraiment avec", chat.jeu.vus.size() >= 5 and chat.jeu.prises > 0)
	salon.range_objet()
	await _attend(1.0)
	_verifie("rangée, il ne tient plus rien", o.dans == "" and not chat.allure.prise.tient(0))


## Le doigt posé sur lui le soulève ; il pend, se blottit, et retombe toujours sur ses pattes.
## On vise ce qu'on voit à l'image : un point de l'image, ou un endroit de la pièce.
func _porter() -> void:
	var p := chat.porter
	for but: Array in [
		[Vector2(0.5, 0.42), 3.6, ""],
		[Vector3(1.44, 0.80, -0.02), 3.4, "fauteuil"],
		[Vector3(1.30, 0.95, -1.70), 4.4, "buffet"],
		[Vector2(0.3, 0.9), 2.0, ""]
	]:
		print("   -- ", "sur : " + (but[2] if but[2] else "le sol"))
		await _attend_que(p.peut, 4.0)
		await _attend(1.2)
		var d := _point(chat._pres("dos3", Vector3(0, -0.04, 0)))
		_appuie(d, true)
		await _attend(0.7)
		_verifie("on l'attrape", p.actif)
		var vus := {}
		var bas := INF
		var ecart := 0.0
		var saccade := 0.0
		var hier := p.ici
		var elan := Vector3.ZERO
		var vers := Vector2.ZERO
		var n := int(but[1] * 30.0)
		var q := d
		for i in n:
			if but[0] is Vector3:  # la vue le suit : le doigt suit le meuble
				vers = _point(but[0])
				q = q.lerp(vers, 0.10)
			else:
				vers = salon.ui.depuis_piece(but[0] * salon.ui.cadre.size)
				q = d.lerp(vers, smoothstep(0.0, 18.0, i))
			_glisse(q, Vector2.ONE * 4.0)
			await get_tree().process_frame
			vus[chat.etat] = true
			for c: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
				bas = minf(bas, chat._os(c).y)
			var v := (p.ici - hier) * 30.0
			hier = p.ici
			saccade = maxf(saccade, (v - elan).length())
			elan = v
			if i == n - 1:
				var ici: Vector2 = salon.ui.depuis_piece(salon.camera.unproject_position(p.ici))
				ecart = ici.distance_to(q) / salon.ui.cadre.size.x
		print(
			(
				"      %s, au plus bas %.3f, à %.2f du doigt, saccade %.2f, étage %d"
				% [vus.keys(), bas, ecart, saccade, p.etage]
			)
		)
		_verifie("ses pattes ne passent pas sous le sol", bas > -0.010)
		_verifie("au-dessus du bon endroit", Lieux.nom_de(p.etage) == but[2])
		if but[0] is Vector2 and but[1] > 3.0:
			_verifie("il se blottit", vus.has("blotti"))
			_verifie("il suit le doigt", ecart < 0.12)
		_appuie(vers, false)
		_verifie("on le lâche", await _attend_que(func() -> bool: return not p.actif, 1.2))
		var debout := func() -> bool: return not chat.cascade.actif() and not chat.allure.porte
		_verifie("il se relève tout seul", await _attend_que(debout, 3.0))
		await _attend(0.4)
		print("      posé : ", chat.etat, " étage ", chat.etage, " à ", chat.position)
		_verifie(
			"il retombe sur ses pattes",
			chat.allure.saut <= 0.0 and Lieux.nom_de(chat.etage) == but[2]
		)
		var h: float = Lieux.hauteur(chat.etage, chat.position)
		_verifie("à la bonne hauteur", absf(chat.position.y - h) < 0.03)
		_verifie("bien droit", chat.modele.transform.is_equal_approx(Transform3D.IDENTITY))


## Un doigt de chair : il s'écrase en se posant (glisse, en points), puis il tremble.
func _pose_un_doigt(d: Vector2, glisse: Vector2, dure: float) -> void:
	_appuie(d, true)
	var ici := d
	for i in int(dure * 30.0):
		await get_tree().process_frame
		var veut := d + glisse * smoothstep(0.0, 5.0, i) + Vector2(sin(i * 1.7), cos(i * 2.3)) * 4.0
		_glisse(veut, veut - ici)
		ici = veut


## Tout ce qu'un vrai doigt peut faire de travers : on l'attrape quand même, et jamais par erreur.
func _prises() -> void:
	var p := chat.porter
	salon.range_objet()
	chat.automatique = false
	salon.duo.autre().automatique = false  # il viendrait s'asseoir devant : le doigt le toucherait
	Duo.met(salon.duo.autre(), "couche", chat.lieux.accessible(Vector3(-1.3, 0, -0.8)), 0.0)
	for essai: Array in [
		["le doigt s'écrase d'un millimètre", Vector2(16, 6), 0.75],
		["le doigt s'écrase de deux millimètres", Vector2(-26, 16), 0.95],
		["le pouce roule de trois millimètres", Vector2(30, 34), 0.95]
	]:
		await _attend_que(p.peut, 4.0)
		await _attend(1.0)
		var d := _point(chat._pres("dos3", Vector3(0, -0.04, 0)))
		await _pose_un_doigt(d, essai[1], essai[2])
		_verifie("on l'attrape : " + essai[0], p.actif)
		_appuie(d, false)
		await _attend(1.4)
	# d'abord on le caresse, puis on garde la main posée sur lui
	var c := _point(chat._pres("dos3", Vector3(0, -0.04, 0)))
	_appuie(c, true)
	for i in 45:
		_glisse(c + Vector2(sin(i * 0.35) * 60.0, 0), Vector2.ONE * 6.0)
		await get_tree().process_frame
		if p.actif:
			break
	_verifie("une caresse reste une caresse", not p.actif)
	for i in 40:
		_glisse(c + Vector2(sin(i * 1.7), cos(i * 2.3)) * 3.0, Vector2.ONE)
		await get_tree().process_frame
	_verifie("puis la main se pose : on le prend", p.actif)
	_appuie(c, false)
	await _attend(1.4)
	# une caresse très lente n'est pas une prise
	c = _point(chat._pres("dos2", Vector3(0, -0.04, 0)))
	_appuie(c, true)
	for i in 60:
		_glisse(c + Vector2(i * 2.6 - 78.0, 0), Vector2(2.6, 0))
		await get_tree().process_frame
	_verifie("une caresse très lente non plus", not p.actif)
	_appuie(c, false)
	await _attend(0.6)
	# un petit coup sur le tapis, avec un doigt qui glisse un peu : il vient quand même
	chat._plan.clear()
	if salon.duo.deux():  # l'autre dort au fauteuil : c'est bien le tapis qu'on touche
		var f := Lieux.tire("fauteuil")
		Duo.met(salon.duo.autre(), "rond", f.contre, f.cap, f.etage)
	var tapis := _point(chat.position + Vector3(0.26, 0.0, 0.1) * chat.taille)
	await _pose_un_doigt(tapis, Vector2(14, 12), 0.2)
	_appuie(tapis, false)
	_verifie("un petit coup l'appelle", salon.effets.marque.visible)
	await _attend(1.0)
	await _maladresses()
	await _hors_de_portee()
	chat.automatique = true


func _sur_son_dos() -> Vector2:
	return _point(chat._pres("dos3", Vector3(0, -0.04, 0)))


func _maladresses() -> void:
	var p := chat.porter
	await _attend_que(p.peut, 4.0)
	# la caresse finit à côté de lui et s'y arrête : on ne le prend pas
	var d := _sur_son_dos()
	_appuie(d, true)
	for i in 40:
		_glisse(d + Vector2(0, minf(i * 40.0, 420.0)), Vector2(0, 40))
		await get_tree().process_frame
	_verifie("une caresse finie à côté n'est pas une prise", not p.actif)
	_appuie(d, false)
	await _attend(0.4)
	# la paume traîne au bord de l'écran
	var bord: Vector2 = salon.ui.cadre.position + Vector2(12, 700)
	_appuie(bord, true, 3)
	await _attend(0.6)
	await _pose_un_doigt(_sur_son_dos(), Vector2(14, 8), 0.8)
	_verifie("la paume au bord ne gêne pas", p.actif)
	_appuie(bord, false, 3)
	await _attend(0.3)
	_verifie("la paume se lève, il reste dans les bras", p.actif)
	_appuie(d, false)
	_verifie("le doigt se lève, on le pose", not p.actif)
	await _attend(1.4)
	# le même geste une seconde fois, sans lever la paume
	_appuie(bord, true, 3)
	await _attend(0.6)
	for tour in 2:
		await _attend_que(p.peut, 4.0)
		await _pose_un_doigt(_sur_son_dos(), Vector2(8, 8), 0.8)
		_verifie("la paume reste posée, prise %d" % (tour + 1), p.actif)
		_appuie(d, false)
		await _attend(1.4)
	_appuie(bord, false, 3)
	# pincer pour s'approcher marche toujours
	var avant: float = salon._recul_voulu
	var c: Vector2 = salon.ui.cadre.position + salon.ui.cadre.size * 0.5
	_appuie(c - Vector2(100, 0), true, 0)
	_appuie(c + Vector2(100, 0), true, 1)
	for i in 15:
		_glisse(c - Vector2(100 + i * 8, 0), Vector2(-8, 0), 0)
		_glisse(c + Vector2(100 + i * 8, 0), Vector2(8, 0), 1)
		await get_tree().process_frame
	_verifie("pincer approche la vue", salon._recul_voulu < avant - 0.05 and not p.actif)
	_appuie(c, false, 0)
	_appuie(c, false, 1)
	_verifie("tous les doigts sont levés", salon._mode == "" and salon._doigts.is_empty())
	salon._recul_voulu = avant
	await _attend(0.8)


func _dans_toutes_les_poses() -> void:
	var rates: Array[String] = []
	var poses := [
		"assis", "couche", "rond", "allonge", "etale", "pacha", "toilette", "etire", "ventre"
	]
	for nom: String in poses:
		await _attend_que(chat.porter.peut, 4.0)
		chat._plan.clear()
		chat.va(nom, 0.6)
		await _attend(1.0)
		await _pose_un_doigt(_sur_son_dos(), Vector2(18, 12), 0.8)
		if not chat.porter.actif:
			rates.append(nom)
		_appuie(Vector2.ZERO, false)
		await _attend(1.3)
	_verifie("on le prend dans %d poses %s" % [poses.size(), rates], rates.is_empty())


## Le plumeau à la main, ou depuis la maison : on le prend aussi, du même geste.
func _hors_de_portee() -> void:
	salon.sort_objet("plumeau")
	await _attend(0.6)
	await _attend_que(chat.porter.peut, 4.0)
	await _pose_un_doigt(_sur_son_dos(), Vector2(8, 8), 1.4)
	_verifie("le plumeau se range, et on le prend", chat.porter.actif and salon.objets.sorti == "")
	_appuie(Vector2.ZERO, false)
	await _attend(1.4)
	salon.ui.maison()
	await _attend(1.6)
	await _attend_que(chat.porter.peut, 4.0)
	await _pose_un_doigt(_sur_son_dos(), Vector2(8, 8), 0.9)
	_verifie("de loin, on le prend sans lever le doigt", chat.porter.actif)
	_appuie(Vector2.ZERO, false)
	_verifie("et on le repose", not chat.porter.actif)
	await _attend(1.4)
	# le téléphone a perdu un doigt en route : le suivant repart de zéro
	await _attend_que(chat.porter.peut, 4.0)
	await _pose_un_doigt(_sur_son_dos(), Vector2(8, 8), 0.8)
	await _pose_un_doigt(salon.ui.cadre.position + Vector2(200, 300), Vector2(8, 8), 0.3)
	_verifie("un doigt perdu ne bloque rien", not chat.porter.actif and salon._doigts.size() == 1)
	_appuie(Vector2.ZERO, false)
	await _attend(1.0)


## On pose un bol : il vient, mange, et son ventre se remplit.
func _repas() -> void:
	var p: Partie = salon.partie
	chat = salon.chat  # en jouant, le doigt a pu choisir l'autre
	for nom: String in ["croquettes", "eau"]:
		p.ventre = 0.2
		p.soif = 0.2
		var reste := p.a("croquettes")
		salon.sort_objet(nom)
		var pres := 99.0
		var fini := false
		for i in 30 * 70:
			await get_tree().process_frame
			if chat.mange():
				var m: Vector3 = chat.visage() - salon.objets._pos
				pres = minf(pres, Vector2(m.x, m.z).length())
			if salon.objets.niveau <= 0.0 or (nom == "eau" and p.soif >= 0.99):
				fini = true
				break
		print(
			(
				"      %s : visage à %.2f m du bol, ventre %.2f, soif %.2f"
				% [nom, pres, p.ventre, p.soif]
			)
		)
		_verifie("il finit son bol (%s)" % nom, fini and pres < 0.12)
		if nom == "croquettes":
			_verifie("il en reste une de moins", p.a("croquettes") == reste - 1 and p.ventre > 0.5)
		salon.range_objet()
		await _attend(1.0)
