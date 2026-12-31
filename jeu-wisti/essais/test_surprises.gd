extends Node
## Les surprises cachées, sans image. Une partie à la fois : sons, nouvel_an, fete,
## lettre, scenes, objets.
## godot --headless --fixed-fps 30 --path . res://essais/test_surprises.tscn -- nouvel_an

var salon: Node3D
var les: Surprises
var _echecs := 0


func _verifie(quoi: String, oui: bool) -> void:
	print("  ok    " if oui else "  RATÉ  ", quoi)
	_echecs += 0 if oui else 1


func _ready() -> void:
	var quoi := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "nouvel_an"
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 7)
	Partie.efface()
	Meteo.forcee = "soleil"
	await call("_" + quoi)
	print("ECHECS ", _echecs)
	get_tree().quit(mini(_echecs, 1))


func _process(delta: float) -> void:
	Fetes.suis_le_jeu(delta)


func _ouvre(moment := "nuit") -> void:
	Heure.choix = moment
	if moment == "nuit":
		Heure.forcee = 21.0
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	les = salon.vie.surprises
	await _attends(0.5)


func _attends(s: float) -> void:
	for i in ceili(s * 30.0):
		await get_tree().process_frame


func _jusqu_a(s: float, fini: Callable) -> bool:
	for i in ceili(s * 30.0):
		if fini.call():
			return true
		await get_tree().process_frame
	return fini.call()


## Il est cette heure-là, ce jour-là (heure d'ici).
func _on_est(quand: String) -> void:
	var ici: float = Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0
	Fetes.decale = Time.get_unix_time_from_datetime_string(quand) - ici
	Fetes.actives = true


## Chaque bruit dont parle le jeu existe bien.
func _sons() -> void:
	var cherche := RegEx.create_from_string('Bruitages\\.joue\\(\\s*"([a-z_0-9]+)"\\s*[,)]')
	var vus := {}
	var dossiers := ["res://scripts"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for q in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(q))
		for f in DirAccess.get_files_at(d):
			if f.get_extension() == "gd":
				for r in cherche.search_all(FileAccess.get_file_as_string(d.path_join(f))):
					vus[r.get_string(1)] = f
	_verifie("on a trouvé des bruits (%d)" % vus.size(), vus.size() > 15)
	for nom: String in vus:
		var n: int = Bruitages.VERSIONS.get(nom, 0)
		for i in maxi(n, 1):
			var ou := "res://sons/v_%s%s.wav" % [nom, str(i) if n else ""]
			if not ResourceLoader.exists(ou):
				_verifie("%s (%s)" % [ou, vus[nom]], false)
	await get_tree().process_frame


