extends Node
## La vraie balade, jouée comme le ferait un doigt : la carte, la laisse, les rencontres, le retour.
## -- carte | conduite | rencontres | entiere

var salon: Node3D
var ui: Interface
var chat: Chat
var echecs := 0
var _serre := INF  ## le plus près qu'il soit passé d'un obstacle
var _saut := 0.0  ## le plus grand bond d'une image à l'autre
var _avant := Vector3.INF


func _ready() -> void:
	Partie.efface()
	Meteo.forcee = "soleil"
	preload("res://essais/test_mains.gd").ecran_du_telephone(get_window())
	seed(11 + int(OS.get_environment("GRAINE")))
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	ui = salon.ui
	chat = salon.chat
	chat._attendu = false
	ui._mots.passe_tout()
	await _attend(0.5)
	var quoi := OS.get_cmdline_user_args()
	if quoi.is_empty():
		quoi = ["carte", "conduite", "rencontres", "entiere"]
	for q in quoi:
		await call("_" + q)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	if not ok:
		echecs += 1


## Le milieu de son corps, tel qu'on le voit.
func _corps() -> Vector3:
	return (chat.visage() + chat.croupe()) * 0.5


## On surveille Wisti à chaque image.
func _image() -> void:
	await get_tree().process_frame
	if salon.promenade == null or chat.allure.saut > 0.0 or ui.rideau.ferme:
		_avant = Vector3.INF
		return
	var p := Vector2(chat.position.x, chat.position.z)
	if salon.promenade.mode != Promenade.FAIT:
		_serre = minf(_serre, salon.promenade.quartier.air(p))
	if _avant != Vector3.INF:
		var bond := _corps().distance_to(_avant)
		if bond > 0.09:
			print(
				(
					"      bond de %.2f m, %s, mode %d, à %s"
					% [bond, chat.etat, salon.promenade.mode, p]
				)
			)
		_saut = maxf(_saut, bond)
	_avant = _corps()


func _attend(t: float) -> void:
	for i in int(t * 30.0):
		await _image()


func _attend_que(ok: Callable, secondes: float) -> bool:
	for i in int(30.0 * secondes):
		if ok.call():
			return true
		await _image()
	return false


func _doigt(p: Vector2, bas: bool, qui := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = qui
	e.position = p
	e.pressed = bas
	get_viewport().push_input(e, true)


func _glisse(p: Vector2, rel := Vector2.ZERO, vite := Vector2.ZERO, qui := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = qui
	e.position = p
	e.relative = rel
	e.velocity = vite
	get_viewport().push_input(e, true)


func _souris(p: Vector2, bas: bool, bouge: bool) -> void:
	var e: InputEventMouse
	if bouge:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = bas
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if bas else 0
	get_viewport().push_input(e, true)


## Trace du doigt, de croisement en croisement.
func _trace(suite: Array) -> void:
	var c: Carte = ui.page()._carte
	var ou := func(p: Vector2) -> Vector2: return c.get_global_transform() * c.sur_carte(p)
	var ici: Vector2 = PlanQuartier.CROISEMENTS[0]
	_souris(ou.call(ici), true, false)
	var t := Trajet.new()
	for k: int in suite:
		for p in t.entre(ici, k):
			_souris(
				ou.call(p + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))), true, true
			)
			await get_tree().process_frame
		ici = PlanQuartier.CROISEMENTS[k]
	_souris(ou.call(ici), false, false)


func _touche(mot: String) -> bool:
	for t: Touche in ui.find_children("*", "Touche", true, false):
		if not t.is_visible_in_tree() or t.is_queued_for_deletion():
			continue
		var mots := ""
		for l: Label in t.find_children("*", "Label", true, false):
			mots += l.text + " "
		if mot in mots:
			var p := t.get_global_rect().get_center()
			for bas: bool in [true, false]:
				_souris(p, bas, false)
				await get_tree().process_frame
			return true
	return false


