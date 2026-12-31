extends "res://essais/test_jeu.gd"
## Le tout début, joué au doigt : le titre, le petit texte, les trois enclos, l'adoption ; puis les
## jours qui passent et les chatons qui grandissent ; et ceux qui jouaient déjà.
## godot --headless --fixed-fps 30 --path . res://essais/test_refuge.tscn -- debut
## parties : debut quitte grandir anciens luciano

const CELLES_LA := ["debut", "quitte", "grandir", "anciens", "luciano"]


func _ready() -> void:
	Partie.efface()
	preload("res://essais/test_mains.gd").ecran_du_telephone(get_window())
	Meteo.forcee = "soleil"
	if not Duo.possible():
		print("ECHECS 0 (Bibou n'est pas là : sa robe est hors du dépôt)")
		get_tree().quit()
		return
	var quoi := OS.get_cmdline_user_args()
	for q in CELLES_LA if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		Partie.efface()
		await call("_" + q)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _ouvre(par_le_refuge: bool) -> void:
	if salon:
		salon.queue_free()
		await _images(3)
	Refuge.force = par_le_refuge
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	await _images(5)
	await _attend_que(func() -> bool: return not salon.ui.rideau.ferme, 20.0)
	salon.ui.guide.set_process(false)
	chat = salon.chat


## Un doigt qui glisse sur l'image, vers la gauche (-1) ou la droite (1).
func _balaie(sens: float) -> void:
	var de := Vector2(540.0 - 180.0 * sens, 700)
	for bas: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = de if bas else de + Vector2(360.0 * sens, 24)
		e.global_position = e.position
		e.pressed = bas
		get_viewport().push_input(e, true)
		await _attend(0.12)
	await _attend(2.2)


## Tout ce qui est écrit à l'écran.
func _ecrit_ici() -> PackedStringArray:
	var tout := PackedStringArray()
	for l: Label in salon.ui.ouverture.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			tout.append(l.text)
	return tout


func _dit_ceci(mots: String) -> bool:
	return mots in _ecrit_ici()


## Avant leur enclos, rien ne trahit la surprise : ni leurs noms, ni leur silhouette.
func _aucun_nom(r: Refuge) -> bool:
	var tout := " ".join(_ecrit_ici())
	var caches: bool = r._eux[Refuge.A_NOUS].all(func(c: Chat) -> bool: return not c.visible)
	return caches and not ("Wisti" in tout or "Bibou" in tout)


func _lit_le_texte() -> void:
	for k in Accueil.HISTOIRE.size():
		await _attend(0.6)
		var dit: bool = salon.ui.ouverture.find_children("*", "Label", true, false).any(
			func(l: Label) -> bool: return l.text == Accueil.HISTOIRE[k]
		)
		_verifie("le texte dit sa phrase %d" % (k + 1), dit)
		_verifie("rien n'y trahit la surprise", not _nomme(Accueil.HISTOIRE[k]))
		await _tourne_la_page()
	await _attend(2.0)


