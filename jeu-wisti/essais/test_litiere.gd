extends "res://essais/test_vie.gd"
## Le coin des chats : la pièce est là dès le début, à un doigt de distance ; ils se servent du bac ;
## et on le nettoie vraiment, pelletée après pelletée, avec un doigt de tous les jours.
## godot --headless --fixed-fps 30 --path . res://essais/test_litiere.tscn -- coin
## parties : coin note visites petits nettoie quitte sale

const LES_MIENNES := ["coin", "note", "visites", "petits", "nettoie", "quitte", "sale"]

var bruit := 0.0  ## le doigt tremble de tant de points


func _ready() -> void:
	Partie.efface()
	Meteo.forcee = "soleil"
	ecran_du_telephone(get_window())
	if not Duo.possible():
		print("ECHECS 0 (Bibou n'est pas là : sa robe est hors du dépôt)")
		get_tree().quit()
		return
	await _ouvre_le_salon()
	var quoi := OS.get_cmdline_user_args()
	for q in LES_MIENNES if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		if q in LES_MIENNES:
			await call("_" + q)
		else:
			_verifie("partie inconnue : %s" % q, false)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


# ---------------------------------------------------------------- les outils


func _lit() -> Litiere:
	return salon.maison.litiere


func _notee() -> Dictionary:
	return Litiere.bacs(salon.partie.foyer)[0]


func _la() -> bool:
	return salon.partie.foyer.ici().genre == Foyer.LITIERE


func _y_va() -> void:
	if not _la():
		_lit().y_va()
		await _attend(func() -> bool: return _la() and not salon.ui.occupe(), 6)
	await _images(20)


## Un bouton de la pièce, touché pour de bon ; faux s'il n'est pas là.
func _tape_le_bouton(mots: String) -> bool:
	for t in salon.ui.outils.find_children("*", "Touche", true, false):
		for l in t.find_children("*", "Label", true, false):
			if l.text == mots and t.is_visible_in_tree():
				await _coup(t.get_global_rect().get_center())
				return true
	return false


func _met(n: int, enfoui := [0.0, 0.3, 1.0]) -> void:
	var o := _notee()
	Bac.mottes_de(o).clear()
	for i in n:
		Bac.ajoute(o, Vector2.INF, enfoui[i % enfoui.size()])
	if _lit().ici():
		_lit().ici().a_jour()
	await _images(3)


## Ce point du bac, sous le doigt.
func _au_doigt(p: Vector2) -> Vector2:
	var monde: Vector3 = _lit().jeu.to_global(Vector3(p.x, Bac.SABLE + 0.02, p.y))
	return salon.ui.depuis_piece(salon.camera.unproject_position(monde))


## Le doigt suit ces points, à tant de mètres par seconde.
func _promene(l: Array, vite := 0.45) -> void:
	var d := _au_doigt(l[0])
	_touche(d, true)
	await _images(2)
	for i in range(1, l.size()):
		var n := maxi(ceili((l[i] as Vector2).distance_to(l[i - 1]) / vite * 30.0), 1)
		for k in n:
			var q := _au_doigt((l[i - 1] as Vector2).lerp(l[i], (k + 1.0) / n))
			q += Vector2(randf_range(-bruit, bruit), randf_range(-bruit, bruit))
			_glisse(d, q)
			d = q
			await get_tree().process_frame
	_touche(d, false)
	await _images(2)


func _seau() -> Vector2:
	var p: Vector3 = _lit().jeu._place_du_seau()
	return Vector2(p.x, p.z)


## Comme quelqu'un : on va vers une motte qu'on voit, on la prend, on secoue, et au seau.
func _nettoie_tout(patience := 60) -> void:
	var jeu: Nettoyage = _lit().jeu
	for tour in patience:
		if jeu.phase != Nettoyage.RAMASSE:
			break
		var vues := jeu.bac.liste().filter(func(q: Array) -> bool: return q[3] < 0.6)
		var de := Vector2(randf_range(-0.14, 0.14), 0.24)
		var vers := Vector2(randf_range(-0.14, 0.14), -0.18)
		if not vues.is_empty():
			vers = Vector2(vues[0][0], vues[0][1])
			de = Vector2(vers.x, minf(vers.y + 0.16, 0.28))
		var apres := (vers + Vector2(0, -0.05)).max(Vector2(-0.2, -0.24))
		await _promene([de, vers, apres])
		if jeu.charge():
			var ici := apres
			var l := [ici]
			for k in 5:
				l.append(ici + Vector2(0.03 if k % 2 else -0.03, 0.0))
			await _promene(l + [_seau()], 0.6)
			await _attend(func() -> bool: return not jeu.charge() and jeu._t_vide < 0.0, 3)