func _sors(suite: Array) -> void:
	ui.maison()
	await _attend(0.7)
	ui.ouvre_sortir()
	await _attend(0.4)
	await _touche("Balade")
	await _attend(0.5)
	await _trace(suite)
	await _attend(0.2)
	await _touche("Partir")
	for i in 400:  # le quartier se charge pour de vrai, le temps de l'essai ne compte pas
		if Quartier.pret():
			break
		OS.delay_msec(50)
		await get_tree().process_frame
	await _attend_que(func() -> bool: return salon.promenade != null and not ui.rideau.ferme, 8.0)


func _carte() -> void:
	ui.ouvre_sortir()
	await _attend(0.4)
	_verifie(
		"la page « Sortir » mène à la carte", await _touche("Balade") and ui.page() is PageCarte
	)
	await _attend(0.5)
	var page: PageCarte = ui.page()
	_verifie("sans chemin, on ne part pas", page._part.disabled)
	await _trace([1, 4, 6])
	var t: Trajet = page._trajet
	var bout := t.ou(t.points[-1]).distance_to(PlanQuartier.CROISEMENTS[6])
	_verifie("le trait suit le doigt (%.1f m du but)" % bout, bout < 1.6)
	_verifie("le trait reste sur les allées", t.longueur() < 26.0)
	await _touche("Effacer")
	_verifie("on peut l'effacer", t.vide())
	await _trace([1, 4, 5, 8, 18, 17, 16, 15, 14, 13, 12])
	_verifie("son souffle a une limite (%.0f m)" % t.total(), t.total() <= t.souffle + 0.01)
	_verifie("il en use presque tout", t.total() > t.souffle - 4.0)
	var c := t.complet()
	_verifie("le chemin revient à la maison", c[-1].distance_to(PlanQuartier.CROISEMENTS[0]) < 0.1)
	ui.retour()
	await _attend(0.5)
	_verifie("on peut renoncer", salon.promenade == null and ui.page() is PageSortir)


## Rien entre lui et ce que montre le doigt.
func _degage(p: Promenade) -> bool:
	var la := p._sous_le_doigt()
	for k in 12:
		var q := chat.position.lerp(la, (k + 1) / 12.0)
		if q.distance_to(chat.position) < 3.0 and p.quartier.air(Vector2(q.x, q.z)) < 0.30:
			return false
	return p._geste == "laisse"