## À la maison, c'est lui qui donne les conseils ; et sans ses dessins, le jeu parle comme avant.
func _luciano() -> void:
	await _ouvre(false)
	var m: Message = salon.ui._mots
	var coupes := {}
	while m.ouvert():
		m.passe()
		await _attend(0.3)
	for t: String in [Luciano.BLOUSE, Luciano.CHEZ_TOI]:
		var gestes: Array = Accueil.GESTES if t == Luciano.BLOUSE else Luciano.GESTES
		if t == Luciano.CHEZ_TOI:
			gestes = gestes + ["salut", "pouce"] + Luciano.DOUX.map(func(d: Array): return d[0])
		for g: String in gestes:
			for k in 2:
				var la := ResourceLoader.exists(Luciano._chemin(t, g, k))
				_verifie("dessin %s %s %d" % [t, g, k], la)
	_verifie("un geste par phrase", Accueil.GESTES.size() == Accueil.HISTOIRE.size())
	for d: Array in Luciano.DOUX:
		salon.ui.luciano(d[1], d[0])
	for c: String in Luciano.CLINS + [Conseils.bienvenue(true, "Wisti et Bibou")]:
		salon.ui.luciano(c, "pouce")
	var combien := Luciano.DOUX.size() + Luciano.CLINS.size() + 1
	var lus := 0
	while m.ouvert():
		_verifie("il est là", m._lui != null and m._lui.bavarde())
		await _clique(Vector2(540, 1500))
		if m._lui.bavarde():  # touché trop tôt
			await _attend(0.3)
			await _clique(Vector2(540, 1500))
		_verifie("sa phrase est finie", m.ouvert() and not m._lui.bavarde())
		Lecture.coupes(salon.ui, coupes)
		await _clique(Vector2(540, 1500))
		lus += 1
		await _attend(0.1)
	_verifie("tout se lit (%d) %s" % [lus, coupes], coupes.is_empty() and lus == combien)
	_verifie("il est reparti", m._lui == null)
	var suites := []
	for i in 4:
		salon.ui.conseil()
		suites.append(m._file.size())
		while m.ouvert():
			m.passe()
	_verifie("parfois il en rajoute %s" % [suites], suites == [1, 2, 1, 2])
	salon.partie.sait.erase("luciano")  # une partie d'avant lui, un nouveau jour
	for jour in ["2001-01-01", "2001-01-02", "2001-01-03"]:
		m.passe_tout()
		Luciano.passe_te_voir(salon.ui, jour)
		_verifie("il se présente d'abord", not m.ouvert())
	salon.partie.sait["luciano"] = true
	var venu := 0
	for i in 60:
		Luciano.passe_te_voir(salon.ui, str(i))
		venu += int(m.ouvert())
		m.passe_tout()
	_verifie("puis il passe souvent (%d jours sur 60)" % venu, venu > 25 and venu < 55)
	Luciano._vient = 0.4
	await _attend(1.2)
	_verifie("il passe la tête tout seul", m.ouvert() and m._lui != null)
	m.passe()
	await _attend(1.2)
	_verifie("mais pas tout le temps", not m.ouvert())
	Luciano.absent = true
	salon.ui.conseil()
	_verifie("sans lui, on a quand même le conseil", m.ouvert() and m._lui == null)
	m.passe()
	Luciano.absent = false


func _nomme(mots: String) -> bool:
	return "Wisti" in mots or "Bibou" in mots


## Luciano parle encore : la première touche finit sa phrase, la suivante tourne la page.
func _tourne_la_page() -> void:
	var a: Accueil = salon.ui.ouverture
	if a._lui:
		_verifie("la carte est devant lui", a._lui.get_index() < a._carte.get_index())
		var bas := a._lui.position.y + a._lui.size.y
		_verifie("son bas est caché", bas > a._place().y and bas < a._place().y + 90.0)
		_verifie("il est sur le côté", a._lui.position.x + a._lui.size.x * 0.5 > a.size.x * 0.65)
	if a._lui and a._lui.bavarde():
		var page := a._page
		await _clique(Vector2(540, 900))
		_verifie("il finit sa phrase", a._page == page and not a._lui.bavarde())
	await _clique(Vector2(540, 900))


func _adopte() -> void:
	var r: Refuge = salon.refuge
	_verifie("on commence par le premier enclos", r.ici == 0)
	var l := _touches().filter(func(t: Touche) -> bool: return "adopter" in _nom(t))
	_verifie("ceux-là sont déjà réservés", l.is_empty())
	_verifie("rien n'annonce Wisti et Bibou", _aucun_nom(r))
	await _balaie(1.0)
	_verifie("rien avant le premier", r.ici == 0)
	for t in _touches():  # sa seule flèche : à droite
		await _clique(t.get_global_rect().get_center())
	await _attend(2.2)
	_verifie("la flèche mène au suivant", r.ici == 1)
	_verifie("toujours rien", _aucun_nom(r))
	await _balaie(-1.0)
	_verifie("on arrive au troisième en glissant", r.ici == Refuge.A_NOUS)
	_verifie("les autres ne travaillent pas", r._eux[0][0].process_mode == PROCESS_MODE_DISABLED)
	_verifie("il a l'air vide", _dit_ceci(Accueil.SECRET[0]) and _aucun_nom(r))
	await _clique(Vector2(540, 900))
	await _attend(0.3)
	_verifie("on entend une petite voix", r._eux[Refuge.A_NOUS][0]._voix.playing)
	await _attend(2.0)
	_verifie("on dresse l'oreille", _dit_ceci(Accueil.SECRET[1]) and _aucun_nom(r))
	await _clique(Vector2(540, 900))
	await _clique(Vector2(540, 900))  # un doigt pressé ne casse rien
	await _attend(6.5)
	_verifie("les voilà", r.decouverts and _dit_ceci("Wisti et Bibou"))
	await _balaie(1.0)
	_verifie("on peut retourner voir les autres", r.ici == 1)
	await _balaie(-1.0)
	_verifie("et revenir", r.ici == Refuge.A_NOUS and _dit_ceci("Wisti et Bibou"))
	for c: Chat in r._eux[r.ici]:
		var p: Vector2 = _point(c.visage())
		_verifie(
			"%s est dans l'image" % c.qui, p.x > 40 and p.x < 1040 and p.y > 200 and p.y < 1560
		)
	_verifie("rien n'est encore gardé", not FileAccess.file_exists(Partie.CHEMIN))
	await _touche("Les adopter")
	await _attend_que(func() -> bool: return salon.refuge == null, 12.0)
	await _attend_que(func() -> bool: return not salon.ui.rideau.ferme, 12.0)
	_verifie("on est à la maison", salon.refuge == null and salon.ui.ouverture == null)


