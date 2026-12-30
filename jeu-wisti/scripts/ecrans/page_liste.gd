class_name PageListe
extends Page
## Une liste : ce qu'il y a dans une boîte, ou ce que vend une boutique.
## La rangée sort l'objet (ou l'achète) ; le « ? » dit ce que c'est.

const PAR_PAGE := 4

var _rayon: String
var _boutique: String
var _noms: Array[String] = []
var _debut := 0
var _liste: Control
var _bourse: Label


func _init(i: Interface, rayon: String, boutique := "") -> void:
	super(i, "fond_liste")
	_rayon = rayon
	_boutique = boutique
	if boutique != "":
		bandeau("bleu", Catalogue.BOUTIQUES[boutique].nom, Color("2b7296"))
	else:
		bandeau("jaune", Catalogue.RAYONS[rayon], Color("a08c10"))
	_liste = Control.new()
	_liste.size = corps.size
	_liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_liste)
	if boutique != "":
		_bourse = Ui.bourse(corps, partie.pieces)
	_remplit()


func _remplit() -> void:
	for c in _liste.get_children():
		c.queue_free()
	_noms = _tous()
	_debut = clampi(_debut, 0, maxi(_noms.size() - PAR_PAGE, 0))
	if _noms.is_empty():
		var vide := "Rien ici pour l'instant."
		if _rayon == "tresors":
			vide = "Pas encore de trésor.\nEmmène Wisti en balade : il a le nez pour les trouver."
		elif _rayon == "musique":
			vide = "Pas encore de musique.\nIl y a une jolie boîte au magasin."
		elif _rayon == "douceurs":
			vide = "Plus de friandises !\nL'épicerie en a toujours."
		var l := Ui.recit(_liste, Duo.dit(vide), Ui.r(24, 70, 208, 60), 46, Ui.GRIS)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	for k in mini(PAR_PAGE, _noms.size() - _debut):
		_rangee(_noms[_debut + k], 34.0 + k * 36.0)
	if _noms.size() > PAR_PAGE:
		Ui.plaque(_liste, Ui.r(238, 52, 10, 106), Ui.boite(Color("cfcab4"), 20))
		var part := float(PAR_PAGE) / _noms.size()
		var y := 52.0 + 106.0 * _debut / _noms.size()
		Ui.plaque(_liste, Ui.r(239, y + 1.0, 8, 106.0 * part - 2.0), Ui.boite(Ui.GRIS, 16))
		Ui.touche(_liste, "fleche_haut", Ui.r(235, 34, 16, 16), _defile.bind(-1))
		Ui.touche(_liste, "fleche_bas", Ui.r(235, 160, 16, 16), _defile.bind(1))


func _tous() -> Array[String]:
	var l: Array[String] = []
	if _boutique == "brocante" or (_boutique == "" and _rayon == "tresors"):
		for n: String in Catalogue.TRESORS:
			if int(partie.tresors.get(n, 0)) > 0:
				l.append(n)
	elif _boutique != "":
		l.assign(Catalogue.BOUTIQUES[_boutique].vend)
	elif _rayon == "livres":
		l.assign(["album", "journal", "betises"] + Catalogue.LIVRES.keys())
	else:
		for n in Catalogue.du_rayon(_rayon):
			if _rayon == "horloge" or partie.a(n) > 0:
				l.append(n)
	return l


func _rangee(nom: String, y: float) -> void:
	var large := 200.0 if _noms.size() > PAR_PAGE else 214.0
	var t := Ui.touche(_liste, "", Ui.r(7, y, large, 33), _choisit.bind(nom))
	var s := Ui.boite(Color(1, 1, 1, 0.82), 22, Color("d9c56a"), 3)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	var f := fiche(nom)
	Ui.image(t, "objet_" + f.image, Ui.r(3, 1.5, 32, 30))
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(t, f.nom, Ui.r(38, 0, large - 74, 33), 44, Ui.BRUN, Ui.GRAS, gauche)
	var droite := Ui.r(large - 40, 0, 36, 33)
	Ui.texte(t, f.droite, droite, 40, Ui.OR, Ui.ROND, HORIZONTAL_ALIGNMENT_RIGHT)
	Ui.touche(_liste, "question", Ui.r(large + 10, y + 8.5, 16, 16), _explique.bind(nom))


