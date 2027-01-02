extends "res://essais/test_deux.gd"
## Leur vie à eux : la chatière dans les deux sens, l'appel, la prise au passage, la sauvegarde, ce
## qu'ils ont fait pendant une absence, et les nouvelles envoyées au téléphone.
## godot --headless --fixed-fps 30 --path . res://essais/test_vie.tscn -- chatiere
## parties : meteo visiteurs envies chatiere appel lieux absence nouvelles anciennes longtemps

const CELLES_CI := [
	"meteo",
	"visiteurs",
	"envies",
	"chatiere",
	"appel",
	"lieux",
	"absence",
	"nouvelles",
	"anciennes",
	"longtemps"
]

var allees: Allees


func _ready() -> void:
	Partie.efface()
	ecran_du_telephone(get_window())
	Meteo.forcee = "soleil"
	if not Duo.possible():
		print("ECHECS 0 (Bibou n'est pas là : sa robe est hors du dépôt)")
		get_tree().quit()
		return
	await _ouvre_le_salon()
	var quoi := OS.get_cmdline_user_args()
	for q in CELLES_CI if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		if q in CELLES_CI:
			await call("_" + q)
		else:
			_verifie("partie inconnue : %s" % q, false)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _ouvre_le_salon() -> void:
	await super()
	allees = salon.maison.allees
	for c in allees.tous:  # c'est l'essai qui décide
		allees._t[c.qui] = 9999.0


func _attend(quoi: Callable, secondes: float) -> bool:
	for i in int(secondes * 30.0):
		if quoi.call():
			return true
		await get_tree().process_frame
	return false


func _autre() -> Chat:
	var c := allees.l_autre()
	return c


func _dedans(c: Chat) -> bool:
	return c.etage != Lieux.SOL or Lieux.meubles(Vector2(c.position.x, c.position.z)) > -0.03


## Réveillé, par terre, et le passage libre.
func _pret(c: Chat) -> void:
	await _attend(func() -> bool: return not allees.en_travers(), 15)
	c.oublie()
	Duo.met(c, "assis", c.lieux.accessible(Lieux.centre()), 0.0)
	await _images(5)


## Il sort, on ne le voit plus, puis il rentre de lui-même.
func _chatiere() -> void:
	_verifie("il y a une chatière", not Sorties.la_chatiere(salon.partie.foyer.ici()).is_empty())
	for tour in 3:
		var c := _autre()
		await _pret(c)
		allees.envoie(c)
		_verifie(
			"%s sort (%d)" % [c.qui, tour], await _attend(func() -> bool: return not c.visible, 60)
		)
		_verifie("on ne compte plus que l'autre", duo.chats.size() == 1 and not duo.deux())
		_verifie("il est au jardin", allees.dehors[c.qui] and allees.absent() == c)
		_verifie("l'autre est seul", salon.chat.compagnon == null)
		await _images(90)
		allees._t[c.qui] = 0.0
		_verifie("%s rentre" % c.qui, await _attend(func() -> bool: return allees.est_la(c), 30))
		await _images(150)
		_verifie("ils sont deux", duo.chats.size() == 2 and salon.chat.compagnon == c and c.visible)
		_verifie("il est bien dans la pièce", _dedans(c))
		salon.occupe_toi_de(c)
		await _images(10)
	var c := _autre()  # on le prend au beau milieu du passage
	await _pret(c)
	allees.envoie(c)
	await _attend(func() -> bool: return allees._qui == c and c.allure.passage, 30)
	await _images(6)
	c.oublie()
	await _images(20)
	_verifie("interrompu, il n'est pas dans le mur", allees._qui == null and not c.allure.passage)
	await _images(120)
	_verifie("et il est toujours là", c.visible and _dedans(c))


## On l'appelle par son petit portrait : il arrive, et c'est de lui qu'on s'occupe.
func _appel() -> void:
	var c := _autre()
	await _pret(c)
	allees.envoie(c)
	await _attend(func() -> bool: return not c.visible, 30)
	salon.ui.change_de_chat()
	_verifie("appelé, il arrive", await _attend(func() -> bool: return salon.chat == c, 30))
	await _pret(salon.chat)
	await _pret(_autre())
	allees.touchee()
	_verifie(
		"la chatière touchée, l'un des deux sort",
		await _attend(func() -> bool: return allees.absent() != null, 40)
	)
	allees.touchee()
	_verifie(
		"touchée encore, il rentre", await _attend(func() -> bool: return not allees.absent(), 40)
	)