func _chez_nous() -> void:
	var p: Partie = salon.partie
	_verifie("ils arrivent aujourd'hui", p.grandi == 0)
	_verifie("trois mois et six mois", p.mois("wisti") == 3.0 and p.mois("bibou") == 6.0)
	for c: Chat in salon.duo.chats:
		_verifie(
			"%s est là, petit, et libre" % c.qui,
			c.visible and c.can_process() and c.taille < 0.9 and c.guide == c._choisit
		)
	var chats: Array = salon.find_children("*", "Node3D", false, false).filter(
		func(n: Node) -> bool: return n is Chat
	)
	_verifie("les autres sont restés au refuge", chats.size() == 2)
	_verifie("c'est écrit dans leur journal", p.journal.back().m.begins_with("L'adoption"))


func _debut() -> void:
	Foyer.depart = Foyer.piece_vide()
	await _ouvre(true)
	_verifie("le titre, au refuge", salon.ui.ouverture is Accueil and salon.refuge != null)
	await _attend(1.0)
	await _clique(Vector2(540, 1400))
	await _attend(1.0)
	var titre: Control = salon.ui.ouverture._titre
	_verifie("le titre s'envole (%.0f)" % titre.position.y, titre.position.y + titre.size.y < 0.0)
	await _lit_le_texte()
	await _adopte()
	await _chez_nous()
	_verifie("la pièce est vide", salon.partie.foyer.ici().objets.size() < 3)
	_verifie("on nous accueille", salon.ui._mots.ouvert())
	var coupes := {}
	while salon.ui._mots.ouvert():
		Lecture.coupes(salon.ui, coupes)
		salon.ui._mots.passe()
		await _attend(0.5)
	_verifie("on lit tout %s" % [coupes], coupes.is_empty())
	_verifie("c'est gardé aussitôt", Partie.new().charge())
	await _attend(20.0)  # et leur vie commence
	_verifie("tout continue", salon.duo.chats.all(func(c: Chat) -> bool: return c.taille < 0.9))
	salon.sauve()
	var relue := Partie.new()
	_verifie("la partie se garde", relue.charge() and relue.grandi == 0)
	_verifie("aujourd'hui, c'est fait", not relue.nouveau_jour() and relue.grandi == 0)
	var hier := int(Time.get_unix_time_from_system()) - 86400
	relue.dernier_jour = Time.get_date_string_from_unix_time(hier)
	_verifie("demain, ils auront grandi", relue.nouveau_jour() and relue.grandi == 1)


## On ferme le jeu au refuge : la prochaine fois, on y revient.
func _quitte() -> void:
	await _ouvre(true)
	await _attend(1.0)
	salon._notification(NOTIFICATION_APPLICATION_PAUSED)
	salon._notification(NOTIFICATION_APPLICATION_RESUMED)
	_verifie("le refuge est toujours là", salon.refuge != null)
	_verifie("rien n'est gardé", not Partie.new().charge())
	_verifie("retour : on quitte", not salon.ui.recule())


