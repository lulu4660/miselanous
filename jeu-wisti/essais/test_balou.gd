extends Node
## La visite de Balou, d'un bout à l'autre et sans image : au jardin, à la fenêtre, et quand on
## change d'avis au milieu.
## godot --headless --fixed-fps 60 --path . res://essais/test_balou.tscn

var salon: Node3D
var b: Balou
var _echecs := 0


func _verifie(quoi: String, oui: bool) -> void:
	print("  ok    " if oui else "  RATÉ  ", quoi)
	_echecs += 0 if oui else 1


func _ready() -> void:
	if not Balou.existe():
		print("Balou n'est pas là (prive/) : rien à vérifier\nECHECS 0")
		get_tree().quit()
		return
	var graine := OS.get_environment("GRAINE")
	if graine != "":
		seed(int(graine))
	Partie.efface()
	Meteo.forcee = "nuages"
	Heure.choix = "jour"
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	b = salon.maison.balou
	await _attends(0.5)
	_son_heure()
	await _au_jardin()
	if graine != "":
		get_tree().quit()
		return
	await _a_la_fenetre()
	await _un_chat_dehors()
	await _on_change_de_piece()
	await _on_l_interrompt()
	await _dans_les_bras()
	print("ECHECS ", _echecs)
	get_tree().quit(mini(_echecs, 1))