## On passe au jardin : on y retrouve celui qui y était.
func _lieux() -> void:
	var c := _autre()
	await _pret(c)
	allees.envoie(c)
	await _attend(func() -> bool: return not c.visible, 30)
	var jardin := -1
	for i in salon.partie.foyer.pieces.size():
		if salon.partie.foyer.pieces[i].genre == Foyer.JARDIN:
			jardin = i
	_verifie("il y a un jardin", jardin >= 0)
	salon.maison.va_dans(jardin)
	await _images(150)
	_verifie("au jardin, il est là", c.visible and allees.est_la(c))
	_verifie("celui qui m'accompagne aussi", salon.chat.visible and allees.est_la(salon.chat))
	salon.maison.va_dans(0)
	await _images(150)
	_verifie("de retour, il en reste au moins un", salon.chat.visible and duo.chats.size() >= 1)
	for k in 2:  # la vie, vite : tout doit tenir
		for i in 40:
			for d in allees.tous:
				allees._t[d.qui] = minf(allees._t[d.qui], 2.0)
			await _images(45)
			if not salon.chat.visible or duo.chats.is_empty():
				_verifie("toujours quelqu'un avec moi", false)
				return
		salon.maison.va_dans(jardin)
		await _images(120)
	_verifie("toujours quelqu'un avec moi", true)


## Dix heures sans nous : une histoire, des besoins, un journal.
func _absence() -> void:
	var c := _autre()
	await _pret(c)
	allees.envoie(c)
	await _attend(func() -> bool: return not c.visible, 30)
	salon.sauve()
	var p := Partie.new()
	_verifie("on garde qui est dehors", p.charge() and p.dehors.get(c.qui) == true)
	var f := ConfigFile.new()
	f.load(Partie.CHEMIN)
	f.set_value("wisti", "vu", Time.get_unix_time_from_system() - 10.0 * 3600.0)
	f.set_value("moments", "dernier_jour", Time.get_date_string_from_system())
	f.save(Partie.CHEMIN)
	await _ouvre_le_salon()
	await _images(20)
	_verifie("le journal est écrit", salon.partie.journal.size() >= 2)
	_verifie("il s'ouvre au retour", salon.ui.page() is PageJournal)
	_verifie("ils ont eu faim", salon.partie.besoins.wisti.ventre < 0.3)
	for i in 4:
		if salon.ui.page() is PageJournal:
			salon.ui.page()._tourne(1)
			await _images(15)
	_verifie("puis on les retrouve", salon.ui.a_la_maison())
	_verifie("l'un des deux est là", salon.chat.visible and allees.est_la(salon.chat))
	salon._parti = Time.get_unix_time_from_system() - 5.0 * 3600.0
	salon.notification(NOTIFICATION_APPLICATION_RESUMED)
	await _images(400)
	_verifie("sortie de veille", salon.chat.visible and duo.chats.size() >= 1)
	for page: Variant in [PageFiche, PageJournal, PageInfos]:
		salon.ui.va(page.new.bind(salon.ui))
		await _images(20)
		salon.ui.retour()
		await _images(20)


## Cinq minutes de va-et-vient sans y toucher, dans une maison pleine puis au jardin.
func _longtemps() -> void:
	salon.ui.maison()
	var passages := [0, 0]
	allees.passe.connect(func(_c: Chat, sort: bool) -> void: passages[int(sort)] += 1)
	for c in allees.tous:
		c.automatique = true
	for lieu in 2:
		if lieu == 1:
			salon.maison.va_dans(salon.partie.foyer.rang("jardin"))
		var bloque := 0
		for t in 30 * 150:
			await get_tree().process_frame
			for c in allees.tous:
				allees._t[c.qui] = minf(allees._t[c.qui], 22.0)
			bloque = bloque + 1 if allees.en_travers() else 0
			if bloque > 30 * 14:
				_verifie("personne ne reste coincé dans la chatière", false)
				return
		_verifie("ils vont et viennent %s" % str(passages), passages[0] >= 1 and passages[1] >= 1)
		passages.fill(0)
	_verifie("toujours l'un des deux avec moi", salon.chat.visible)