## Les jours passent.
func _grandir() -> void:
	Foyer.depart = Foyer.salon_d_avant()
	await _ouvre(false)
	var p: Partie = salon.partie
	p.sait["refuge"] = true
	p.grandi = 0
	salon.duo.grandit()
	var c: Chat = salon.duo.chats[0]
	var avant := c.taille
	var fetes := 0
	for jour in 45:
		p.dernier_jour = Time.get_date_string_from_unix_time(
			int(Time.get_unix_time_from_system()) - 86400
		)
		var ecrit: int = p.journal.size()
		salon._bonjour(true)
		fetes += p.journal.size() - ecrit
		while salon.ui._mots.ouvert():
			salon.ui._mots.passe()
			await _images(20)
		if jour in [0, 8, 20, 38]:
			await _attend(4.0)
			print(
				"  jour ", jour + 1, " : ", Croissance.dit(c.mois), ", ", snappedf(c.taille, 0.001)
			)
			_verifie("il a grandi (jour %d)" % (jour + 1), c.taille > avant)
			avant = c.taille
	_verifie("un jour à la fois", p.grandi == 45)
	_verifie("il est adulte", c.taille == 1.0 and Croissance.dit(p.mois("wisti")) == "1 an")
	_verifie("neuf mois pour l'un, six pour l'autre : %d fêtes" % fetes, fetes == 9 + 6)
	p.dernier_jour = "2025-01-01"
	p.nouveau_jour()
	_verifie("ils t'attendent pour grandir", p.grandi == 45 + Partie.ATTENDENT)


## Une partie d'avant : on propose, la maison ne bouge pas.
func _anciens() -> void:
	Foyer.depart = Foyer.salon_d_avant()
	await _ouvre(false)
	var p: Partie = salon.partie
	while salon.ui._mots.ouvert():
		salon.ui._mots.passe()
		await _attend(0.5)
	p.pieces = 321
	p.dernier_jour = "2025-01-01"
	var maison := JSON.stringify(p.foyer.ecrit())
	salon._bonjour(true)
	await _attend(3.0)
	_verifie("les nouvelles du jour d'abord", not p.sait.has("refuge"))
	while salon.ui._mots.ouvert():
		salon.ui._mots.passe()
		await _images(8)
	await _attend(4.0)
	_verifie("puis le cadeau", salon.ui.page() is PageCadeau)
	_verifie("sans rien par-dessus", not salon.ui._mots.ouvert() and not p.sait.has("refuge"))
	maison = JSON.stringify(p.foyer.ecrit())  # le cadeau en plus
	salon.ui.maison()
	await _attend_que(func() -> bool: return p.sait.has("refuge"), 6.0)
	_verifie("puis on propose l'adoption", salon.ui._mots.ouvert())
	var coupes := {}
	Lecture.coupes(salon.ui, coupes)
	_verifie("on lit tout %s" % [coupes], coupes.is_empty())
	salon.ui._mots.passe()
	await _attend(0.5)
	_verifie("non, c'est non", p.grandi == -1 and salon.refuge == null and p.sait.has("refuge"))
	await _touche_les_moments()
	await _attend_que(func() -> bool: return salon.refuge != null, 6.0)
	await _attend_que(func() -> bool: return not salon.ui.rideau.ferme, 12.0)
	_verifie("on y va depuis Infos", salon.refuge != null)
	_verifie("si l'on ferme, on redemandera", not p.sait.has("refuge"))
	await _attend(1.0)
	await _lit_le_texte_deja_la()
	await _balaie(-1.0)
	await _balaie(-1.0)
	for k in 2:
		await _clique(Vector2(540, 900))
		await _attend(2.5)
	await _attend(5.0)
	await _touche("Les adopter")
	await _attend_que(func() -> bool: return salon.refuge == null, 12.0)
	await _attend_que(func() -> bool: return not salon.ui.rideau.ferme, 12.0)
	await _chez_nous()
	_verifie("les pièces sont toujours là (%d)" % p.pieces, p.pieces >= 321)
	_verifie("la maison non plus", JSON.stringify(p.foyer.ecrit()) == maison)
	await _attend(15.0)


func _lit_le_texte_deja_la() -> void:
	for k in Accueil.HISTOIRE.size():
		await _attend(0.4)
		await _tourne_la_page()
	await _attend(2.0)


func _touche_les_moments() -> void:
	salon.ui.maison()
	await _attend(0.6)
	salon.ui.va(PageInfos.new.bind(salon.ui))
	await _attend(0.5)
	await _touche("Nos moments")
	await _touche("Vivre leur adoption")


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame
