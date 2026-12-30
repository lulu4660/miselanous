class_name PageFiche
extends Page
## La fiche de celui dont on s'occupe : son caractère, et comment il va.

const EUX := {
	wisti = ["Chat noir", "Très gentil, joueur, un grand ronronneur"],
	bibou = ["Chat noir et blanc", "Un costaud aux grands yeux ronds"],
}

## Tant qu'ils ne sont pas grands.
const PETITS := {
	wisti = ["Chaton noir", "Il veut tout attraper"],
	bibou = ["Chat noir et blanc", "Costaud, et déjà tout doux"],
}

const LIGNES := ["Faim", "Soif", "Jeu", "Pelage", "Amitié"]

var _mots: Array[Label] = []


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("corail", Duo.nom, Color("b34c34"), true, true)
	var lui: Chat = i.salon.chat
	var petit := lui.mois < Croissance.ADULTE
	var dit: Array = PETITS[lui.qui] if petit else EUX[lui.qui]
	var mots: String = "%s\n%s" % [Croissance.dit(lui.mois), dit[1]] if petit else dit[1]
	Ui.plaque(corps, Ui.r(8, 37, 78, 92), Ui.boite(Color("ecdcc0"), 34, Color("d6bd74"), 5))
	Ui.image(corps, Duo.portrait(lui), Ui.r(11, 41, 72, 70))
	var large := 40 if dit[0].length() < 12 else 33 if dit[0].length() < 20 else 27
	Ui.texte(corps, dit[0], Ui.r(8, 111, 78, 16), large)
	Ui.plaque(corps, Ui.r(8, 134, 78, 50), Ui.boite(Color(1, 1, 1, 0.85), 26, Color("e0b8a4"), 3))
	var c := Ui.recit(corps, mots, Ui.r(11, 136, 72, 46), 35)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	voisin(Ui.r(5, 34, 30, 30))
	for k in LIGNES.size():
		_ligne(LIGNES[k], 36.0 + k * 30.4)
	rafraichit()


func _ligne(nom: String, y: float) -> void:
	Ui.plaque(corps, Ui.r(92, y, 156, 28), Ui.boite(Color(1, 1, 1, 0.85), 26, Color("e0b8a4"), 3))
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(corps, nom, Ui.r(98, y + 1, 60, 17), 40, Color("b3654d"), Ui.GRAS, gauche)
	var droite := HORIZONTAL_ALIGNMENT_RIGHT
	_mots.append(Ui.texte(corps, "", Ui.r(130, y + 1, 111, 17), 40, Ui.BRUN, Ui.GRAS, droite))
	Ui.plaque(corps, Ui.r(98, y + 17.5, 144, 7), Ui.boite(Color("ead9c4"), 15))
	var j := Ui.plaque(corps, Ui.r(98, y + 17.5, 144, 7), Ui.boite(Color("7cc653"), 15))
	j.name = "Jauge%d" % _mots.size()


func rafraichit() -> void:
	var v := [partie.ventre, partie.soif, partie.jeu, partie.poil, partie.affection / 100.0]
	var m := [
		partie.mot_faim(), partie.mot_soif(), partie.mot_jeu(), partie.mot_poil(), partie.mot_lien()
	]
	for k in LIGNES.size():
		_mots[k].text = m[k]
		var j: Panel = corps.get_node("Jauge%d" % (k + 1))
		j.size.x = maxf(144.0 * v[k], 7.0) * Ui.P
		var s: StyleBoxFlat = j.get_theme_stylebox("panel")
		var peu: float = smoothstep(0.55, 0.20, v[k])
		s.bg_color = Color("ee7f9a") if k == 4 else Color("7cc653").lerp(Color("ee8a5a"), peu)
