class_name PageFiche
extends Page
## La fiche de celui dont on s'occupe : son caractère, et comment il va.

const EUX := {
	wisti = ["Chat noir", "Très gentil, joueur, un grand ronronneur"],
	bibou = ["Chat noir et blanc", "Un costaud aux grands yeux ronds"],
}

var _mots: Array[Label] = []


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("corail", Duo.nom, Color("b34c34"), true, true)
	var lui: Chat = i.salon.chat
	Ui.plaque(corps, Ui.r(8, 37, 78, 92), Ui.boite(Color("ecdcc0"), 34, Color("d6bd74"), 5))
	Ui.image(corps, Duo.portrait(lui), Ui.r(11, 41, 72, 70))
	Ui.texte(corps, EUX[lui.qui][0], Ui.r(8, 111, 78, 16), 40 if lui.qui == "wisti" else 33)
	Ui.plaque(corps, Ui.r(8, 134, 78, 50), Ui.boite(Color(1, 1, 1, 0.85), 26, Color("e0b8a4"), 3))
	var c := Ui.recit(corps, EUX[lui.qui][1], Ui.r(11, 136, 72, 46), 35)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	voisin(Ui.r(5, 34, 30, 30))
	for k in 4:
		_ligne(["Faim", "Soif", "Pelage", "Amitié"][k], 37.0 + k * 37.2)
	rafraichit()


func _ligne(nom: String, y: float) -> void:
	Ui.plaque(corps, Ui.r(92, y, 156, 34), Ui.boite(Color(1, 1, 1, 0.85), 26, Color("e0b8a4"), 3))
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(corps, nom, Ui.r(98, y + 2, 60, 18), 42, Color("b3654d"), Ui.GRAS, gauche)
	var droite := HORIZONTAL_ALIGNMENT_RIGHT
	_mots.append(Ui.texte(corps, "", Ui.r(130, y + 2, 111, 18), 42, Ui.BRUN, Ui.GRAS, droite))
	Ui.plaque(corps, Ui.r(98, y + 21, 144, 8), Ui.boite(Color("ead9c4"), 17))
	var j := Ui.plaque(corps, Ui.r(98, y + 21, 144, 8), Ui.boite(Color("7cc653"), 17))
	j.name = "Jauge%d" % _mots.size()


func rafraichit() -> void:
	var v := [partie.ventre, partie.soif, partie.poil, partie.affection / 100.0]
	var m := [partie.mot_faim(), partie.mot_soif(), partie.mot_poil(), partie.mot_lien()]
	for k in 4:
		_mots[k].text = m[k]
		var j: Panel = corps.get_node("Jauge%d" % (k + 1))
		j.size.x = maxf(144.0 * v[k], 8.0) * Ui.P
		var s: StyleBoxFlat = j.get_theme_stylebox("panel")
		var peu: float = smoothstep(0.55, 0.20, v[k])
		s.bg_color = Color("ee7f9a") if k == 3 else Color("7cc653").lerp(Color("ee8a5a"), peu)