func _nouvel_an() -> void:
	await _ouvre()
	var n := les.nouvel_an
	_on_est("2026-12-31T18:00:00")
	salon.partie.sait["appelle"] = true
	var dit: bool = await _jusqu_a(
		20.0, func() -> bool: return salon.partie.sait.has("nouvel_an_dit")
	)
	_verifie("le soir du 31, on t'en parle", dit)
	_verifie("mais rien ne commence", not n.en_cours)
	var l := Nouvelles.a_venir(salon.partie, true, Fetes.la())
	var h := Fetes.la() + Fetes.avant_minuit()
	var une := l.filter(func(q: Dictionary) -> bool: return absf(q.quand - h + 600.0) < 5.0)
	_verifie("une nouvelle, dix minutes avant minuit", une.size() == 1)
	# l'un des deux est dehors, et on garde toujours le plein jour chez soi : ça ne change rien
	Heure.choix = "jour"
	salon.partie.heure = "jour"
	var bibou: Chat = salon.maison.allees.l_autre()
	salon.maison.allees.dehors[bibou.qui] = true
	salon.maison.allees._disparait(bibou)
	_on_est("2026-12-31T23:59:12")
	_verifie("il rentre à temps", await _jusqu_a(24.0, func() -> bool: return bibou.visible))
	salon.ui.ouvre_affaires()  # une page est ouverte : elle se referme
	_on_est("2026-12-31T23:59:37")
	var parti: bool = await _jusqu_a(4.0, func() -> bool: return n.en_cours)
	_verifie("un peu avant minuit, tout se prépare", parti)
	if not parti:
		return
	_verifie("la page s'est refermée", salon.ui.a_la_maison())
	_verifie("les autres mots attendent", salon.ui.occupe() and not salon.ui.pris())
	await _jusqu_a(30.0, func() -> bool: return n._t > -9.0)
	_verifie("on a éteint", salon.piece.eteint)
	_verifie("on compte", n._decompte.get_child_count() > 0)
	await _jusqu_a(30.0, func() -> bool: return n._t > 0.1)
	_verifie("bonne année", int(salon.partie.sait.get("nouvel_an", 0)) == 2027)
	await _jusqu_a(30.0, func() -> bool: return n._t > 6.0)
	var v: Dictionary = salon.piece.salle.vitres()[0]
	for c: Chat in salon.duo.chats:
		var loin: Vector3 = (
			(c.position - salon.piece.salle.sur_le_mur(v.m, v.u, 0.0)) * Vector3(1, 0, 1)
		)
		_verifie("%s est assis devant la vitre" % c.qui, c.etat == "assis" and loin.length() < 1.6)
	_verifie("ils regardent le ciel", salon.chat._regard_libre.y > 0.8)
	_verifie("la pièce en prend la couleur", await _jusqu_a(8.0, _ca_luit))
	# une envie, un jeu à deux : il oublie qu'il regardait le ciel, puis il revient
	salon.chat.oublie()
	salon.chat._plan.append(Envies.pose("toilette", 0.6, 60.0))
	await _attends(0.4)
	_verifie(
		"il revient à sa place",
		await _jusqu_a(12.0, func() -> bool: return salon.chat.etat == "assis")
	)
	# on change de pièce, puis on revient : le ciel suit
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(4.0)
	_verifie(
		"au jardin aussi", n.en_cours and n.feu.position.z < salon.piece.salle.bornes.position.y - 5
	)
	salon.maison._y_va(0)
	await _attends(3.0)
	_verifie("et de retour à la fenêtre", n.en_cours and salon.piece.eteint)
	var fini: bool = await _jusqu_a(100.0, func() -> bool: return not n.en_cours)
	_verifie("tout a été tiré", fini and n._fait == NouvelAn.PARTITION.size())
	_verifie("la lumière d'avant est revenue", Heure.choix == "jour")
	_verifie("on a rallumé", not salon.piece.eteint and not salon.ui.fete)
	_verifie("Luciano présente ses vœux", salon.ui._mots.ouvert())
	salon.ui._mots.passe_tout()
	await _attends(3.0)
	_verifie("une seule fois", not n.en_cours)
	# le lendemain soir, pour qui dormait
	salon.partie.sait.erase("nouvel_an")
	_on_est("2027-01-01T20:10:00")
	_verifie("le soir du 1er aussi", await _jusqu_a(5.0, func() -> bool: return n.en_cours))
	salon.ui.fete = true
	n._finit(false)
	salon.partie.sait.erase("nouvel_an")
	_on_est("2027-01-02T20:10:00")
	await _attends(3.0)
	_verifie("le 2, c'est fini", not n.en_cours)
	await _sans_fenetre(n)


func _ca_luit() -> bool:
	var v: Vector3 = salon.ui.cadre.material.get_shader_parameter("lueur")
	return v.length() > 0.1


## Une pièce sans une seule fenêtre : on regarde du jardin.
func _sans_fenetre(n: NouvelAn) -> void:
	salon.ui._mots.passe_tout()
	salon.partie.foyer.pieces[0].trous = []
	salon.maison._y_va(0)
	await _attends(0.5)
	if not salon.piece.salle.vitres().is_empty():
		print("  (il reste une vitre)")
	_on_est("2027-01-01T20:10:00")
	var ici: bool = await _jusqu_a(5.0, func() -> bool: return n.en_cours)
	var dehors: bool = salon.maison.allees.au_jardin()
	_verifie("sans fenêtre, on sort", ici and dehors == salon.piece.salle.vitres().is_empty())
	n._finit(false)


# ---------------------------------------------------------------- les jours de fête