func _conduite() -> void:
	await _sors([1, 4, 6])
	var p: Promenade = salon.promenade
	_verifie("on est dehors, Wisti en harnais", p != null and p._harnais.visible)
	p.rencontres.liste.clear()
	var de := chat.position
	await _attend(4.0)
	var fait := chat.position.distance_to(de)
	_verifie("il suit son chemin tout seul (%.1f m)" % fait, fait > 1.2)
	await _au_pouce(p)
	# le doigt posé sans glisser : il va vers ce que le doigt montre
	for essai: Array in [[0.75, 0.55, "à droite"], [0.25, 0.55, "à gauche"], [0.5, 0.1, "au loin"]]:
		var la: Vector2 = Vector2(essai[0], essai[1]) * ui.cadre.size
		_doigt(ui.depuis_piece(la), true)
		for k in 6:  # il passait juste là : c'était une caresse
			if p._geste == "laisse":
				break
			_doigt(ui.depuis_piece(la), false)
			await _attend(0.7)
			la.x += 0.1 * ui.cadre.size.x
			_doigt(ui.depuis_piece(la), true)
		for k in 10:  # une haie juste là : il s'arrêterait, c'est voulu ; on reprend plus loin
			if _degage(p):
				break
			_doigt(ui.depuis_piece(la), false)
			await _attend(1.5)
			if k > 0:  # et pas sur lui
				la.x = lerpf(la.x, ui.cadre.size.x * 0.75, 0.4)
			_doigt(ui.depuis_piece(la), true)
		await _attend(1.6)
		var but := p._sous_le_doigt()
		var cap := absf(angle_difference(chat.rotation.y, Chat._cap(chat.position, but)))
		_verifie(
			"doigt posé %s : il y va (cap %.2f, %.2f m/s)" % [essai[2], cap, chat.allure.vitesse],
			cap < 0.6
		)
		_doigt(ui.depuis_piece(la), false)
	await _attend(3.5)
	_verifie("le doigt levé, il reprend son chemin", p.mode in [Promenade.SUIT, Promenade.FAIT])
	# contre le muret : il ne le traverse pas, il le longe
	for biais: float in [0.0, 0.6]:
		_recommence(p, Vector3(2.0, 0, 10.4), PI)
		await _pousse(Vector2(biais, 1.0), 4.0)
		var autour := chat.position.x < -2.9 or chat.position.x > 6.9
		_verifie("le muret ne se traverse pas", chat.position.z > 9.6 or autour)
		if biais > 0.0:
			var long := absf(chat.position.x - 2.0)
			_verifie("de biais, il le longe (%.1f m)" % long, long > 1.2)
		_doigt(Vector2.ZERO, false)
	# un petit coup vers toi
	await _attend(1.0)
	var ou := ui.depuis_piece(Vector2(0.5, 0.2) * ui.cadre.size)
	_doigt(ou, true)
	for i in 4:
		ou += Vector2(0, 44)
		_glisse(ou, Vector2(0, 40), Vector2(0, 1400))
		await get_tree().process_frame
	_doigt(ou, false)
	await _attend(0.8)
	_verifie("un coup sec, et il te regarde", p.mode == Promenade.FAIT and chat._t_regard > 0.0)
	# une caresse
	await _attend(3.0)
	chat.allure.stoppe()
	_doigt(ui.depuis_piece(salon.camera.unproject_position(chat._os("dos2"))), true)
	_verifie("on peut le caresser", p._geste == "caresse")
	for i in 60:
		_glisse(
			(
				ui.depuis_piece(salon.camera.unproject_position(chat._os("dos2")))
				+ Vector2(sin(i * 0.4) * 30.0, 0)
			)
		)
		await _image()
	_verifie("et il ronronne", chat.plaisir > 0.05)
	_doigt(Vector2.ZERO, false)
	# deux doigts : la caméra s'approche, et il ne reste pas « tenu »
	var ici := ui.depuis_piece(Vector2(0.3, 0.1) * ui.cadre.size)
	var zoom := p._zoom
	chat.oublie()
	p._change(Promenade.SUIT)
	_doigt(ici, true)
	_doigt(ici + Vector2(200, 0), true, 1)
	for i in 5:
		_glisse(ici + Vector2(200 + 40 * i, 0), Vector2(40, 0), Vector2.ZERO, 1)
	_doigt(ici, false)
	_doigt(ici, false, 1)
	_verifie("on zoome à deux doigts", p._zoom < zoom - 0.1 and p.mode == Promenade.SUIT)
	_doigt(ici, true)
	_verifie("un doigt le tient", p.tenu())
	salon.notification(NOTIFICATION_APPLICATION_PAUSED)
	salon.notification(NOTIFICATION_APPLICATION_RESUMED)
	_verifie("un appel ne laisse pas de doigt fantôme", p._doigts.is_empty() and not p.tenu())
	_verifie("jamais dans un obstacle (%.2f m)" % _serre, _serre > 0.10)
	_verifie("jamais de bond (%.3f m par image)" % _saut, _saut < 0.09)
	await _rentre()


## Le remet là, prêt à partir, la caméra derrière lui.
func _recommence(p: Promenade, ou: Vector3, cap: float) -> void:
	chat.oublie()
	chat.automatique = false
	p._lance = 0.0
	p._change(Promenade.SUIT)
	chat.va("debout")
	chat.place(ou, cap)
	_avant = Vector3.INF
	p._filme(0.0)


## Le pouce se pose en bas de l'image, et glisse : x à droite, y devant, 1 au bord du rond.
func _pousse(vers: Vector2, duree: float, releve := Callable()) -> void:
	var de := Vector2(0.5, 0.88) * ui.cadre.size
	if salon.promenade._geste == "":
		_doigt(ui.depuis_piece(de), true)
	var a: Vector2 = salon.promenade._doigt
	var b := de + Vector2(vers.x, -vers.y) * Manche.R
	for i in int(duree * 30.0):
		var q := a.lerp(b, minf((i + 1) / 4.0, 1.0))
		if i < 4:
			_glisse(ui.depuis_piece(q))
		await _image()
		if releve.is_valid():
			releve.call(i / 30.0)


