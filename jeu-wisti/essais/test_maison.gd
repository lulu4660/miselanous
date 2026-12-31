extends Node
## Test automatique de la maison : on aménage au doigt et au hasard, on annule, on vend, on
## construit ; puis les chats vivent dans des pièces meublées n'importe comment.
## Parties : regles doigt pieces neuf jardin vie0 à vie3, et vie4 à vie7 au jardin

const SALON := preload("res://salon.tscn")
const MAINS := preload("res://essais/test_mains.gd")

var salon: Node3D
var a: Amenage
var echecs := 0


func _ready() -> void:
	Partie.efface()
	Meteo.forcee = "soleil"
	MAINS.ecran_du_telephone(get_window())
	seed(11 + int(OS.get_environment("GRAINE")))
	var quoi := OS.get_cmdline_user_args()
	for q in (
		quoi
		if not quoi.is_empty()
		else PackedStringArray(["regles", "doigt", "pieces", "neuf", "jardin"])
	):
		if q == "neuf":
			await _neuf()
			continue
		await _ouvre(Foyer.piece_vide())
		if q.begins_with("vie"):
			await _vie(int(q.trim_prefix("vie")))
		else:
			await call("_" + q)
	print("ECHECS %d" % echecs)
	get_tree().quit(mini(echecs, 1))


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	echecs += int(not ok)


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ouvre(plan: Dictionary) -> void:
	if salon:
		salon.queue_free()
		await _images(2)
	Partie.efface()
	Foyer.depart = plan
	salon = SALON.instantiate()
	add_child(salon)
	salon.chat._attendu = false
	salon.partie.sait = Partie._tout_su()
	salon.partie.sait.maison = true
	salon.partie.foyer.reserve = {}  # sans les cadeaux de bienvenue
	salon.partie.pieces = 120
	await _images(4)
	salon.ui._mots.passe_tout()
	salon.ui.guide.montre = ""


# ---------------------------------------------------------------- les règles


## Tout ce qui est posé tient, sans rien traverser ; les choses « dessus » ont quelque chose
## dessous.
func _tout_tient() -> String:
	for m: Meuble in a.salle.meubles:
		if not a.poser.tient(m.o, [m.o]):
			for q: Meuble in a.salle.meubles:
				if a.poser.tient(m.o, [m.o, q.o]):
					return "%s ne tient pas : %s %s" % [m.o.i, m.o, q.o]
			return "%s ne tient pas %s" % [m.o.i, m.o]
		if m.ce.pose == "dessus" and m.o.y > 0.03:
			var porte := a.salle.meubles.any(
				func(q: Meuble) -> bool: return m.o in a.poser.portes(q.o)
			)
			if not porte:
				return "%s flotte" % m.o.i
	for t: Dictionary in a.salle.plan.trous:
		if not a.poser._trou_tient(t):
			return "%s déborde" % t.i
	if a.salle.meubles.size() + a.salle.tapis.size() != a.salle.plan.objets.size():
		var vus := a.salle.meubles.map(func(m: Meuble) -> Dictionary: return m.o)
		vus.append_array(a.salle.tapis.map(func(t: Node3D) -> Dictionary: return t.get_meta("o")))
		return (
			"%s" % [a.salle.plan.objets.filter(func(o: Dictionary) -> bool: return not vus.has(o))]
		)
	return ""


func _etat(p: Partie = salon.partie) -> String:
	return JSON.stringify(
		_rond([p.foyer.ici(), p.foyer.reserve, p.foyer.acquis, p.pieces]), "", true
	)


## Ce qu'on peut poser ici, sans les clôtures ni la façade.
func _de_la_piece() -> Array:
	return Meubles.tout().keys().filter(
		func(i: String) -> bool:
			var ce := Meubles.fiche(i)
			if ce.rayon in ["clotures", "facade"]:
				return false
			return Lieux.au_jardin() or not ce.get("jardin", false)
	)


