class_name PageSortir
extends Page
## Où va-t-on ? Au magasin, en balade avec Wisti, ou au jardin, avec tout le monde.


func _init(i: Interface) -> void:
	super(i, "fond_jardin")
	bandeau("brun", "Sortir", Color("6d4620"), true, true)
	var dehors: bool = ui.salon.maison.sorties.au_jardin()
	_rond("magasin", "Magasin", 5, _au_magasin)
	_rond("rentrer" if dehors else "jardin", "Rentrer" if dehors else "Jardin", 88, _au_jardin)
	_rond("balade", "Balade", 171, _en_balade)
	var t := Ui.touche(corps, "", Ui.r(166, 160, 84, 26), ui.va.bind(PageInfos.new.bind(ui)))
	Ui.plaque(t, Ui.r(8, 3, 74, 20), Ui.boite(Color("fffdf6"), 26, Color("c9c2b0"), 3))
	Ui.image(t, "infos", Ui.r(0, 0, 26, 26))
	Ui.texte(t, "Infos", Ui.r(26, 3, 52, 20), 46, Ui.GRIS)
	Ui.bourse(corps, partie.pieces)


func _rond(nom: String, mots: String, x: float, action: Callable) -> void:
	var t := Ui.touche(corps, "", Ui.r(x, 46, 80, 104), action)
	Ui.image(t, "rond_" + nom, Ui.r(0, 0, 80, 80))
	var s := Ui.boite(Color("fffdf6"), 40, Color("e0a83a"), 5)
	Ui.plaque(t, Ui.r(3, 80, 74, 20), s)
	Ui.texte(t, mots, Ui.r(3, 80, 74, 20), 45)


func _au_magasin() -> void:
	ui.va(PageMagasin.new.bind(ui))


func _au_jardin() -> void:
	ui.maison()
	ui.salon.maison.sorties.passe()


func _en_balade() -> void:
	ui.va(PageCarte.new.bind(ui))
