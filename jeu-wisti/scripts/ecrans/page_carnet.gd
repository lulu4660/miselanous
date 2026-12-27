class_name PageCarnet
extends Page
## Au retour : le carnet de la balade. Par où on est passés, ce qu'on a vu, ce qu'il a trouvé.

const PLACE := Rect2(20, 140, 590, 472)

var _bilan := {}


func _init(i: Interface, bilan: Dictionary, trace: PackedVector2Array) -> void:
	super(i, "fond_liste")
	_bilan = bilan
	bandeau("brun", "Carnet de balade", Color("6d4620"), true, true)
	Ui.plaque(corps, PLACE.grow(7), Ui.boite(Color("fffdf6"), 26, Color("e0a83a"), 5))
	var c := Carte.new(PLACE)
	c.empreintes = trace
	c.tete = PlanQuartier.CROISEMENTS[Trajet.MAISON]
	corps.add_child(c)
	var t := int(bilan.temps)
	var mots := "%d m en %d min %02d" % [int(bilan.metres), t / 60, t % 60]
	Ui.plaque(corps, Rect2(20, 632, 590, 70), Ui.boite(Color("fffdf6"), 34, Color("e6dcc4"), 4))
	Ui.image(corps, "empreinte", Rect2(34, 638, 58, 58))
	Ui.texte(corps, mots, Rect2(90, 632, 510, 70), 42, Ui.GRIS)
	_vu(Rect2(636, 134, 424, 250))
	_trouve(Rect2(636, 398, 424, 304))
	Ui.bouton(corps, "Quelle belle balade !", Rect2(290, 716, 500, 84), Color("6fbf46"), ui.retour)


func _cadre(titre: String, place: Rect2) -> Panel:
	var p := Ui.plaque(corps, place, Ui.boite(Color("fffdf6"), 34, Color("e6dcc4"), 4))
	Ui.texte(p, titre, Rect2(0, 6, place.size.x, 56), 42, Ui.OR)
	return p


func _vu(place: Rect2) -> void:
	var p := _cadre("En chemin", place)
	var l: Array = _bilan.rencontres
	if l.is_empty():
		Ui.texte(p, "Une balade\nbien tranquille", Rect2(0, 62, place.size.x, 170), 40, Ui.GRIS)
	for k in mini(l.size(), 8):
		var ou := Rect2(22 + (k % 4) * 97, 64 + (k / 4) * 88, 86, 86)
		Ui.image(p, Rencontres.SORTES[l[k]].image, ou)


func _trouve(place: Rect2) -> void:
	var p := _cadre(Duo.dit("Trouvé par Wisti"), place)
	var y := 66.0
	for nom: String in _bilan.tresors.slice(0, 3):
		_ligne(p, "objet_" + nom, Catalogue.TRESORS[nom].nom, y)
		y += 60.0
	if _bilan.pieces > 0:
		_ligne(p, "piece", "%d pièce%s" % [_bilan.pieces, "s" if _bilan.pieces > 1 else ""], y)
		y += 60.0
	if y < 70.0:
		Ui.texte(
			p, "Rien cette fois.\nLa prochaine !", Rect2(0, 80, place.size.x, 180), 40, Ui.GRIS
		)


func _ligne(p: Control, image: String, mots: String, y: float) -> void:
	Ui.image(p, image, Rect2(22, y, 56, 56))
	var place := Rect2(92, y, 320, 56)
	Ui.texte(p, mots, place, 40, Ui.GRIS, Ui.GRAS, HORIZONTAL_ALIGNMENT_LEFT)