## Au dixième de millimètre : le fichier ne garde pas plus de chiffres.
func _rond(v: Variant) -> Variant:
	if v is float or v is int:
		return roundi(v * 10000.0)
	if v is Array:
		return v.map(_rond)
	if v is Dictionary:
		var r := {}
		for k: Variant in v:
			r[str(k)] = _rond(v[k])
		return r
	return v


func _regles() -> void:
	var p: Partie = salon.partie
	p.pieces = 90000
	salon.maison.commence()
	a = salon.maison.amenage
	_verifie("les chats sortent", not salon.chat.visible)
	var etats: Array[String] = [_etat()]
	var noms := _de_la_piece()
	noms.shuffle()
	var poses := 0
	var refus := 0
	for i in 60:
		var quoi: String = noms[i]
		if i % 11 == 4:
			quoi = "tapis/" + Meubles.revetements("tapis").keys().pick_random()
		elif i % 11 == 8:
			quoi = ["papiers/pois", "sols/damier", "rideaux/velours", "papiers/uni"].pick_random()
		var avant := _etat()
		a.sort(quoi)
		if Foyer.pour_toujours(quoi):
			etats.append(_etat())
			continue
		if a.o.is_empty():
			refus += 1
			salon.ui._mots.passe()
			continue
		if avant != _etat() and not a.o.has("u"):
			_verifie("essayer %s ne coûte rien" % quoi, false)
			return
		if i % 5 == 0:
			a.renonce()
			if avant != _etat():
				_verifie("rendre %s ne change rien" % quoi, false)
				return
			continue
		a.achete()
		poses += 1
		etats.append(_etat())
		await _images(1)
	_verifie("%d meubles posés, %d sans place" % [poses, refus], poses > 25)
	var mal := _tout_tient()
	_verifie("rien ne se traverse, rien ne flotte " + mal, mal == "")
	var fait := 0
	for i in 60:  # on bouscule tout
		var m: Meuble = a.salle.meubles.pick_random()
		a._met(m)
		var avant := _etat()
		var photo: Dictionary = a._avant.back()
		match i % 6:
			0:
				a.tourne(PI * 0.25)
			1:
				a.colore(1)
			2:
				a.colore(["#ff0000", "#00ff00"])
			3:
				if i % 4 == 0:
					a.range_le()
				else:
					a.vend()
			_:
				_pousse(Vector3(randf_range(-2.6, 2.6), randf_range(0, 2), randf_range(-2.2, 2.8)))
		if avant != _etat():
			etats.append(_etat())
			fait += 1
			if is_same(photo, a._avant.back()):
				_verifie("geste %d : on pourra se raviser" % (i % 6), false)
		elif not is_same(photo, a._avant.back()):
			a._avant.pop_back()
	mal = _tout_tient()
	_verifie("%d gestes au hasard, et tout tient encore %s" % [fait, mal], mal == "")
	var bon := true
	var n := 0
	while a.peut_annuler() and etats.size() > 1:
		etats.pop_back()
		a.annule()
		n += 1
		if _etat() != etats.back():
			bon = false
			break
	_verifie("annuler %d fois défait exactement" % n, bon and n >= 30)
	mal = _tout_tient()
	_verifie("et tout tient toujours " + mal, mal == "")
	var garde := _etat()
	p.sauve()
	var q := Partie.new()
	q.charge()
	var relu := _etat(q)
	for i in mini(relu.length(), garde.length()):
		if relu[i] != garde[i]:
			print("      ", garde.substr(i - 60, 120), "\n      ", relu.substr(i - 60, 120))
			break
	_verifie("la maison se retrouve comme on l'a laissée", relu == garde)
	a.vide_tout()
	_verifie("tout ranger", a.salle.meubles.is_empty() and p.foyer.ici().objets.is_empty())
	a.annule()
	_verifie("puis se raviser", _etat() == garde)
	salon.maison.finit()
	await _images(5)
	_verifie("les chats reviennent", salon.chat.visible and salon.maison.amenage == null)


## Le mène là comme le ferait un doigt, et le lâche.
func _pousse(vers: Vector3) -> void:
	var c: Camera3D = salon.camera
	a._depart = c.unproject_position(a._pied())
	a._prend()
	var la := c.unproject_position(vers)
	for i in 4:
		a._glisse(a._depart.lerp(la, (i + 1) / 4.0))
	a._pose()