func _verse_partout() -> void:
	var l := []
	for j in 6:
		var z := lerpf(0.25, -0.25, j / 5.0)
		l.append(Vector2(-0.16 if j % 2 else 0.16, z))
		l.append(Vector2(0.16 if j % 2 else -0.16, z))
	await _promene(l, 0.32)


# ---------------------------------------------------------------- les parties


## Une partie toute neuve : la pièce existe, on y va d'un doigt, et on en revient.
## Pendant le titre, l'image prend tout l'écran ; ensuite, les boutons doivent être dans son cadre.
func _apres_le_titre() -> void:
	salon.ouvre(false, true)
	await _images(20)
	salon.ui.ouverture.fini.emit()
	await _images(5)
	while salon.ui._mots.ouvert():
		salon.ui._mots.passe()
	var o: Outils = salon.ui.outils
	var dans := Rect2(Vector2.ZERO, salon.ui.cadre.size)
	var bouton: Control = o._coin.get_child(0)
	_verifie("après le titre, le bouton est dans l'image", dans.encloses(bouton.get_rect()))
	_verifie("l'heure aussi", dans.encloses(o._heure.get_rect()) and o.is_visible_in_tree())


func _texte(l: Label) -> String:
	return l.text.replace("\n", " ")


func _coin() -> void:
	var neuve := Foyer.new()
	_verifie(
		"une maison toute neuve a déjà son coin des chats",
		neuve.pieces.any(func(p: Dictionary) -> bool: return p.genre == Foyer.LITIERE)
	)
	var f: Foyer = salon.partie.foyer
	_verifie("une ancienne maison le reçoit aussi", f.rang(Foyer.LITIERE) >= 0)
	_verifie("il y a un bac dedans", Litiere.bacs(f).size() == 1)
	await _apres_le_titre()
	salon.ui.maison()
	await _images(30)
	_verifie("le bouton « litière » est là, à la maison", await _tape_le_bouton("litière"))
	await _attend(_la, 6)
	_verifie("et il y mène tout droit", _la())
	await _attend(func() -> bool: return not salon.ui.occupe(), 5)
	await _images(40)
	_verifie("les deux chats y sont", duo.chats.all(func(c: Chat) -> bool: return c.visible))
	_verifie("on y voit le bac", _lit().ici() != null)
	while salon.ui._mots.ouvert():  # le premier bonjour, après le titre
		print("      ", salon.ui._mots.find_children("*", "Label", true, false).map(_texte))
		salon.ui._mots.passe()
		await _images(20)
	_verifie("là-bas, il ramène au salon", await _tape_le_bouton("salon"))
	await _attend(func() -> bool: return not _la(), 6)
	_verifie("et on y est", not _la())
	f.vide(f.pieces[f.rang(Foyer.LITIERE)])
	_verifie("tout ranger ne leur prend pas leur bac", Litiere.bacs(f).size() == 1)
	var plan := PagePlan.OU
	var seuls := true
	for a: String in plan:
		for b: String in plan:
			seuls = seuls and (a == b or not (plan[a] as Rect2).intersects(plan[b]))
	_verifie("sur le plan, chaque pièce a sa place", seuls and plan.has(Foyer.LITIERE))
	_verifie(
		"toutes les pièces sont sur le plan",
		Foyer.PIECES.keys().all(func(g: String) -> bool: return plan.has(g))
	)


