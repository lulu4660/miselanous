class_name Etat
extends RefCounted
## Les deux cartes du bas : son humeur, et votre amitié en cœurs.

var humeur: Control
var lien: Control
var _page: Page
var _tete: TextureRect
var _coeurs: Array[TextureRect] = []


func _init(page: Page, a_gauche: Control, a_droite: Control) -> void:
	_page = page
	humeur = a_gauche
	lien = a_droite
	_tete = Ui.image(humeur, "humeur_calme", Ui.r(5, 1, 50, 47))
	for k in 5:
		var x := 45.0 + 20.0 * k if k < 3 else 55.0 + 20.0 * (k - 3)
		_coeurs.append(Ui.image(lien, "coeur_vide", Ui.r(x, 3.0 if k < 3 else 24.0, 20, 20)))


func rafraichit() -> void:
	var h := _page.ui.humeur()
	var a_lui := "bibou_" if _page.ui.salon.chat.qui == "bibou" else ""
	_tete.texture = Ui.image_de("humeur_" + a_lui + h[0])
	humeur.get_node("Nom").text = h[1]
	lien.get_node("Nom").text = _page.partie.mot_lien()
	for k in 5:
		var plein := _page.partie.affection >= k * 20.0 + 8.0
		_coeurs[k].texture = Ui.image_de("coeur" if plein else "coeur_vide")
