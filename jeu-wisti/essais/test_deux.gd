extends "res://essais/test_mains.gd"
## Wisti et Bibou ensemble : on passe de l'un à l'autre avec un vrai doigt, chacun a sa faim, son
## amitié et sa sauvegarde, on sort avec l'un pendant que l'autre garde la maison.
## godot --headless --fixed-fps 30 --path . res://essais/test_deux.tscn -- doigt
## parties : doigt soins partie sortie vie jouets

const MORCEAUX := ["doigt", "soins", "partie", "sortie", "vie", "jouets"]

var duo: Duo
var _suivis := {}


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
	for q in MORCEAUX if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		if q in MORCEAUX:
			await call("_" + q)
		else:
			_verifie("partie inconnue : %s" % q, false)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _ouvre_le_salon() -> void:
	if salon:
		salon.queue_free()
		await _images(3)
	_suivis = {}
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	duo = salon.duo
	await _images(60)
	salon.ui.guide.set_process(false)
	salon.ui._mots.passe_tout()
	for c in duo.chats:
		c._attendu = false
	_suit(salon.chat)
	await _images(10)


## Le doigt vise maintenant ce chat-là, sur sa vraie peau.
func _suit(c: Chat) -> void:
	chat = c
	if _suivis.has(c):
		_peau = c._maille
	else:
		_suivis[c] = true
		_prepare()
	# la forme de Bibou n'est pas celle de Wisti
	var a := _peau.mesh.surface_get_arrays(0)
	_sommets = a[Mesh.ARRAY_VERTEX]
	var k := _peau.find_blend_shape_by_name("bibou")
	if c.qui == "bibou" and k >= 0:
		var f: PackedVector3Array = _peau.mesh.surface_get_blend_shape_arrays(0)[k][0]
		var pareil := (_peau.mesh as ArrayMesh).blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for i in _sommets.size():
			_sommets[i] = f[i] if pareil else _sommets[i] + f[i]


func _coup(d: Vector2) -> void:
	_touche(d, true)
	await _images(3)
	_touche(d, false)
	await _images(2)


## Un point de lui que l'autre ne cache pas.
func _bien_vu(c: Chat) -> Vector2:
	_suit(c)
	await _images(2)
	for i in 30:
		var d := _sur_lui()
		if d == Vector2.INF:
			break
		var p: Vector2 = salon.ui.vers_piece(d)
		var o: Vector3 = salon.camera.project_ray_origin(p)
		var v: Vector3 = salon.camera.project_ray_normal(p)
		var lui := c.touche(o, v)
		var l := c.compagnon.touche(o, v)
		if lui and (l.is_empty() or o.distance_to(lui.point) < o.distance_to(l.point) - 0.01):
			return d
	return Vector2.INF


func _cote_a_cote() -> void:
	for c in duo.chats:
		c.oublie()
		c.automatique = false
	Duo.met(duo.chats[0], "assis", Vector3(-0.24, 0, 0.05), 0.2)
	Duo.met(duo.chats[1], "assis", Vector3(0.26, 0, 0.05), -0.2)
	await _images(70)


# ---------------------------------------------------------------- les parties


## De loin, de près, et par le petit rond : c'est toujours celui qu'on touche.
func _doigt() -> void:
	salon.ui.maison()
	await _cote_a_cote()
	for tour in 6:
		var c: Chat = duo.chats[(tour + 1) % 2]
		var d := await _bien_vu(c)
		await _coup(d)
		_verifie(
			"de loin, on touche %s : c'est lui (%s)" % [c.qui, salon.chat.qui],
			salon.chat == c and Duo.nom == Duo.NOMS[c.qui] and salon.ui.avec
		)
		salon.ui.maison()
		await _images(40)
	salon.ui.avec_wisti()
	await _images(60)
	Duo.met(duo.chats[0], "assis", Vector3(-0.15, 0, 0.05), 0.0)
	Duo.met(duo.chats[1], "assis", Vector3(0.17, 0, 0.0), 0.0)
	await _images(60)
	var passe := 0
	var vus := 0
	for tour in 8:
		var c := duo.autre()
		var d := await _bien_vu(c)
		if d == Vector2.INF:
			d = await _bien_vu(salon.chat)
			salon.occupe_toi_de(c)
			await _images(50)
			continue
		vus += 1
		await _coup(d)
		passe += int(salon.chat == c)
		await _images(50)
	_verifie("de près aussi : %d fois sur %d" % [passe, vus], vus > 2 and passe == vus)
	salon.ui.maison()
	await _images(40)
	var avant: Chat = salon.chat
	for b: BaseButton in salon.ui._page.find_children("*", "BaseButton", true, false):
		if b is Page.Voisin:
			await _coup(b.get_global_rect().get_center())
			break
	await _images(20)
	_verifie("le petit rond passe à l'autre", salon.chat != avant)
	_verifie("sa carte porte son nom", salon.ui._page.find_child("Nom", true, false) != null)
	# rater le chat ne change pas de chat
	avant = salon.chat
	salon.ui.avec_wisti()
	Duo.met(duo.chats[0], "assis", Vector3(0.1, 0, 0.05), 0.0)  # aucun des deux n'est là où l'on touche
	Duo.met(duo.chats[1], "assis", Vector3(0.42, 0, 0.0), 0.0)
	await _images(50)
	await _coup(Vector2(120, 1500))
	_verifie("à côté, rien ne change", salon.chat == avant)