func _fete() -> void:
	JourDeFete.ou_sont_les_dates = _ecrit(
		"dates.json", '[{"nom":"rencontre","jour":3,"mois":6,"annee":2023}]'
	)
	_on_est("2027-02-14T10:00:00")
	Foyer.depart = {}
	await _ouvre("jour")
	var f := les.fete
	await _attends(3.0)
	_verifie("le 14 février, c'est la Saint-Valentin", f.fete.get("nom", "") == "saint_valentin")
	var la: Array = salon.piece.salle.meubles.map(func(m: Meuble) -> String: return m.o.i)
	print("       ", f._la.map(func(m: Meuble) -> String: return m.o.i))
	for q: String in ["guirlande_coeurs", "ballons_coeur", "petales"]:
		_verifie("la pièce est décorée : " + q, q in la)
	_verifie("chacun a son nœud", f._noeuds.size() == 2 and f._noeuds[0].visible)
	var a_toi: Array = salon.partie.foyer.ici().objets.map(
		func(o: Dictionary) -> String: return o.get("i", "")
	)
	_verifie("rien de tout ça n'est à toi", "petales" not in a_toi and "ballons_coeur" not in a_toi)
	await _tire_un_ballon(f)
	salon._calme = 9.0
	var vient := await _jusqu_a(30.0, func() -> bool: return salon.ui._mots.ouvert())
	_verifie("Luciano arrive avec son bouquet", vient and salon.partie.sait.has("fete_vue"))
	await _attends(0.5)
	salon.ui._mots.passe_tout()
	await _attends(0.5)
	_verifie("c'est un secret trouvé", les.trouves().has("fete"))
	await _attends(20.0)
	_verifie("il ne le redit pas", not salon.ui._mots.ouvert())
	# on aménage : la décoration s'écarte, puis revient
	var avant: int = f._la.size()
	salon.maison.commence()
	await _attends(1.0)
	_verifie("quand on aménage, elle s'écarte", f._la.is_empty() and "petales" not in _objets_ici())
	salon.maison.finit()
	await _attends(1.5)
	_verifie("puis elle revient", f._la.size() == avant and "petales" in _objets_ici())
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(3.0)
	_verifie("au jardin aussi", "ballons_coeur" in _objets_ici())
	_on_est("2027-02-15T00:00:05")
	await _attends(3.0)
	_verifie(
		"le lendemain, tout est rangé", f._la.is_empty() and "ballons_coeur" not in _objets_ici()
	)
	_verifie("les nœuds aussi", f._noeuds.is_empty())
	_on_est("2027-06-03T10:00:00")
	await _attends(3.0)
	_verifie("vos dates à vous comptent", f.fete.get("nom", "") == "rencontre")
	_verifie("et il a compté les années : " + f.mots()[0], "il y a 4 ans" in f.mots()[0])
	var t := Fetes.la() - 3.0 * 86400.0
	var l := Nouvelles._jours_de_fete(t)
	_verifie(
		"une notification le matin même",
		(
			l.size() == 1
			and absf(Chronique.heure(l[0].quand) - 9.3) < 0.1
			and l[0].quand > t + 2.0 * 86400.0
		)
	)


func _tire_un_ballon(f: JourDeFete) -> void:
	for i in 60:
		les.montre(f._ballons.position + Vector3(0, 0.8, 0))
		await get_tree().process_frame
	var avant := f._vite
	await _tape(salon.camera.unproject_position(f._ballons.position + Vector3(0, 0.86, 0)))
	_verifie("un petit coup, les ballons se balancent", f._vite.distance_to(avant) > 0.1)
	_verifie("et on reste où on est", not salon.ui.avec)


func _objets_ici() -> Array:
	return (
		salon
		. piece
		. salle
		. meubles
		. filter(func(m: Meuble) -> bool: return not m.is_queued_for_deletion())
		. map(func(m: Meuble) -> String: return m.o.i)
	)


func _ecrit(nom: String, mots: String) -> String:
	var f := FileAccess.open("user://" + nom, FileAccess.WRITE)
	f.store_string(mots)
	f.close()
	return "user://" + nom


# ---------------------------------------------------------------- la lettre