## {nom, image, dit, droite} pour un objet, un livre ou un trésor.
func fiche(nom: String) -> Dictionary:
	if nom == "album":
		var n := Album.liste().size()
		var dit := "Les photos que tu prends de lui. L'appareil est à droite de l'image, sous l'ampoule."
		return {nom = "Album photo", image = nom, dit = dit, droite = str(n) if n > 0 else ""}
	if nom == "journal":
		var n := str(partie.journal.size()) if partie.journal else ""
		var dit := "Ce qu'ils ont fait quand tu n'étais pas là, écrit au jour le jour."
		return {nom = "Leur journal", image = nom, dit = dit, droite = n}
	if nom == "betises":
		var n := "%d/%d" % [Betises.vues(partie), Betises.TOUTES.size()]
		var dit := "Toutes ses bêtises, collées une à une. Certaines sont difficiles à voir !"
		return {nom = "Ses bêtises", image = nom, dit = dit, droite = n}
	if Catalogue.LIVRES.has(nom):
		var v: Dictionary = Catalogue.LIVRES[nom]
		return {nom = v.nom, image = "livre", dit = v.dit, droite = ""}
	if Catalogue.TRESORS.has(nom):
		var v: Dictionary = Catalogue.TRESORS[nom]
		var n := int(partie.tresors.get(nom, 0))
		var d := "+%d" % v.prix if _boutique != "" else "×%02d" % n
		return {nom = v.nom, image = nom, dit = v.dit, droite = d}
	var o: Dictionary = Catalogue.TOUT[nom]
	var a_droite := ""
	if _boutique != "":
		a_droite = "à toi" if o.has("garde") and partie.a(nom) > 0 else str(o.prix)
	elif not o.has("garde"):
		a_droite = "×%02d" % partie.a(nom)
	elif _rayon == "horloge" and (nom == "horloge") == partie.ronde:
		a_droite = "posée"
	elif nom == "carton" and partie.carton:
		a_droite = "posé"
	return {nom = o.nom, image = nom, dit = o.dit, droite = a_droite}


func _defile(sens: int) -> void:
	_debut += sens
	_remplit()


func _explique(nom: String) -> void:
	ui.va(PageObjet.new.bind(ui, fiche(nom)))


func _choisit(nom: String) -> void:
	if _boutique == "brocante":
		var v: Dictionary = Catalogue.TRESORS[nom]
		ui.demande(
			"Laisser « %s » à la brocante contre %d pièces ?" % [v.nom, v.prix], _vend.bind(nom)
		)
	elif _boutique != "":
		_achete(nom)
	elif nom == "album":
		ui.va(PageAlbum.new.bind(ui))
	elif nom == "journal":
		ui.va(PageJournal.new.bind(ui))
	elif nom == "betises":
		ui.va(PageBetises.new.bind(ui))
	elif _rayon in ["livres", "tresors"]:
		_explique(nom)
	elif _rayon == "horloge":
		partie.ronde = nom == "horloge"
		ui.message("%s est accrochée." % Catalogue.TOUT[nom].nom)
		_remplit()
	else:
		ui.salon.sort_objet(nom)


func _achete(nom: String) -> void:
	var o: Dictionary = Catalogue.TOUT[nom]
	if o.has("garde") and partie.a(nom) > 0:
		ui.message("Tu l'as déjà : regarde dans les affaires.")
	elif partie.a(nom) >= 99:
		ui.message("Le placard est plein !")
	elif partie.pieces < o.prix:
		ui.message("Il te manque %d pièces." % (o.prix - partie.pieces))
	else:
		ui.demande("%s, pour %d pièces ?" % [o.nom, o.prix], _paye.bind(nom))


func _paye(nom: String) -> void:
	partie.pieces -= int(Catalogue.TOUT[nom].prix)
	partie.ajoute(nom)
	Bruits.joue("piece")
	ui.message("Merci ! C'est rangé dans les affaires.")
	_compte()


func _vend(nom: String) -> void:
	partie.tresors[nom] = int(partie.tresors.get(nom, 1)) - 1
	partie.pieces += int(Catalogue.TRESORS[nom].prix)
	Bruits.joue("piece")
	_compte()


func _compte() -> void:
	_bourse.text = str(partie.pieces)
	ui.salon.sauve()
	_remplit()