## Chacun a sa faim, son amitié ; on les caresse, on les nourrit et on les porte tous les deux.
func _soins() -> void:
	var p: Partie = salon.partie
	for c in duo.chats:
		var l := c.compagnon
		await _cote_a_cote()
		salon.occupe_toi_de(c)
		salon.ui.avec_wisti()
		await _images(60)
		var ici := c.affection
		var la := l.affection
		for i in 5:
			var d := await _bien_vu(c)
			var ou := d
			_touche(d, true)
			for k in 24:
				await get_tree().process_frame
				var veut := d + Vector2(sin(k * 0.5) * 90.0, 0)
				_glisse(ou, veut)
				ou = veut
			_touche(d, false)
			await _images(4)
		_verifie(
			(
				"caresser %s ne compte que pour lui (+%.1f, +%.1f)"
				% [c.qui, c.affection - ici, l.affection - la]
			),
			c.affection > ici + 0.2 and l.affection - la < 0.2
		)
		_verifie("la partie le sait", absf(p.besoins[c.qui].affection - c.affection) < 0.5)
		# le repas : il y va, et c'est lui que ça nourrit
		p.besoins[c.qui].ventre = 0.2
		p.besoins[l.qui].ventre = 0.2
		p.affaires.croquettes = 3
		c.automatique = true
		l.automatique = true
		salon.sort_objet("croquettes")
		for i in 90 * 30:
			await get_tree().process_frame
			if p.besoins[c.qui].ventre > 0.6:
				break
		_verifie(
			(
				"%s mange, l'autre non (%.2f, %.2f)"
				% [c.qui, p.besoins[c.qui].ventre, p.besoins[l.qui].ventre]
			),
			p.besoins[c.qui].ventre > 0.6 and p.besoins[l.qui].ventre < 0.3
		)
		salon.range_objet()
		# dans les mains
		await _cote_a_cote()
		salon.ui.avec_wisti()
		await _images(60)
		var d := await _bien_vu(c)
		var t := await _garde(d, 1.9)
		await _images(30)
		_verifie(
			"on prend %s (%.1f s), pas l'autre" % [c.qui, t], c.porter.actif and not l.porter.actif
		)
		_touche(d, false)
		await _images(90)
		_verifie("et on le repose", not c.porter.actif and c.position.y < 0.02)


## On referme, on rouvre : chacun retrouve ce qu'il était, et on est avec le même.
func _partie() -> void:
	var p: Partie = salon.partie
	salon.occupe_toi_de(duo.chats[1])
	p.besoins.wisti.affection = 71.0
	p.besoins.bibou.affection = 33.0
	for c in duo.chats:
		c.affection = p.besoins[c.qui].affection
	p.besoins.bibou.ventre = 0.44
	p.besoins.wisti.ventre = 0.91
	salon.sauve()
	await _ouvre_le_salon()
	p = salon.partie
	_verifie("on retrouve Bibou", salon.chat.qui == "bibou" and Duo.nom == "Bibou")
	_verifie(
		"et leurs amitiés (%.0f, %.0f)" % [duo.chats[0].affection, duo.chats[1].affection],
		absf(duo.chats[0].affection - 71.0) < 1.0 and absf(duo.chats[1].affection - 33.0) < 1.0
	)
	_verifie(
		"et leurs faims (%.2f, %.2f)" % [p.besoins.wisti.ventre, p.besoins.bibou.ventre],
		absf(p.besoins.wisti.ventre - 0.91) < 0.02 and absf(p.besoins.bibou.ventre - 0.44) < 0.02
	)
	# une partie d'avant Bibou : Wisti garde tout, Bibou arrive tout neuf
	var f := ConfigFile.new()
	f.load(Partie.CHEMIN)
	f.erase_section("bibou")
	f.erase_section_key("reglages", "qui")
	f.save(Partie.CHEMIN)
	await _ouvre_le_salon()
	p = salon.partie
	_verifie("partie d'avant : on est avec Wisti", salon.chat.qui == "wisti")
	_verifie("son amitié est là", absf(duo.chats[0].affection - 71.0) < 1.0)
	_verifie("Bibou te découvre", duo.chats[1].affection < 20.0 and p.besoins.bibou.ventre > 0.4)