func _lettre() -> void:
	Lettre.ou_est_elle = "user://rien.txt"
	await _ouvre("jour")
	var l := les.lettre
	await _attends(1.0)
	_verifie(
		"sans texte, rien n'est caché",
		not is_instance_valid(l._la) and "lettre" not in les.possibles()
	)
	Lettre.ou_est_elle = _ecrit(
		"lettre.txt", "Mon cœur,\n\nUn essai, avec des accents : éàçœ.\n\nMoi"
	)
	l.range_tout()
	_verifie("avec un texte, c'est un secret de plus", "lettre" in les.possibles())
	for nom: String in ["salon", "litiere", "jardin"]:
		if nom != "salon":
			salon.maison._y_va(salon.partie.foyer.rang(nom))
		await _attends(3.0)
		salon.ui._mots.passe_tout()
		_verifie("un bout est caché : " + nom, is_instance_valid(l._la) and l._nom == nom)
		if not is_instance_valid(l._la):
			continue
		await _ramasse(l, nom)
	_verifie("sur la carte, la première lueur est pour elle", _au_bord_du_chemin())
	l.rapporte()
	await _jusqu_a(8.0, func() -> bool: return _feuille() != null)
	_verifie("ramassé en promenade, on le regarde en rentrant", _feuille() != null)
	await _referme()
	# le dernier est sous un chat
	salon.maison._y_va(0)
	await _attends(3.0)
	var c: Chat = salon.chat
	Duo.met(c, "couche", Vector3(0, 0, 0.2), 0.0)
	c._plan.clear()
	c._plan.append({fais = "reste", dure = 14.0})
	await _attends(1.0)
	_verifie("il est bien couché, et on le sait", l._couches.get(c, 0.0) > 0.5)
	l._couches[c] = Lettre.COUCHE + 1.0
	c.oublie()
	Duo.met(c, "debout", c.position, 0.0)
	await _jusqu_a(4.0, func() -> bool: return is_instance_valid(l._la))
	_verifie("le dernier était sous un chat", is_instance_valid(l._la) and l._nom == "chat")
	c._plan.clear()
	c._plan.append({fais = "va", vers = Vector3(0.9, 0, 0.6), allure = 0.6})
	await _attends(2.5)
	await _ramasse(l, "chat", 5.0)
	_verifie("elle est entière", l.entiere())
	_verifie("Luciano avoue", await _jusqu_a(3.0, func() -> bool: return salon.ui._mots.ouvert()))
	salon.ui._mots.passe_tout()
	await _attends(0.5)
	_verifie("c'est un secret trouvé", les.trouves().has("lettre"))
	salon.ui.va(PageJournal.new.bind(salon.ui))
	await _attends(1.0)
	var bouton: Array = salon.ui.page().find_children("*", "Touche", true, false).filter(
		func(t: Touche) -> bool: return absf(t.position.x - 34.0 * Ui.P) < 2.0
	)
	_verifie("on la retrouve dans le journal", bouton.size() == 1)
	l.ouvre()
	await _attends(0.6)
	_verifie("et on peut la relire", _feuille() != null)
	await _referme()
	_verifie("puis tout redevient normal", not salon.ui.occupe())


func _ramasse(l: Lettre, nom: String, lire := 1.6) -> void:
	salon.ui._mots.passe_tout()
	for c: Chat in salon.duo.chats:  # la caméra vient par là
		if c.visible and nom != "chat":
			c.oublie()
	for i in 90:
		les.montre(l._la.position)
		await get_tree().process_frame
	var p: Vector2 = salon.camera.unproject_position(l._la.position + Vector3(0, 0.02, 0))
	await _tape(p + Vector2(4, 3))
	_verifie("on le touche, on l'a : " + nom, nom in l.trouves() and _feuille() != null)
	_verifie("rien d'autre ne bouge pendant ce temps", salon.ui.occupe() and not salon.ui.avec)
	await _attends(lire)
	await _referme()
	await _attends(0.3)
	if nom == "salon":
		_verifie("au premier, Luciano rougit", salon.ui._mots.ouvert())
	if nom != "chat":
		salon.ui._mots.passe_tout()


## Un vrai petit coup de doigt sur l'écran, à cet endroit de l'image.
func _tape(p: Vector2) -> void:
	for appui: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = salon.ui.depuis_piece(p)
		e.pressed = appui
		get_viewport().push_input(e, true)
		await _attends(0.1)


func _feuille() -> Feuille:
	for c in salon.ui.get_children():
		if c is Feuille and not c.is_queued_for_deletion():
			return c
	return null


func _referme() -> void:
	var f := _feuille()
	if f == null:
		return
	await _attends(3.2)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	f._gui_input(e)
	await _attends(0.8)


func _au_bord_du_chemin() -> bool:
	var p := PageCarte.new(salon.ui)
	var l: Array = p._prevues.filter(func(r: Dictionary) -> bool: return r.quoi == "tresor")
	var oui: bool = l[0].contient == "lettre" and l[1].contient != "lettre"
	p.free()
	return oui