## Ce que la sauvegarde en garde.
func _note() -> void:
	await _met(4)
	salon.partie.litiere = {t = 77.0, fois = 5, propre = 2}
	var avant := str(Bac.mottes_de(_notee()).map(func(q: Array) -> Array: return q.map(_rond2)))
	salon.sauve()
	var p := Partie.new()
	p.charge()
	var l := Bac.mottes_de(Litiere.bacs(p.foyer)[0])
	var apres := str(l.map(func(q: Array) -> Array: return q.map(_rond2)))
	_verifie("les mottes sont gardées, chacune à sa place", avant == apres and l.size() == 4)
	_verifie(
		"et le nombre de visites aussi", int(p.litiere.fois) == 5 and int(p.litiere.propre) == 2
	)
	var o := {i = Foyer.BAC, mottes = [[0, 0, 0, 0, 0], "non", [NAN, 0, 0, 0, 0], [1, 2]]}
	_verifie("une motte abîmée est oubliée, pas les autres", Bac.mottes_de(o).size() == 1)
	o = _notee()
	Bac.mottes_de(o).clear()
	Litiere.en_ton_absence(salon.partie, 11.0 * 3600.0)
	var n := Litiere.combien(salon.partie.foyer)
	_verifie("une nuit sans toi : quelques mottes (%d)" % n, n >= 2 and n <= 5)
	for i in 30:
		Litiere.en_ton_absence(salon.partie, 86400.0)
	n = Litiere.combien(salon.partie.foyer)
	_verifie("un mois sans toi : le bac est plein, pas plus (%d)" % n, n == Bac.PLEIN - 1)
	var mots := Nouvelles.a_venir(salon.partie, true, Time.get_unix_time_from_system())
	_verifie("les nouvelles partent toujours", not mots.is_empty())
	Bac.mottes_de(o).clear()
	var bien := true
	for i in 40:
		Bac.mottes_de(o).clear()
		for k in Bac.PLEIN:
			Bac.ajoute(o)
		for q: Array in Bac.mottes_de(o):
			bien = bien and Bac.y_est(Vector2(q[0], q[1]), 0.02)
	_verifie("chaque motte est toujours dans le bac", bien)


func _rond2(v: Variant) -> float:
	return snappedf(v, 0.001)


## Ils y vont, l'un puis l'autre, et en ressortent par terre.
func _visites() -> void:
	await _y_va()
	for tour in 4:
		var c: Chat = duo.chats[tour % 2]
		var autre: Chat = c.compagnon
		await _met(tour)
		for x in duo.chats:
			await _pret(x)
		var coin := autre.lieux.accessible(Vector3(-1.4, 0, 1.2))
		Duo.met(autre, "assis", coin, 0.0)
		autre.automatique = false
		await _images(20)
		_lit()._qui = null
		var part := _lit()._visite(c, _lit().ici())
		_verifie("%s peut y aller (%d)" % [c.qui, tour], part)
		var etage := Litiere.etage_de(_lit().ici())
		var entre := await _attend(func() -> bool: return c.etage == etage, 14)
		for essai in 3:
			if entre:
				break
			# un jeu l'en a détourné : dans le jeu aussi, il y retourne
			await _attend(func() -> bool: return not c._joue() and c.etage == Lieux.SOL, 20)
			c.oublie()
			_lit()._visite(c, _lit().ici())
			entre = await _attend(func() -> bool: return c.etage == etage, 14)
		_verifie("%s entre dans le bac (%d)" % [c.qui, tour], entre)
		var dedans := true
		var une := await _attend(
			func() -> bool:
				if c.etage == etage and c.etat not in ["saut", "marche"]:
					var p := _lit().ici().to_local(c.position)
					dedans = dedans and Bac.y_est(Vector2(p.x, p.z), 0.02)
				return Litiere.combien(salon.partie.foyer) == tour + 1,
			25
		)
		_verifie("une motte de plus (%d)" % tour, une)
		_verifie("il reste bien dedans (%d)" % tour, dedans)
		var sort := await _attend(
			func() -> bool: return c.etage == Lieux.SOL and not _lit()._qui, 25
		)
		_verifie("%s la recouvre et ressort (%d)" % [c.qui, tour], sort)
		autre.automatique = true
		var q: Array = _lit().ici().liste()[-1]
		_verifie("elle est au moins un peu enterrée (%.2f)" % q[3], q[3] > 0.15)


## Tout petits, ils y arrivent aussi.
func _petits() -> void:
	Croissance.forces = {wisti = 3.0, bibou = 6.0}
	await _ouvre_le_salon()
	await _y_va()
	_verifie("ils sont tout petits", duo.chats.all(func(c: Chat) -> bool: return c.taille < 0.9))
	for tour in 2:
		var c: Chat = duo.chats[tour]
		await _pret(c)
		if not _lit()._visite(c, _lit().ici()):
			_verifie("%s, tout petit, peut y aller" % c.qui, false)
			continue
		var n := Litiere.combien(salon.partie.foyer)
		var une := await _attend(
			func() -> bool: return Litiere.combien(salon.partie.foyer) == n + 1, 40
		)
		_verifie("%s, tout petit, y arrive" % c.qui, une)
		await _attend(func() -> bool: return c.etage == Lieux.SOL and not _lit()._qui, 25)