func _nouvelles() -> void:
	var p: Partie = salon.partie
	var t0 := Time.get_unix_time_from_system()
	for tour in 200:
		var t := t0 + tour * 5333.0
		var l := Nouvelles.a_venir(p, true, t)
		var avant := t
		for n in l:
			var h := Chronique.heure(n.quand)
			if h < 8.5 or h > 22.0 or n.quand - avant < 2.0 * 3600.0 - 1.0 or n.mots == "":
				_verifie("nouvelle mal placée : %s" % n, false)
				return
			avant = n.quand
		var a := Chronique.new(p, true).ecrit(t, t + 40000.0)
		var b := Chronique.new(p, true).ecrit(t, t + 90000.0).slice(0, a.size())
		if str(a) != str(b) or l.size() < 4 or l.size() > 10:
			_verifie("la même histoire, lue plus tôt (%d nouvelles)" % l.size(), false)
			return
		if a.any(func(e: Dictionary) -> bool: return "{" in e.mots or not Ui.image_de(e.image)):
			_verifie("tout est écrit et dessiné", false)
			return
	_verifie("les nouvelles arrivent à de bonnes heures", true)


## Les parties d'avant n'avaient pas de chatière : elle est percée une fois, sans rien abîmer.
func _anciennes() -> void:
	var p := Partie.new()
	Foyer.depart = Foyer.salon_d_avant()
	p = Partie.new()
	var avant: int = p.foyer.pieces[0].objets.size()
	p.foyer.perce_la_chatiere()
	_verifie(
		"une chatière dans l'ancien salon", not Sorties.la_chatiere(p.foyer.pieces[0]).is_empty()
	)
	_verifie("les meubles sont tous là", p.foyer.pieces[0].objets.size() == avant)


## Le même ciel pour tout le monde, et la lumière le suit.
func _meteo() -> void:
	var t := Time.get_unix_time_from_system()
	Meteo.forcee = ""
	_verifie("le ciel ne change pas si on le redemande", Meteo.a(t).hash() == Meteo.a(t).hash())
	var beau := Heure.choix
	Heure.choix = "jour"
	_verifie("une lumière choisie reste sous un beau ciel", not Heure.vu().has("temps"))
	Heure.choix = beau
	for quoi: String in ["pluie", "neige", "soleil"]:
		Meteo.forcee = quoi
		salon.piece._t_heure = 0.0
		await _images(4)
		var m: Dictionary = salon.piece._lumieres.maintenant
		var gris := Lumieres.couvert(m)
		_verifie("%s : la lumière suit" % quoi, (gris > 0.9) == (quoi != "soleil"))
	_verifie(
		"sous le soleil, tout est comme avant", not salon.piece._lumieres.maintenant.has("temps")
	)
	# il rentre mouillé
	Meteo.forcee = "pluie"
	var c := _autre()
	salon.vie._passe(c, true)
	salon.vie._passe(c, false)
	_verifie("il rentre trempé", salon.piece.traces._mouille.get(c.qui, 0) > 0)
	c.oublie()
	c._plan = [
		{fais = "va", vers = c.lieux.accessible(Lieux.centre() + Vector3(1, 0, 0.5)), allure = 0.6}
	]
	await _images(120)
	_verifie("ses pattes marquent le parquet", salon.piece.traces.visible)
	Meteo.forcee = "soleil"