# ---------------------------------------------------------------- celles qui se jouent seules


func _scenes() -> void:
	await _ouvre("jour")
	await _attends(2.0)
	salon.ui.avec_wisti()
	await _attends(1.0)
	les.tape_la.commence()
	await _finit_bien("patte", les.tape_la, 25.0)
	salon.ui.maison()
	await _attends(1.0)
	if not salon.carton.pose():
		salon.carton.bascule()
	salon.carton.deja_la()
	les.carton.commence()
	await _finit_bien("carton", les.carton, 40.0)
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(3.0)
	Heure.choix = "nuit"
	Heure.forcee = 22.0
	await _attends(1.0)
	for c: Chat in salon.maison.allees.tous:
		salon.maison.allees.dehors[c.qui] = true
		salon.maison.allees._apparait(c)
	les.lune.commence()
	await _finit_bien("lune", les.lune, 60.0)
	Heure.choix = "matin"
	Heure.forcee = 8.0
	les.matin.commence()
	await _finit_bien("balou", les.matin, 90.0)


func _finit_bien(nom: String, qui: Node, au_plus: float) -> void:
	_verifie(nom + " : ça commence", qui.en_cours)
	var fini := await _jusqu_a(au_plus, func() -> bool: return not qui.en_cours)
	_verifie(nom + " : ça finit", fini)
	_verifie(nom + " : c'est noté", les.trouves().has(nom))
	salon.ui._mots.passe_tout()
	await _attends(3.0)
	_verifie(nom + " : on peut rejouer", not salon.ui.fete)
	var bloque: Array = salon.duo.chats.filter(func(c: Chat) -> bool: return c._t_etape > 90.0)
	_verifie(nom + " : personne n'est resté coincé", bloque.is_empty())
	for c: Chat in bloque:
		print("       ", c.qui, " ", c.etat, " ", c._t_etape, " ", c._etape, " ", c._plan)


func _objets() -> void:
	await _ouvre("jour")
	await _attends(1.0)
	# ses lunettes
	salon.ui.luciano("Bonjour.", "salut")
	await _attends(1.0)
	for i in 5:
		salon.ui._mots._sur_ses_lunettes()
		await _attends(0.25)
	await _attends(1.0)
	_verifie("cinq fois sur ses lunettes", les.trouves().has("lunettes"))
	salon.ui._mots.passe_tout()
	# le chat du titre
	var t := Titre.new()
	add_child(t)
	t.size = Vector2(940, 497)
	var a_eternue := [false]
	t.eternue.connect(func() -> void: a_eternue[0] = true)
	await _attends(0.5)
	var nez := t.get_global_rect().position + t.get_global_rect().size * Vector2(0.63, 0.3)
	_verifie("à côté du chat, le titre laisse passer", not t.touche(t.get_global_rect().position))
	for i in 3:
		await _jusqu_a(3.0, func() -> bool: return not t._occupe)
		t.touche(nez)
	await _attends(1.5)
	_verifie("trois fois sur le chat du titre : il éternue", a_eternue[0])
	t.queue_free()
	# le chat de neige
	Meteo.forcee = "neige"
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(3.0)
	var n := les.neige
	n.apparait()
	_verifie("il a neigé : le chat de neige est là", is_instance_valid(n.la))
	if is_instance_valid(n.la):
		for i in 60:
			les.montre(n.la.position + Vector3(0, 0.3, 0))
			await get_tree().process_frame
		await _jusqu_a(20.0, func() -> bool: return les.libre())
		await _tape(salon.camera.unproject_position(n.la.position + Vector3(0, 0.32, 0)))
		await _attends(0.3)
		_verifie("on le touche, Luciano reconnaît ses lunettes", salon.ui._mots.ouvert())
		salon.ui._mots.passe_tout()
		await _attends(0.3)
		_verifie("c'est noté, on reste où on est", les.trouves().has("neige") and not salon.ui.avec)
	# le portrait du roi
	var f := Meubles.fiche("portrait_roi")
	_verifie("le roi est au catalogue", f.get("rayon", "") != "cache" and f.get("garde", false))
	print("       secrets : ", les.trouves().keys(), " sur ", les.possibles().size())
