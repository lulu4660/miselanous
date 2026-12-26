class_name PageHeure
extends Page
## Quelle heure est-il chez Wisti ? La même que chez toi, ou celle que tu préfères.

const COULEURS := {
	"": "fffdf6",
	"matin": "f8c9b0",
	"jour": "bfe3f5",
	"or": "f7cc7a",
	"soir": "c9a9dc",
	"nuit": "8f9fd8",
}


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("brun", "La lumière", Color("6d4620"))
	var k := 0
	for nom: String in Heure.NOMS:
		_choix(nom, k)
		k += 1


func _choix(nom: String, k: int) -> void:
	var place := Ui.r(8 + (k % 2) * 121, 34 + (k / 2) * 52.5, 119, 49)
	var pris := partie.heure == nom
	var t := Ui.touche(corps, "", place, _prend.bind(nom))
	var bord := Color("e0862c") if pris else Color.WHITE
	var s := Ui.boite(Color(COULEURS[nom] as String), 30, bord, 9 if pris else 5)
	s.shadow_color = Color(0.3, 0.25, 0.15, 0.22)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 4)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	Ui.image(t, "heure_" + (nom if nom != "" else "vraie"), Ui.r(3, 5, 39, 39))
	Ui.texte(
		t,
		Heure.NOMS[nom],
		Ui.r(43, 0, 74, 49),
		42,
		Color("4a4436"),
		Ui.GRAS,
		HORIZONTAL_ALIGNMENT_LEFT,
		true
	)


func _prend(nom: String) -> void:
	partie.heure = nom
	Heure.choix = nom
	ui.salon.applique()
	ui.salon.piece.regarde_l_heure()
	ui.refait()
