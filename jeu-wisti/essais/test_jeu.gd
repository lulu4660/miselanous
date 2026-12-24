extends Node
## Test automatique : on joue avec Wisti comme le ferait un doigt, et on vérifie ses réactions.

var salon: Node3D
var chat: Chat
var echecs := 0


func _ready() -> void:
	DirAccess.remove_absolute("user://wisti.cfg")
	seed(4)
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false  # sans la scène des retrouvailles
	salon.chat.place(Vector3.ZERO, 0.35)
	chat = salon.chat
	await _attend(1.0)
	_verifie("%d postures" % Poses.TOUTES.size(), Poses.TOUTES.size() >= 14)
	_formes("au démarrage")
	await _caresses()
	await _camera()
	await _appel()
	await _jeu()
	await _vie_libre()
	_formes("après une vie de chat")
	await _retrouvailles()
	_sauvegarde()
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


## Peau et poils portent toujours la même forme, dès la première image.
func _formes(quand: String) -> void:
	var ok := chat._souples.size() == 2  # la peau, et ses mèches
	for m in chat._souples:
		for k in chat.FORMES.size():
			if m.visible and absf(m.get_blend_shape_value(k) - chat._poids[k]) > 0.001:
				ok = false
	_verifie("peau et poils ont la même forme " + quand, ok)


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	if not ok:
		echecs += 1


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
	return salon.camera.unproject_position(chat._os(os) + Vector3(0, haut, 0))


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
	var l: float = salon._lacet
	_appuie(Vector2(60, 60), true)
	for i in 10:
		_glisse(Vector2(60 + i * 10, 60), Vector2(10, 0))
	_appuie(Vector2(160, 60), false)
	# la vue rejoint le doigt en glissant, puis finit de s'arrêter toute seule
	await _attend(0.4)
	_verifie("on tourne autour de lui", absf(salon._lacet - l) > 0.1)
	await _attend(2.5)
	var pose: float = salon._lacet
	await _attend(0.5)
	_verifie("la vue s'arrête", absf(salon._lacet - pose) < 0.002)
	var r: float = salon._recul_voulu
	_appuie(Vector2(400, 300), true, 0)
	_appuie(Vector2(600, 300), true, 1)
	_glisse(Vector2(800, 300), Vector2(200, 0), 1)
	_appuie(Vector2(400, 300), false, 0)
	_appuie(Vector2(800, 300), false, 1)
	_verifie("on zoome à deux doigts", salon._recul_voulu < r)


## On touche le sol, puis un meuble : il y va, en contournant ce qui le gêne.
func _touche_du_doigt(but: Vector3) -> void:
	for i in 30 * 12:  # la caméra le suit : on attend que le but soit à l'écran
		var p: Vector2 = salon.camera.unproject_position(but)
		var dans: bool = get_viewport().get_visible_rect().grow(-40.0).has_point(p)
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
	salon._sauve()
	_verifie("pas de fête s'il vient de nous voir", not salon._charge())


func _appel() -> void:
	chat.plaisir = 0.0
	chat._caresse = 0.0
	salon._recul_voulu = 2.4
	await _attend(1.0)
	var but := Vector3(0.45, 0.0, 0.55)
	await _touche_du_doigt(but)
	var la := func() -> bool: return chat.position.distance_to(but) < 0.30
	_verifie("il vient où on touche le sol", await _attend_que(la, 14.0))
	chat.appelle(Lieux.FAUTEUIL, Vector3.ZERO)
	var perche := func() -> bool: return chat.etage == Lieux.FAUTEUIL and chat.allure.saut <= 0.0
	_verifie("il saute sur le fauteuil", await _attend_que(perche, 20.0))
	_verifie("il est posé dessus", absf(chat.position.y - 0.44) < 0.06)
	chat.appelle(Lieux.BUFFET, Vector3.ZERO)
	var buffet := func() -> bool: return chat.etage == Lieux.BUFFET and chat.allure.saut <= 0.0
	_verifie("il change de meuble", await _attend_que(buffet, 30.0))
	chat.appelle(Lieux.SOL, Vector3(0.1, 0, 0.3))
	var au_sol := func() -> bool: return chat.etage == Lieux.SOL and chat.position.y < 0.01
	_verifie("il redescend", await _attend_que(au_sol, 20.0))


func _jeu() -> void:
	salon.sort_plumeau(true)
	var vus := {}
	var c := Vector2(540, 1050)
	_appuie(c, true)
	for i in 30 * 40:
		_glisse(c + Vector2(sin(i * 0.05) * 260.0, cos(i * 0.08) * 90.0), Vector2.ZERO)
		vus[chat.etat] = true
		await get_tree().process_frame
	_appuie(c, false)
	print("      états en jouant : ", vus.keys())
	_verifie("il guette et bondit", vus.has("tapi") and vus.has("saut"))
	_verifie("il attrape le plumeau", vus.has("patte"))
	_verifie("ses pupilles s'arrondissent", chat._pupille > 0.7)
	salon.sort_plumeau(false)
	_verifie("plumeau rangé", chat.plumeau == Vector3.INF)


func _vie_libre() -> void:
	var vus := {}
	var pres := INF
	var etages := {}
	var marche := 0
	var longue := 0
	var duree := 0
	# il choisit lui-même quand grimper : une fois sur dix, il lui faut plus de 4 minutes
	while duree < 30 * 240 or (etages.size() < 2 and duree < 30 * 960):
		duree += 1
		marche = marche + 1 if chat.etat == "marche" else 0
		longue = maxi(longue, marche)
		vus[chat.etat] = true
		etages[chat.etage] = true
		if chat.etage == Lieux.SOL and chat.allure.saut <= 0.0:
			pres = minf(pres, Lieux.air(Vector2(chat.position.x, chat.position.z)))
		await get_tree().process_frame
	print("      en %d s : " % (duree / 30), vus.keys(), " au plus près d'un meuble %.2f m" % pres)
	_verifie("il vit sa vie", vus.size() >= 8)
	_verifie("il grimpe sur les meubles", etages.size() >= 2)
	_verifie("il arrive toujours où il va, sans tourner en rond", longue < 30 * 25)
	_verifie("il ne traverse aucun meuble", pres > 0.10 and chat.position.is_finite())


func _sauvegarde() -> void:
	salon._menu._b_son.pressed.emit()
	_verifie("on peut couper le son", AudioServer.is_bus_mute(0))
	salon._menu.son = true
	salon._menu.applique()
	salon._sauve()
	var a := chat.affection
	chat.affection = 0.0
	salon._charge()
	_verifie("il se souvient de toi", is_equal_approx(a, chat.affection) and a > 0.0)