## La conduite, chiffrée : le temps de réponse, la tenue de la ligne, les virages, le demi-tour.
func _au_pouce(p: Promenade) -> void:
	_recommence(p, Vector3(-3.0, 0, 11.6), PI * 0.5)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await _attend(1.0)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	var m := {part = -1.0, vite = 0.0, caps = [], vues = [], tourne = -1.0}
	var vue := func() -> float: return atan2(-salon.camera.basis.z.x, -salon.camera.basis.z.z)
	await _pousse(
		Vector2(0, 1),
		5.0,
		func(t: float) -> void:
			if m.part < 0.0 and chat.allure.vitesse > 0.25:
				m.part = t
			if t > 1.5:
				m.vite = maxf(m.vite, chat.allure.vitesse)
				m.caps.append(chat.rotation.y)
				m.vues.append(vue.call())
	)
	var ecart := 0.0
	for c: float in m.caps:
		ecart = maxf(ecart, absf(angle_difference(c, m.caps[0])))
	_verifie("il part tout de suite (%.2f s)" % m.part, m.part >= 0.0 and m.part < 0.55)
	_verifie("devant, il trottine (%.2f m/s)" % m.vite, m.vite > 1.0)
	_verifie("il tient sa ligne (%.2f rad)" % ecart, ecart < 0.30)
	for essai: Array in [[Vector2(1, 0.1), "à droite", 0.9], [Vector2(-1, 0.1), "à gauche", 1.5]]:
		m.tourne = -1.0
		var de := chat.position
		await _pousse(
			essai[0],
			2.2,
			func(t: float) -> void:
				var but := p._dans_le_monde(essai[0])
				if m.tourne < 0.0 and absf(angle_difference(chat.rotation.y, but)) < 0.35:
					m.tourne = t
		)
		_verifie(
			"il tourne %s (%.2f s)" % [essai[1], m.tourne], m.tourne >= 0.0 and m.tourne < essai[2]
		)
		_verifie("sans s'arrêter (%.1f m)" % chat.position.distance_to(de), _loin_de(de) > 0.7)
	m.tourne = -1.0
	var recule := Vector2(0, -1)
	await _pousse(
		recule,
		2.6,
		func(t: float) -> void:
			var but := p._dans_le_monde(recule)
			if m.tourne < 0.0 and absf(angle_difference(chat.rotation.y, but)) < 0.4:
				m.tourne = t
	)
	_verifie("il revient vers toi (%.2f s)" % m.tourne, m.tourne >= 0.0 and m.tourne < 1.9)
	var elan := chat.allure.vitesse
	var de := chat.position
	_doigt(Vector2.ZERO, false)
	var freine := 0.0
	for i in 40:
		var v := chat.allure.vitesse
		await _image()
		freine = maxf(freine, (v - chat.allure.vitesse) * 30.0)
	_verifie(
		"lâché à %.2f m/s, il finit son élan (%.2f m)" % [elan, _loin_de(de)], _loin_de(de) > 0.2
	)
	_verifie("sans piler (%.1f m/s²)" % freine, freine < 4.5)
	await _pousse(Vector2(0, 1.5), 3.0)
	_verifie("à fond, il court (%.2f m/s)" % chat.allure.vitesse, chat.allure.vitesse > 1.5)
	await _pousse(Vector2(0, 0.35), 2.0)
	_verifie("tout doux, il flâne (%.2f m/s)" % chat.allure.vitesse, chat.allure.vitesse < 0.75)
	await _pousse(Vector2.ZERO, 1.2)
	_verifie("au milieu, il s'arrête", chat.allure.vitesse < 0.05)
	_doigt(Vector2.ZERO, false)


func _loin_de(p: Vector3) -> float:
	return chat.position.distance_to(p)


