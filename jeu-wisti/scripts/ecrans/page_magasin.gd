class_name PageMagasin
extends Page
## La rue des boutiques, en mosaïque.

const PLACES := {
	epicerie = [0, 0, "bfe3a6", "6fa045"],
	jouets = [1, 0, "f6c4b2", "c8674a"],
	chansons = [0, 1, "b5dde8", "4a8ba3"],
	brocante = [1, 1, "d6c8ef", "8269bb"],
}


func _init(i: Interface) -> void:
	super(i)
	bandeau("bleu", "Magasin", Color("2b7296"))
	for nom: String in PLACES:
		var p: Array = PLACES[nom]
		_boutique(nom, p[0], p[1], Color(p[2] as String), Color(p[3] as String))
	Ui.bourse(corps, partie.pieces)


func _boutique(nom: String, x: int, y: int, clair: Color, fonce: Color) -> void:
	var place := Ui.r(1.5 + x * 127.0, 32.0 + y * 69.0, 126, 68)
	var t := Ui.touche(corps, "", place, ui.va.bind(PageListe.new.bind(ui, "", nom)))
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), Ui.boite(clair, 18))
	var barre := Ui.boite(fonce, 18)
	barre.corner_radius_top_left = 0
	barre.corner_radius_top_right = 0
	Ui.plaque(t, Ui.r(0, 54, 126, 14), barre)
	Ui.image(t, "objet_" + nom, Ui.r(36, 1, 54, 52))
	Ui.texte(t, Catalogue.BOUTIQUES[nom].nom, Ui.r(0, 53.6, 126, 14), 42, Color.WHITE)