# ---------------------------------------------------------------- au doigt


func _touche(p: Vector2, bas: bool, doigt := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = doigt
	e.position = p
	e.pressed = bas
	Input.parse_input_event(e.xformed_by(get_window().get_final_transform()))
	await _images(2)


func _file(de: Vector2, vers: Vector2, doigt := 0) -> void:
	for i in 10:
		var e := InputEventScreenDrag.new()
		e.index = doigt
		e.position = de.lerp(vers, (i + 1) / 10.0)
		e.relative = (vers - de) / 10.0
		e.velocity = e.relative * 60.0
		Input.parse_input_event(e.xformed_by(get_window().get_final_transform()))
		await _images(1)


func _tape(p: Vector2) -> void:
	await _touche(p, true)
	await _touche(p + Vector2(3, 2), false)
	await _images(3)


## Le milieu d'un bouton qui porte ce mot, sur la page du bas.
func _bouton(mot: String) -> Vector2:
	for l: Label in salon.ui._page.find_children("*", "Label", true, false):
		if l.text == mot and l.get_parent() is Touche and not l.is_queued_for_deletion():
			return l.get_parent().get_global_rect().get_center()
	return Vector2.ZERO


func _en_bas(x: float, y: float) -> Vector2:
	return salon.ui._page.corps.global_position + Vector2(x, y) * Ui.P


func _sur(o: Dictionary) -> Vector2:
	var p := Vector3(o.x, o.get("y", 0.0) + 0.2, o.z)
	return salon.ui.depuis_piece(salon.camera.unproject_position(p))


func _doigt() -> void:
	salon.partie.pieces = 2000
	PageAmenage._rayon = "assises"
	await _tape(_bouton("Aménager"))
	a = salon.maison.amenage
	_verifie("« Aménager » ouvre le catalogue", a != null and salon.ui.page() is PageAmenage)
	if a == null:
		return
	await _images(60)
	var page: PageAmenage = salon.ui.page()
	for q: Array in PageAmenage.ORDRE:
		page._change_de_rayon(q[0])
		var combien: int = page._choses().size()
		if combien < (5 if q[0] != "reserve" else 0):
			_verifie("le rayon « %s » est rempli (%d)" % [q[1], combien], false)
		for c in page._choses():
			if not ResourceLoader.exists(c.image):
				_verifie("%s a son image" % c.quoi, false)
	page._change_de_rayon("assises")
	await _images(3)
	await _tape(_en_bas(23, 95))
	_verifie("toucher une carte : on l'essaie", a.essai and not a.o.is_empty())
	var cout := a.prix()
	await _tape(_bouton("Acheter"))
	_verifie("on l'achète", not a.essai and salon.partie.pieces == 2000 - cout)
	var o := a.o
	var avant := Vector2(o.x, o.z)
	var de := _sur(o)
	await _touche(de, true)
	await _file(de, de + Vector2(190, 120))
	await _touche(de + Vector2(190, 120), false)
	_verifie("on le fait glisser", Vector2(o.x, o.z).distance_to(avant) > 0.4)
	var a_avant: float = o.a
	await _tape(_bouton("Tourner"))
	_verifie("on le tourne", absf(o.a - a_avant) > 0.1)
	await _tape(_en_bas(75, 97))
	_verifie("on change sa couleur", str(o.c) != "0")
	await _tape(salon.ui.depuis_piece(Vector2(540, 1420)))
	_verifie("toucher à côté le laisse", a.o.is_empty())
	await _tape(_sur(o))
	_verifie("le toucher le reprend", a.o == o)
	await _tape(_bouton("Ranger"))
	_verifie("on le range", salon.partie.foyer.reserve.size() == 1 and a.salle.meubles.size() == 1)
	var lacet := a._lacet_voulu
	de = salon.ui.depuis_piece(Vector2(300, 900))
	await _touche(de, true)
	await _file(de, de + Vector2(260, 0))
	await _touche(de + Vector2(260, 0), false)
	_verifie("un doigt dans le vide fait tourner la vue", absf(a._lacet_voulu - lacet) > 0.4)
	var recul := a._recul_voulu
	await _touche(de, true)
	await _touche(de + Vector2(200, 0), true, 1)
	await _file(de + Vector2(200, 0), de + Vector2(420, 60), 1)
	await _touche(de + Vector2(420, 60), false, 1)
	await _touche(de, false)
	_verifie("deux doigts s'approchent", a._recul_voulu < recul * 0.8)
	de = _en_bas(200, 95)
	await _touche(de, true)
	await _file(de, de - Vector2(600, 0))
	await _touche(de - Vector2(600, 0), false)
	_verifie(
		"le rayon défile, sans rien prendre", salon.ui.page()._etagere.de > 300.0 and a.o.is_empty()
	)
	# un cadre au mur, une fenêtre qu'on déplace
	a.sort("tableau_chat")
	a.achete()
	_verifie("un tableau s'accroche au mur", a.o.has("m") and a.o.y > 0.8)
	a.laisse()
	var f: Dictionary = a.salle.plan.trous[2]
	a._met(a.salle.cadre_de(f))
	var u: float = f.u
	a._vise_voulu = a.salle.milieu()
	a._recul_voulu = a._tout_voir()
	a._lacet_voulu = 0.6
	await _images(90)
	var r := Poser.sur_le_mur(f)
	var la: Vector3 = a.salle.sur_le_mur(int(f.m), r.get_center().x, r.get_center().y)
	de = salon.ui.depuis_piece(salon.camera.unproject_position(la))
	await _touche(de, true)
	await _file(de, de + Vector2(120, -110))
	await _touche(de + Vector2(120, -110), false)
	_verifie("une fenêtre glisse le long du mur", absf(f.u - u) > 0.2 or int(f.m) != 1)
	await _tape(_en_bas(16, 14))
	await _images(10)
	_verifie("la coche verte : c'est fini", salon.maison.amenage == null and salon.chat.visible)


# ---------------------------------------------------------------- les pièces


func _pieces() -> void:
	var p: Partie = salon.partie
	# trop épars pour une boîte : elle teinterait tout le mur derrière eux
	_verifie("les papillons ne tachent pas le mur", Meubles.fiche("papillons").boites.is_empty())
	p.pieces = 0
	salon.maison.construit("chambre")
	_verifie("sans argent, pas de chambre", p.foyer.rang("chambre") < 0)
	p.pieces = 20000
	p.foyer.pieces[0] = Foyer.salon_d_avant()
	_verifie("sans confort non plus", salon.maison.manque("veranda") != "")
	for quoi: String in Foyer.PIECES:
		if quoi in ["salon", "jardin"]:
			continue
		if p.foyer.rang(quoi) < 0:
			p.foyer.pieces.append(Foyer.piece_vide(quoi))
		salon.maison._y_va(p.foyer.rang(quoi))
		await _images(8)
		var b := Lieux.bornes()
		var la: Vector3 = salon.chat.position
		_verifie("%s : ils y sont" % quoi, b.has_point(Vector2(la.x, la.z)))
	var g: Dictionary = p.foyer.ici()
	salon.maison.commence()
	a = salon.maison.amenage
	for quoi: String in ["tableau_grand", "bibliotheque", "canape_nuage", "vase_rond"]:
		if Meubles.tout().has(quoi):
			a.sort(quoi)
			a.achete()
	for i in 8:
		var o: Dictionary = a.salle.plan.objets.pick_random()
		if not o.has("m"):
			o.x = randf_range(-2, 2)
	a.remonte()
	var large: float = g.bornes[2] - g.bornes[0]
	var pieces := p.pieces
	salon.maison.agrandit(true)
	_verifie("on pousse un mur", g.bornes[2] - g.bornes[0] > large + 0.5 and p.pieces < pieces)
	for i in 9:
		salon.maison.agrandit(i % 2 == 0)
	_verifie("pas à l'infini", g.bornes[2] - g.bornes[0] < Maisonnee.GRAND + 0.01)
	for t: Dictionary in g.trous:
		_verifie("la fenêtre du mur %d tient encore" % int(t.m), a.poser._trou_tient(t))
	salon.maison.va_dans(0)
	await _images(140)
	_verifie("on change de pièce sans finir", p.foyer.ou == 0 and salon.maison.amenage != null)
	salon.maison.finit()
	await _images(30)
	var lui: Chat = salon.chat
	print("      ", Lieux.perches.size(), " ", lui.position, " ", salon.piece.salle.meubles.size())
	_verifie("retour au salon", Lieux.perches.size() >= 2 and lui.position.is_finite())


# ---------------------------------------------------------------- une nouvelle partie, une ancienne


func _neuf() -> void:
	if salon:
		salon.queue_free()
		await _images(2)
	Partie.efface()
	Foyer.depart = {}
	salon = SALON.instantiate()
	add_child(salon)
	await _images(5)
	var p: Partie = salon.partie
	_verifie("une pièce vide", p.foyer.ici().objets.size() == 1)
	_verifie("de quoi commencer", p.pieces == Maisonnee.BOURSE and p.foyer.reserve.size() == 5)
	_verifie("on nous le dit", salon.ui._mots.ouvert())
	salon.ui._mots.passe_tout()
	p.dernier_jour = "2001-01-01"
	salon._bonjour(true)
	_verifie("un nouveau jour", salon.ui._mots.ouvert() and p.pieces == Maisonnee.BOURSE + 30)
	salon.ui._mots.passe_tout()
	await _images(10)
	_verifie("et son cadeau", salon.ui.page() is PageCadeau and p.foyer.reserve.size() == 6)
	await _images(60)
	await _tape(_bouton("Le poser"))
	await _images(20)
	a = salon.maison.amenage
	_verifie("qu'on pose aussitôt", a != null and not a.o.is_empty() and not a.essai)
	salon.maison.finit()
	await _images(5)
	_verifie("un défi est réussi", Defis.prets(p) >= 1)
	var n := p.pieces
	salon.ui.va(PageDefis.new.bind(salon.ui))
	await _images(30)
	await _tape(_bouton("Prendre"))
	_verifie("et sa récompense", p.pieces > n and p.foyer.faits.size() == 1)
	var tous := Defis.tous()
	for d in tous:
		Defis.ou_en_est(d, p)
		if d.has("don") and Foyer.fiche(d.don).is_empty():
			_verifie("la récompense « %s » existe" % d.don, false)
	# une partie d'avant la maison
	p.sauve()
	var f := ConfigFile.new()
	f.load(Partie.CHEMIN)
	f.erase_section("maison")
	f.set_value("fin", "version", 1)
	var sait: Dictionary = f.get_value("moments", "sait", {})
	sait.erase("maison")
	f.set_value("moments", "sait", sait)
	f.set_value("affaires", "pieces", 77)
	f.save(Partie.CHEMIN)
	salon.queue_free()
	await _images(2)
	salon = SALON.instantiate()
	add_child(salon)
	await _images(5)
	p = salon.partie
	_verifie("avant, on avait des meubles : ils sont en réserve", p.foyer.garde_l_ancien_salon())
	_verifie("la pièce est vide", p.foyer.ici().objets.size() == 1)
	_verifie("et des étrennes", p.pieces == 77 + Maisonnee.ETRENNES)
	salon.ui._mots.passe_tout()
	salon.maison.commence()
	salon.maison.amenage.remet_le_salon_d_avant()
	a = salon.maison.amenage
	_verifie("le salon d'avant revient d'un coup", a.salle.meubles.size() > 10)
	a.annule()
	_verifie("et repart d'un coup", a.salle.meubles.size() == 1)
	salon.maison.finit()


# ---------------------------------------------------------------- y vivre

# ---------------------------------------------------------------- le jardin


func _attend(quoi: Callable, au_plus := 600) -> bool:
	for i in au_plus:
		if quoi.call():
			return true
		await get_tree().process_frame
	return quoi.call()


func _dehors() -> bool:
	return Lieux.au_jardin() and not salon.ui.rideau.ferme


func _jardin() -> void:
	var f: Foyer = salon.partie.foyer
	var sorties: Sorties = salon.maison.sorties
	_verifie("un jardin, dès le début", f.rang("jardin") > 0)
	_verifie("le salon a une porte-fenêtre", not Sorties.la_porte(f.ici()).is_empty())
	sorties.passe()
	_verifie(
		"ils courent à la porte",
		salon.duo.chats.any(
			func(c: Chat) -> bool: return not c._plan.is_empty() or c.etat == "marche"
		)
	)
	_verifie("les voilà dehors", await _attend(_dehors))
	await _images(90)
	for c: Chat in salon.duo.chats:
		var p := c.global_position
		_verifie(
			"%s est au jardin" % c.qui, c.visible and Lieux.bornes().has_point(Vector2(p.x, p.z))
		)
	for quoi: String in ["porte", "roule", "cloture"]:
		_verifie("un coin pour « %s »" % quoi, Lieux.a(quoi))
	_verifie("l'herbe sous les pattes", Jardin.pas(salon.piece.salle, Vector3(0, 0, -1)) == "herbe")
	await _au_catalogue()
	salon.ui._mots.passe_tout()
	sorties.passe()
	_verifie("et retour au salon", await _attend(func() -> bool: return not Lieux.au_jardin()))
	_verifie("dans la même pièce", f.ou == f.dernier)
	# une vieille partie n'avait pas de jardin
	var d := f.ecrit()
	d.pieces = d.pieces.filter(func(p: Dictionary) -> bool: return p.genre != "jardin")
	var vieux := Foyer.new()
	vieux.lit(d)
	_verifie("les vieilles parties en ont un aussi", vieux.rang("jardin") >= 0)


## Chaque rayon s'ouvre ; chaque chose se pose, ou dit pourquoi.
func _au_catalogue() -> void:
	salon.partie.pieces = 9999999
	salon.maison.commence()
	await _images(6)
	a = salon.maison.amenage
	var page: PageAmenage = salon.ui._page
	for q: Array in PageAmenage.DEHORS:
		page._change_de_rayon(q[0])
		await _images(1)
		if q[0] != "reserve" and page._choses().is_empty():
			_verifie("le rayon %s n'est pas vide" % q[0], false)
	var refuse := []
	for quoi: String in Meubles.tout():
		var ce := Meubles.fiche(quoi)
		if not ce.get("jardin", false) or ce.rayon in ["clotures", "facade"]:
			continue
		a.vide_tout()
		a.sort(quoi)
		if a.essai:
			a.achete()
		elif Foyer.nom_de(a.o) != quoi:  # il était dans la réserve : posé tout de suite
			refuse.append(quoi)
	_verifie("tout ce qui est du jardin s'y pose %s" % [refuse], refuse.is_empty())
	a.vide_tout()
	a.sort("clotures/haie")
	_verifie(
		"une haie tout autour",
		a.salle.plan.clotures.all(func(c: Dictionary) -> bool: return c.i == "haie")
	)
	a.mur = 1
	a.sort("clotures/pierre")
	var l: Array = a.salle.plan.clotures
	_verifie("un mur de pierre d'un seul côté", l[0].i == "haie" and l[1].i == "pierre")
	a.mur = -1
	a.sort("sols/prairie")
	_verifie("une prairie", a.salle.plan.sol.i == "prairie")
	a.annule()
	_verifie("on annule", a.salle.plan.sol.i == "gazon")
	a.sort("lustre")
	_verifie("pas de lustre dehors", not a.essai)
	salon.maison.finit()
	await _images(20)


## Une pièce meublée au hasard, comme quelqu'un qui aurait tout acheté sans réfléchir.
func _au_hasard(combien: int) -> void:
	salon.partie.pieces = 90000
	salon.maison.commence()
	a = salon.maison.amenage
	var noms := Meubles.tout().keys().filter(
		func(i: String) -> bool:
			var ce := Meubles.fiche(i)
			if ce.rayon in ["ouvertures", "clotures", "facade"]:
				return false
			if Lieux.au_jardin():
				return ce.rayon in PageAmenage.DU_JARDIN
			return not ce.get("jardin", false)
	)
	noms.shuffle()
	for quoi: String in ["tapis/soleil"] + noms.slice(0, combien):
		a.sort(quoi)
		if a.essai:
			if randf() < 0.6 and Meubles.fiche(Foyer.nom_de(a.o)).get("pose", "") == "sol":
				_pousse(Vector3(randf_range(-2.2, 2.2), 0, randf_range(-1.8, 2.4)))
			a.achete()
		salon.ui._mots.passe()
	salon.maison.finit()
	var f := (
		FileAccess.open(OS.get_environment("TMP_PLAN"), FileAccess.WRITE)
		if OS.has_environment("TMP_PLAN")
		else null
	)
	if f:
		f.store_string(JSON.stringify(salon.partie.foyer.ici()))


## La caméra voit au moins un bout de lui : sa tête, son dos ou sa croupe.
func _se_voit(c: Chat) -> bool:
	var oeil: Vector3 = salon.camera.position
	for part: float in [0.0, 0.3, 0.6, 1.0]:
		var p := c.visage().lerp(c.croupe(), part)
		var loin := oeil.distance_to(p)
		var libre := true
		for b in Lieux.chez.boites:
			if b.m.visible and not (b.feuille or b.mince) and b.m != Lieux.perche(c.etage).get("m"):
				libre = libre and Lieux.coupe(b, oeil, (p - oeil) / loin) > loin - 0.05
		if libre:
			return true
	return false


func _qui_cache(c: Chat) -> String:
	var oeil: Vector3 = salon.camera.position
	var p := c.visage()
	for b in Lieux.chez.boites:
		if b.m.visible and not (b.feuille or b.mince) and b.m != Lieux.perche(c.etage).get("m"):
			if Lieux.coupe(b, oeil, oeil.direction_to(p)) <= oeil.distance_to(p) - 0.05:
				return b.m.o.i
	return ""


func _vie(n: int) -> void:
	seed(100 + n * 7 + int(OS.get_environment("GRAINE")))
	if n >= 4:
		salon.maison._y_va(salon.partie.foyer.rang("jardin"))
	_au_hasard([14, 26, 40, 60][n % 4])
	await _images(3)
	var duree := (
		30 * int(OS.get_environment("SECONDES") if OS.has_environment("SECONDES") else "420")
	)
	salon.maison.allees.set_process(false)  # la chatière a son essai (test_vie)
	var eux: Array[Chat] = salon.duo.chats
	var pres := [INF, INF]
	var marche := [0, 0]
	var longue := 0
	var ancres := [Vector3.INF, Vector3.INF]
	var caps := [0.0, 0.0]
	var vole := 0.0
	var hier := [Vector3.ZERO, Vector3.ZERO]
	var depuis := [0, 0]
	var monte := {}
	var fait := {}
	var quand := ""
	print(
		"      %d meubles, %d perchoirs" % [salon.piece.salle.meubles.size(), Lieux.perches.size()]
	)
	var vu := Vector2i.ZERO
	var caches := {}
	var heurts := Heurts.new(salon.duo)
	for t in duree:
		await get_tree().process_frame
		heurts.releve("%d s" % (t / 30))
		if t % 9 == 0:
			var la := _se_voit(salon.chat)
			vu += Vector2i(int(la), 1)
			if not la:
				var c: Chat = salon.chat
				var dv: Vector3 = salon._detour_voulu
				var cle := (
					"%s, %s, %s"
					% [
						c.etat,
						_qui_cache(c),
						(
							"repli"
							if dv == Vector3(0.0, 0.6, 0.45)
							else ("lent" if dv.distance_to(salon._detour) > 0.2 else "la")
						)
					]
				)
				caches[cle] = caches.get(cle, 0) + 1
		for i in eux.size():
			var c := eux[i]
			var libre := c.allure.saut <= 0.0 and not c.cascade.actif() and c.endroit != "coussin"
			# un détour peut être long, quand l'autre bouche le passage ; mais il avance
			# s'il tourne (avant de se coucher, après sa queue), il n'est pas coincé non plus
			var vire := absf(angle_difference(c.allure.cap, caps[i])) > 0.6
			if c.etat != "marche" or c.allure.place.distance_to(ancres[i]) > 0.30 or vire:
				marche[i] = 0
				ancres[i] = c.allure.place
				caps[i] = c.allure.cap
			if c.allure.en_route() and c.allure._halte <= 0.0:  # les pauses, il les choisit
				marche[i] += 1
			if marche[i] == 30 * 6:
				print(
					(
						"      %s n'arrive pas : étage %d %s à %s, cap %.2f, vers %s, touche %s, %s"
						% [
							c.qui,
							c.etage,
							Lieux.perche(c.etage).get("m", c),
							c.position,
							c.rotation.y,
							c._etape.get("vers"),
							Heurts.autour(c),
							c._etape
						]
					)
				)
			longue = maxi(longue, marche[i])
			fait[c.etat] = true
			if c.etage > 0:
				monte[c.etage] = true
			var ici: Vector3 = c._os("bassin")
			var pose: bool = libre and not c.etat in ["marche", "debout"]
			if c._etape.get("fais") == "scene":  # dans une bagarre pour rire, il roule sur le dos
				pose = false
			depuis[i] = depuis[i] + 1 if pose else 0
			if c.allure._d_change < 0.5 and c.allure.progres < 1.0:
				depuis[i] = 0
			if depuis[i] > 6:
				var va: float = ici.distance_to(hier[i]) * 30.0
				if va > maxf(vole, 0.70):
					print(
						"      %.2f m/s %s %s %.1f s %s" % [va, c.qui, c.etat, t / 30.0, c._etape]
					)
				vole = maxf(vole, va)
			hier[i] = ici
			if c.etage == Lieux.SOL and libre and not c._etape.has("geste"):  # il s'y frotte
				# posé, c'est son bassin qui compte : son repère, lui, glisse d'une posture à l'autre
				var la := c.position if c.etat in ["marche", "debout"] else ici
				var d := Lieux.meubles(Vector2(la.x, la.z))
				if d < pres[i]:
					pres[i] = d
					quand = (
						"%s %s %.1f s (%.2f %.2f)"
						% [c.qui, c.etat, t / 30.0, c.position.x, c.position.z]
					)
					if d < (0.03 if n % 4 < 2 and c.etat != "saut" else 0.0):
						print("      %.3f %s %s" % [d, quand, c._etape])
	print("      fait : ", fait.keys(), " ; montés sur ", monte.size(), " ; au plus près ", quand)
	var cl := caches.keys()
	cl.sort_custom(func(x: String, y: String) -> bool: return caches[x] > caches[y])
	print(
		"      caché : ",
		cl.slice(0, 7).map(func(x: String) -> String: return "%s ×%d" % [x, caches[x]])
	)
	heurts.dit(int(OS.get_environment("HEURTS")) if OS.has_environment("HEURTS") else 6)
	var part := vu.x * 100.0 / vu.y
	_verifie("on le voit presque toujours (%.0f %%)" % part, part > (90 if n % 4 < 2 else 85))
	_verifie("ils vivent leur vie", fait.size() >= 6)
	_verifie("ils grimpent", monte.size() >= mini(1, Lieux.perches.size() / 3))
	_verifie("ils avancent vers leur but (%.0f s de surplace)" % (longue / 30.0), longue < 30 * 8)
	_verifie("posés, ils restent où ils sont (%.2f m/s)" % vole, vole < 0.70)
	_verifie(
		"ils ne traversent aucun meuble (%.3f m)" % minf(pres[0], pres[1]),
		minf(pres[0], pres[1]) >= (0.03 if n % 4 < 2 else 0.0)  # pleine à craquer, on se serre
	)
	var b := Lieux.bornes()
	for c in eux:
		_verifie("%s est dans la pièce" % c.qui, b.has_point(Vector2(c.position.x, c.position.z)))