func _rencontres() -> void:
	await _sors([1, 4, 6])
	var p: Promenade = salon.promenade
	var lieux := PlanQuartier.LIEUX.duplicate()
	lieux.append(["tresor", PlanQuartier.TRESORS[0]])
	var faites := {}
	for l: Array in lieux:
		if faites.has(l[0]):
			continue
		faites[l[0]] = true
		for r in p.rencontres.liste:
			r.fait = true
		var r := {quoi = l[0], ou = l[1], vu = true, fait = false, contient = "plume"}
		p.rencontres.installe(r)
		p.rencontres.liste = [r] as Array[Dictionary]
		chat.oublie()
		chat.automatique = false
		chat.va("debout")
		chat.place(p.sur_terre(Vector3(l[1].x, 0, l[1].y) + Vector3(-1.4, 0, 1.2)), 2.3)
		_avant = Vector3.INF
		p._change(Promenade.SUIT)
		p._t_pause = 99.0
		p._i = 0
		p.trajet = PackedVector2Array([l[1], l[1] + Vector2(0.3, 0.3), l[1] + Vector2(3, 3)])
		var vus := {}
		var debut := p._t
		await _attend_que(func() -> bool: return r.fait, 12.0)
		var commence := p._t - debut
		var finit := await _attend_que(
			func() -> bool:
				vus[chat.etat] = true
				return p.mode != Promenade.FAIT,
			60.0
		)
		var ici := Vector2(chat.position.x, chat.position.z)
		_verifie(
			(
				"%s : %.0f s, puis %.0f s ; %s ; à %.1f m"
				% [
					l[0],
					commence,
					p._t - debut - commence,
					" ".join(PackedStringArray(vus.keys())),
					ici.distance_to(l[1])
				]
			),
			r.fait and finit and p.quartier.air(ici) > 0.10
		)
	_verifie("trésor trouvé et gardé", int(salon.partie.tresors.get("plume", 0)) == 1)
	_verifie("rencontres notées", p.bilan.rencontres.size() >= 9)
	await _rentre()


func _rentre() -> void:
	var p: Promenade = salon.promenade
	p.rencontres.liste.clear()
	ui.recule()
	await _attend(0.3)
	_verifie("la touche retour demande s'il faut rentrer", ui._mots.ouvert())
	await _touche("Oui")
	chat.place(Vector3(-3, 0, 11.6), 0.0)
	_avant = Vector3.INF
	var la := await _attend_que(func() -> bool: return salon.promenade == null, 25.0)
	await _attend(1.5)
	_verifie("il rentre", la and salon.piece.visible and ui.page() is PageCarnet)
	_verifie(
		"sans son harnais", not chat._souples.any(_est_harnais) and not Lieux.dehors.is_valid()
	)
	await _touche("belle balade")
	await _attend(0.6)
	_verifie("puis la maison", ui.page() is PageMaison and salon.partie.balades > 0)


static func _est_harnais(m: Node) -> bool:
	return m is Harnais


func _entiere() -> void:
	await _sors([1, 3, 10, 11, 7, 6, 4])
	var p: Promenade = salon.promenade
	var long := 0.0
	for i in p.trajet.size() - 1:
		long += p.trajet[i].distance_to(p.trajet[i + 1])
	var de := p._t
	_serre = INF
	_saut = 0.0
	var b: Dictionary = p.bilan
	var la := await _attend_que(func() -> bool: return salon.promenade == null, 420.0)
	_verifie(
		(
			"la balade va au bout : %.0f m prévus, %.0f m faits en %.0f s ; %s ; %s ; %d pièces"
			% [long, b.metres, b.temps - de, b.rencontres, b.tresors, b.pieces]
		),
		la and b.metres > long * 0.8
	)
	_verifie("il rapporte toujours quelque chose", b.tresors.size() > 0)
	_verifie("jamais dans un obstacle (%.2f m)" % _serre, _serre > 0.10)
	_verifie("jamais de bond (%.3f m par image)" % _saut, _saut < 0.09)
	await _attend(1.5)
	_verifie("le carnet s'ouvre", ui.page() is PageCarnet)
	var q := Partie.new()
	q.charge()
	_verifie("tout est gardé", q.balades == 1 and q.tresors.size() == salon.partie.tresors.size())