## La partie entière, au doigt, trois fois : ça finit toujours, et on y gagne.
func _nettoie() -> void:
	await _y_va()
	for tour in 3:
		bruit = [0.0, 6.0, 14.0][tour]
		await _met([1, 5, Bac.PLEIN][tour])
		await _images(20)
		var sous: int = salon.partie.pieces
		salon.ui.maison()
		await _images(30)
		_verifie("on touche « nettoyer » (%d)" % tour, await _tape_le_bouton("nettoyer"))
		var jeu: Nettoyage = _lit().jeu
		if jeu == null:
			_verifie("et ça commence (%d)" % tour, false)
			return
		_verifie("le panneau est là (%d)" % tour, salon.ui.page() is PageLitiere)
		await _attend(
			func() -> bool: return jeu.phase == Nettoyage.RAMASSE and jeu._k_vue >= 1.0, 30
		)
		await _nettoie_tout()
		var reste := jeu.bac.combien()
		if reste:
			print(
				"      restent : ", jeu.bac.liste(), " charge ", jeu.charge(), " phase ", jeu.phase
			)
		_verifie("toutes les mottes sont au seau (%d, reste %d)" % [tour, reste], reste == 0)
		_verifie("le compte y est (%d)" % tour, jeu.jetees == jeu.total)
		await _attend(func() -> bool: return jeu.phase == Nettoyage.VERSE, 3)
		await _images(20)
		for essai in 5:
			if jeu.phase == Nettoyage.VERSE:
				await _verse_partout()
		_verifie("la litière propre est versée (%d)" % tour, jeu.phase == Nettoyage.FINI)
		_verifie("des étoiles (%d : %d)" % [tour, jeu.etoiles], jeu.etoiles in [1, 2, 3])
		await _images(60)
		var plus: int = salon.partie.pieces - sous  # une envie comblée peut en rapporter d'autres
		_verifie("les pièces sont gagnées (%d : %d)" % [jeu.gagne, plus], plus >= jeu.gagne)
		await _finit(tour)


func _finit(tour: int) -> void:
	var trouve := false
	for b in salon.ui.page().find_children("*", "Touche", true, false):
		for l in b.find_children("*", "Label", true, false):
			if l.text == "Terminer" and not trouve:
				trouve = true
				await _coup(b.get_global_rect().get_center())
	_verifie("« Terminer » (%d)" % tour, trouve)
	await _images(40)
	_verifie("on est revenu dans la pièce (%d)" % tour, _lit().jeu == null and salon.ui.en_jeu())
	_verifie("rien ne traîne (%d)" % tour, _lit().get_child_count() == 0)
	_lit()._memoire().t = 999.0
	_lit()._qui = null
	for c in duo.chats:
		await _pret(c)


## Partir au milieu, la pelle pleine : rien n'est perdu.
func _quitte() -> void:
	await _y_va()
	await _met(3, [0.0])
	_lit().nettoie()
	var jeu: Nettoyage = _lit().jeu
	await _attend(func() -> bool: return jeu.phase == Nettoyage.RAMASSE and jeu._k_vue >= 1.0, 30)
	var q: Array = jeu.bac.liste()[0]
	var la := Vector2(q[0], q[1])
	await _promene([Vector2(la.x, minf(la.y + 0.16, 0.28)), la, la + Vector2(0, -0.05)])
	_verifie("elle porte quelque chose", jeu.charge())
	salon.ui.recule()
	await _images(20)
	_verifie("le bouton du téléphone fait sortir du jeu", _lit().jeu == null and salon.ui.en_jeu())
	var n := Litiere.combien(salon.partie.foyer)
	_verifie("les trois mottes sont encore dans le bac (%d)" % n, n == 3)
	await _met(0)
	_lit().nettoie()
	_verifie("un bac propre ne se nettoie pas", _lit().jeu == null)
	await _met(2)
	salon.maison.va_dans(salon.partie.foyer.rang("salon"))
	await _attend(func() -> bool: return not _la(), 6)
	_lit().nettoie()
	_verifie("pas de bac ici, pas de jeu", _lit().jeu == null)


## Trop sale : il boude, et n'ajoute rien.
func _sale() -> void:
	await _y_va()
	await _met(Litiere.TROP)
	for c in duo.chats:
		await _pret(c)
	var c := salon.chat as Chat
	_verifie("il s'approche", _lit()._visite(c, _lit().ici()))
	var boude := await _attend(func() -> bool: return c._etape.get("litiere", "") == "boude", 20)
	_verifie("il s'assoit devant et te regarde", boude)
	await _attend(func() -> bool: return _lit()._qui == null, 15)
	_verifie("rien de plus dans le bac", Litiere.combien(salon.partie.foyer) == Litiere.TROP)
	_verifie("l'ampoule s'allume", salon.ui.veut_quelque_chose())
	_verifie("et le conseil en parle", "litière" in Conseils.donne(salon.partie, c, false))
