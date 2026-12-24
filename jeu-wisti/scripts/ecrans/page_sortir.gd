class_name PageSortir
extends Page
## Où va-t-on ? Au magasin, ou Wisti sort faire son tour.


func _init(i: Interface) -> void:
	super(i, "fond_jardin")
	bandeau("brun", "Sortir", Color("6d4620"), true, true)
	_rond("magasin", "Magasin", 26, _au_magasin)
	_rond("balade", "Balade", 138, _en_balade)
	var t := Ui.touche(corps, "", Ui.r(166, 160, 84, 26), ui.va.bind(PageInfos.new.bind(ui)))
	Ui.plaque(t, Ui.r(8, 3, 74, 20), Ui.boite(Color("fffdf6"), 26, Color("c9c2b0"), 3))
	Ui.image(t, "infos", Ui.r(0, 0, 26, 26))
	Ui.texte(t, "Infos", Ui.r(26, 3, 52, 20), 46, Ui.GRIS)
	Ui.bourse(corps, partie.pieces)


func _rond(nom: String, mots: String, x: float, action: Callable) -> void:
	var t := Ui.touche(corps, "", Ui.r(x, 40, 92, 116), action)
	Ui.image(t, "rond_" + nom, Ui.r(0, 0, 92, 92))
	var s := Ui.boite(Color("fffdf6"), 40, Color("e0a83a"), 5)
	Ui.plaque(t, Ui.r(6, 91, 80, 21), s)
	Ui.texte(t, mots, Ui.r(6, 91, 80, 21), 48)


func _au_magasin() -> void:
	ui.va(PageMagasin.new.bind(ui))


func _en_balade() -> void:
	if partie.dehors():
		ui.va(PageBalade.new.bind(ui))
	else:
		ui.demande(
			"Ouvrir la porte à Wisti ?\nIl ira faire son tour, et reviendra tout seul.", _part
		)


func _part() -> void:
	ui.salon.part_en_balade()
	ui.va(PageBalade.new.bind(ui))