## Le hérisson et l'écureuil traversent le jardin, vide ou plein, et repartent toujours.
func _visiteurs() -> void:
	var f: Foyer = salon.partie.foyer
	var la := f.rang(Foyer.JARDIN)
	var ou := OS.get_environment("PLAN")
	if ou:
		f.pieces[la] = JSON.parse_string(FileAccess.get_file_as_string(ou))
	salon.maison._y_va(la)
	salon.ui.ouvre_le_titre(func() -> void: pass)  # le jeu s'ouvre au jardin : le titre, puis le ciel reste
	await _images(20)
	salon.ui.ouverture.fini.emit()
	await _images(4)
	_verifie(
		"au jardin, après le titre, on voit jusqu'à l'horizon", salon.camera.far > Jardin.RAYON
	)
	var v: Visiteurs = salon.piece.salle.jardin.passants.visiteurs
	v._attend = 9999.0
	for qui: String in [Visiteurs.HERISSON, Visiteurs.ECUREUIL]:
		var n := 0
		for i in 12:
			if v.vient(qui):
				n += 1
				v._part()
		_verifie("%s : il trouve un passage [%d]" % [qui, n], n >= 9)
		await _images(3)
		v.vient(qui)
		var traverse := 0
		var fini := false
		for i in 95 * 30:
			await get_tree().process_frame
			if v.la == null:
				fini = true
				break
			if Lieux.meubles(Vector2(v.la.position.x, v.la.position.z)) < -0.35:
				traverse += 1
		_verifie("%s : il repart" % qui, fini)
		if not fini:
			v._part()
		_verifie("%s : il ne traverse rien [%d]" % [qui, traverse], traverse < 60)
	# un chat tout près : l'un se roule en boule, l'autre file
	v.vient(Visiteurs.HERISSON)
	var c: Chat = salon.chat
	c.oublie()
	v._k = 2
	v._place(Vector2(c.position.x + 0.4, c.position.z), Vector2(1, 0), 1.0)
	await _images(24)
	_verifie("le hérisson se met en boule", v.la != null and v._peur > 0.6)
	v._part()
	v.vient(Visiteurs.ECUREUIL)
	v._grimpe = 0.0
	v._k = 2
	v._place(Vector2(c.position.x + 0.8, c.position.z), Vector2(1, 0), 1.0)
	await _images(6)
	_verifie("l'écureuil file", v._fuit)
	v._part()
	salon.maison._y_va(0)
	await _images(10)


## Trois envies par jour ; on les fait, ils disent merci, et un cadeau attend.
func _envies() -> void:
	var a: Aujourdhui = salon.vie.aujourdhui
	var l: Array = salon.partie.envies.l
	_verifie("trois envies", l.size() == 3)
	var qui := {}
	for e: Dictionary in l:
		qui[e.q] = true
		_verifie("on peut la lire : %s" % Aujourdhui.mots(e), Aujourdhui.TOUTES.has(e.i))
	_verifie("chacun la sienne", qui.size() == 2)
	var avant: int = salon.partie.pieces
	for e: Dictionary in l:
		a.note(e.i, 1.0, "wisti" if e.q == "bibou" else "bibou")
		_verifie("avec l'autre, ça ne compte pas", e.n == 0.0)
		a.note(e.i, 500.0, e.q)
	_verifie("trois mercis", salon.partie.pieces == avant + 3 * Aujourdhui.PRIX)
	salon.ui._mots.passe_tout()
	await _images(40)
	_verifie("et un cadeau", not a.cadeau)
	salon.ui.maison()
	salon.partie.sauve()
	var p := Partie.new()
	p.charge()
	var pareil: bool = p.envies == salon.partie.envies
	_verifie("elles sont gardées", pareil)
	if not pareil:
		print(p.envies, " / ", salon.partie.envies)
	a.renouvelle()
	_verifie("les mêmes jusqu'à demain", Aujourdhui.fini(salon.partie.envies.l))
	salon.partie.envies.jour = "hier"
	a.renouvelle()
	var neuves: Array = salon.partie.envies.l
	_verifie("demain, d'autres", neuves.size() == 3 and not Aujourdhui.fini(neuves))
	# un câlin, pour de vrai
	salon.partie.envies.l = [{i = "calin", q = salon.chat.qui, n = 0.0}]
	for i in 30:
		salon.partie.temps_cajole += 1.0 / 30.0
		await get_tree().process_frame
	_verifie("les caresses comptent", salon.partie.envies.l[0].n > 0.8)
