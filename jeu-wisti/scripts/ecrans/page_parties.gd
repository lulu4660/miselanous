class_name PageParties
extends Page
## Tes parties : celle qu'on joue, celles qui attendent, et de quoi recommencer au tout début.


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("brun", "Parties", Color("6d4620"))
	for n in range(1, Parties.COMBIEN + 1):
		_place(n)


func _place(n: int) -> void:
	var y := 37.0 + (n - 1) * 45.5
	var la := n == Parties.ici()
	var p := Parties.resume(n)
	var libre := p.is_empty() and not la
	var t := Ui.touche(corps, "", Ui.r(12, y, 232, 41), _choisit.bind(n, la, libre))
	var bord := Color("e0862c") if la else Color.WHITE
	var s := Ui.boite(Color("e9e3d2" if libre else "fff3d6"), 34, bord, 9 if la else 6)
	s.shadow_color = Color(0.3, 0.25, 0.15, 0.22)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 4)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	if libre:
		_mots(t, "Nouvelle partie", "Tout recommence au refuge. L'autre est gardée.", 14, 212)
		return
	if p.is_empty():
		_mots(t, "Partie %d, en cours" % n, "Au refuge : elle commence.", 14, 212)
		return
	var k := 0
	for qui: String in p.mois:
		_portrait(t, qui, p.mois[qui], Ui.r(6 + k * 28, 3.5, 34, 34))
		k += 1
	var titre := "Partie %d%s" % [n, ", en cours" if la else ""]
	var jours := "1 jour" if p.jours == 1 else "%d jours" % p.jours
	_mots(t, titre, "%s ensemble, %d pièces" % [jours, p.pieces], 74, 122 if la else 118)
	if not la:
		var x := Ui.touche(corps, "", Ui.r(207, y + 6, 30, 29), _jette.bind(n))
		Ui.plaque(x, Rect2(Vector2.ZERO, x.size), Ui.boite(Color("e98f7c"), 26, Color.WHITE, 5))
		Ui.texte(x, "×", Rect2(Vector2(0, -5), x.size), 74, Color.WHITE)


func _mots(t: Control, titre: String, dessous: String, x: float, large: float) -> void:
	var brun := Color("55503f")
	var a := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(t, titre, Ui.r(x, 3, large, 17), 48, brun, Ui.GRAS, a)
	Ui.texte(t, dessous, Ui.r(x, 19, large, 19), 32, brun, Ui.FIN, a, true)


func _portrait(t: Control, qui: String, mois: float, place: Rect2) -> void:
	var nu := "portrait" if qui == "wisti" else "portrait_" + qui
	var ou := "res://prive/%s.png" % (nu + Croissance.portrait(mois))
	if not ResourceLoader.exists(ou):
		ou = "res://prive/%s.png" % nu
	Ui.image(t, "infos", place).texture = load(ou)


func _choisit(n: int, la: bool, libre: bool) -> void:
	if la:
		ui.message("C'est celle-ci que tu joues en ce moment.")
	elif libre:
		ui.demande("Tout recommencer, au refuge ?\nCette partie-ci t'attendra ici.", _neuve.bind(n))
	else:
		ui.demande("Reprendre la partie %d ?\nCelle-ci t'attendra ici." % n, _reprend.bind(n))


func _jette(n: int) -> void:
	ui.demande("Effacer la partie %d ?\nElle ne reviendra pas." % n, _jette_vraiment.bind(n))


func _jette_vraiment(n: int) -> void:
	Parties.jette(n)
	ui.refait()


func _neuve(n: int) -> void:
	ui.salon.change_de_partie(Parties.neuve.bind(n))


func _reprend(n: int) -> void:
	ui.salon.change_de_partie(Parties.reprend.bind(n))