func _attends(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().process_frame


func _jusqu_a(s: float, fini: Callable) -> bool:
	for i in ceili(s * 60.0):
		if fini.call():
			return true
		await get_tree().process_frame
	return fini.call()


func _tous_la() -> bool:
	return (
		salon.maison.allees.tous.all(
			func(c: Chat) -> bool: return c.visible or not salon.maison.allees.est_la(c)
		)
		and b.fuite.caches.is_empty()
	)


func _son_heure() -> void:
	Heure.forcee = 14.0
	salon.partie.sait["appelle"] = true
	_verifie("il peut venir en plein jour", b._peut_venir())
	Heure.forcee = 2.0
	_verifie("jamais au milieu de la nuit", not b._peut_venir())
	Heure.forcee = 14.0
	Meteo.forcee = "orage"
	_verifie("ni sous l'orage", not b._peut_venir())
	Meteo.forcee = "nuages"
	salon.partie.sait.erase("appelle")
	_verifie("ni pendant les tout premiers conseils", not b._peut_venir())
	salon.partie.sait["appelle"] = true


func _au_jardin() -> void:
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(1.0)
	_verifie("il arrive au jardin", b.arrive() and b.ou == "jardin")
	var haut := Jardin.hauteurs(salon.piece.salle)
	var passe := INF  ## la patte la plus basse au-dessus de la clôture
	var pres := INF
	var ou := ""
	var dans_le_mur := 0.0
	var rentres := -1.0
	var touche := false
	var t := 0.0
	while b.la() and t < 100.0:
		await get_tree().process_frame
		t += 1.0 / 60.0
		if b.corps == null:
			break
		var c := b.corps
		var bord: Vector3 = salon.piece.salle.sur_le_mur(b._mur, 0.0, 0.0)
		var n: Vector3 = Salle.VERS[b._mur]
		if b.course.saute_t >= 0.0:
			for i in 4:
				var pied := c.pied(i)
				if absf((pied - bord).dot(n)) < 0.05:
					passe = minf(passe, pied.y - haut[b._mur])
		elif b._k > 0 and not b.course.libre:
			var r: Rect2 = salon.piece.salle.bornes
			var m := c.museau()
			var q := Vector2(m.x, m.z)
			dans_le_mur = maxf(dans_le_mur, q.distance_to(q.clamp(r.position, r.end)))
			for chat: Chat in salon.duo.chats:
				if chat.visible and chat.position.distance_to(c.position) < pres:
					pres = chat.position.distance_to(c.position)
					ou = "%s %s, étape %d à %.1f s" % [chat.qui, chat.etat, b._k, t]
		if rentres < 0.0 and b.fuite.caches.size() == 2:
			rentres = t
		if b._etapes and b._etapes[0] == b._avec_toi and not touche and b._t > 5.0:
			touche = true
			var avant := b._jeu
			_verifie(
				"une caresse le touche",
				b.touche(salon.camera.unproject_position(b.corps.visage())) and b._jeu > avant
			)
			_verifie("à côté, non", not b.touche(Vector2(4, 4)))
	print(
		(
			"    clôture +%.2f, au plus près %.2f (%s), rentrés à %.1f s, parti à %.1f s"
			% [passe, pres, ou, rentres, t]
		)
	)
	_verifie("ses pattes passent au-dessus de la clôture", passe > 0.0 and passe < 0.6)
	_verifie("il n'attrape jamais les chats", pres > 0.55)
	_verifie("son museau ne traverse pas la maison", dans_le_mur < 0.06)
	_verifie("les chats sont rentrés vite", rentres > 0.0 and rentres < 13.0)
	_verifie("il repart", not b.la() and t < 95.0)
	_verifie("les chats ressortent", await _jusqu_a(40.0, _tous_la))
	await _attends(6.0)
	_verifie("et tout redevient normal", not salon.maison.allees.panique and salon.duo.deux())


func _a_la_fenetre() -> void:
	salon.maison._y_va(salon.partie.foyer.rang("salon"))
	await _attends(1.0)
	_verifie("il vient à la fenêtre", b.arrive() and b.ou == "vitre")
	var dehors := INF
	var peur := false
	var vu := false
	var t := 0.0
	while b.la() and t < 80.0:
		await get_tree().process_frame
		t += 1.0 / 60.0
		if b.corps == null:
			break
		var n: Vector3 = Salle.VERS[int(b._vitre.m)]
		var mur: Vector3 = salon.piece.salle.sur_le_mur(int(b._vitre.m), 0.0, 0.0)
		if b.corps.visible:
			dehors = minf(dehors, (mur - b.corps.museau()).dot(n))
		vu = vu or b.corps.visible and b._k > 0
		peur = peur or salon.duo.chats.any(func(c: Chat) -> bool: return c.etat == "tapi")
	print("    museau à %.2f de la vitre, parti à %.1f s" % [dehors, t])
	_verifie("il reste dehors, le nez tout près", dehors > 0.02 and dehors < 0.5)
	_verifie("on le voit, et ils se tapissent", vu and peur)
	_verifie("il repart de la fenêtre", not b.la())


func _un_chat_dehors() -> void:
	var a: Allees = salon.maison.allees
	var c := a.l_autre()
	a.dehors[c.qui] = true
	a._disparait(c)
	await _attends(0.5)
	_verifie("l'un est au jardin", a.absent() == c and b.arrive())
	_verifie("il rentre aussitôt", await _jusqu_a(12.0, func() -> bool: return a.absent() == null))
	await _jusqu_a(60.0, func() -> bool: return not b.la())


func _on_change_de_piece() -> void:
	var f: Foyer = salon.partie.foyer
	_verifie("il est à la fenêtre", b.arrive())
	await _attends(7.0)
	salon.maison._y_va(f.rang(Foyer.JARDIN))
	_verifie("on sort : il est au jardin", b.ou == "jardin")
	await _attends(12.0)
	_verifie("les chats ont fait demi-tour", b.fuite.caches.size() >= 1)
	salon.maison._y_va(f.rang("salon"))
	_verifie("on rentre : il vient à la fenêtre", b.ou == "vitre" and _tous_la())
	_verifie("et il finit par partir", await _jusqu_a(70.0, func() -> bool: return not b.la()))


func _on_l_interrompt() -> void:
	var f: Foyer = salon.partie.foyer
	salon.maison._y_va(f.rang(Foyer.JARDIN))
	await _attends(1.0)
	b.arrive()
	await _attends(13.0)
	salon.maison.commence()
	_verifie("on aménage : il n'est plus là", not b.la() and b.corps == null)
	await _attends(1.0)
	salon.maison.finit()
	await _attends(1.0)
	_verifie("et les chats sont bien revenus", _tous_la() and salon.chat.visible)


## Dans tes bras, il ne risque rien : il y reste.
func _dans_les_bras() -> void:
	await _attends(2.0)
	b.arrive()
	await _attends(2.0)
	var c: Chat = salon.chat
	if c.visible:
		c.porter.prend()
		await _attends(8.0)
		_verifie("porté, il ne s'enfuit pas", c.visible)
		c.porter.pose()
	_verifie("tout finit bien", await _jusqu_a(110.0, func() -> bool: return not b.la()))
	_verifie("tout le monde est là", await _jusqu_a(40.0, _tous_la))