## On sort avec Bibou ; Wisti garde la maison, et vient le renifler au retour.
func _sortie() -> void:
	for c: Chat in [duo.chats[1], duo.chats[0]]:
		var l := c.compagnon
		salon.occupe_toi_de(c)
		var chemin := PackedVector2Array()
		for i: int in [0, 1, 2]:
			chemin.append(PlanQuartier.CROISEMENTS[i])
		salon._sort(chemin, [] as Array[Dictionary])
		await _images(40)
		_verifie("%s est dehors, l'autre à la maison" % c.qui, c.visible and not l.visible)
		var h: Harnais = salon.promenade._harnais
		_verifie("dans son harnais", h.visible and h.get_parent() == c.squelette)
		var ecart := h.anneau().distance_to(c._os("dos3"))
		_verifie("l'anneau est sur son dos (%.3f)" % ecart, ecart < 0.13)
		await _images(120)
		salon._rentre()
		await _images(20)
		_verifie("de retour, ils sont là tous les deux", c.visible and l.visible)
		_verifie("l'un par terre, l'autre au fauteuil", Lieux.nom_de(l.etage) == "fauteuil")
		salon.ui.maison()
		var pres := INF
		for i in 60 * 30:
			await get_tree().process_frame
			pres = minf(pres, c.position.distance_to(l.position))
			if pres < 0.7 and l.etage == Lieux.SOL:
				break
		_verifie("et il vient le voir (%.2f m)" % pres, pres < 0.7)


## Deux minutes de vie : chacun fait sa vie, ils ne se traversent pas, personne ne reste coincé.
func _vie() -> void:
	salon.maison.allees.set_process(false)  # la chatière a son essai (test_vie)
	salon.ui.maison()
	for c in duo.chats:
		c.automatique = true
	var chemin := [0.0, 0.0]
	var avant: Array[Vector3] = [duo.chats[0].position, duo.chats[1].position]
	var dedans := 0
	var hors := 0
	var sur_place := [0, 0]  ## images de suite en chemin, sans avancer
	var coince := 0
	for i in 120 * 30:
		await get_tree().process_frame
		for k in 2:
			var c := duo.chats[k]
			var pas := avant[k].distance_to(c.position)
			chemin[k] += minf(pas, 0.2)
			var route := not c.allure._chemin.is_empty() and not c.allure.en_halte()
			sur_place[k] = sur_place[k] + 1 if route and pas < 0.0005 else 0
			coince = maxi(coince, sur_place[k])
			avant[k] = c.position
			hors += int(not c.position.is_finite() or absf(c.position.x) > 3.0)
		var a := duo.chats[0]
		var b := duo.chats[1]
		if a.etage == b.etage:
			var d := a._os("dos2").distance_to(b._os("dos2"))
			dedans += int(d < 0.10)
	# l'un des deux peut faire une longue sieste ; mais aucun ne marche sur place
	_verifie("ils se promènent (%.0f m, %.0f m)" % chemin, chemin[0] + chemin[1] > 3.0)
	_verifie("personne ne reste coincé (%d images)" % coince, coince < 90)
	_verifie("jamais l'un dans l'autre (%d images)" % dedans, dedans < 6)
	_verifie("toujours dans la pièce", hors == 0)


## Avec chaque jouet, on passe de l'un à l'autre : c'est le nouveau qui joue.
func _jouets() -> void:
	for quoi: String in ["balle", "souris", "plumeau", "brosse"]:
		salon.ui.avec_wisti()
		salon.sort_objet(quoi)
		for tour in 2:
			var c := duo.autre()
			salon.occupe_toi_de(c)
			await _images(150)
			_verifie("%s : %s l'a pour lui" % [quoi, c.qui], salon.objets.chat == c)
			_verifie("l'autre ne joue plus", not c.compagnon._joue())
		salon.range_objet()
		await _images(20)
	_verifie("tout est rangé", salon.objets.sorti == "")
