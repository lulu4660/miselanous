class_name PageObjet
extends Page
## Une affaire en détail : son nom, son dessin, et ce qu'on en dit.


func _init(i: Interface, f: Dictionary, titre := "Affaires", couleur := "jaune") -> void:
	super(i, "fond_liste")
	bandeau(couleur, titre, Color("a08c10") if couleur == "jaune" else Color("b34c34"))
	Ui.plaque(corps, Ui.r(10, 36, 236, 22), Ui.boite(Color("efe3a0"), 30, Color("dcc65a"), 3))
	Ui.texte(corps, f.nom, Ui.r(10, 36, 236, 22), 52)
	var s := Ui.boite(Color(1, 1, 1, 0.9), 36, Color("dcc65a"), 3)
	Ui.plaque(corps, Ui.r(10, 63, 236, 120), s)
	var nom: String = f.image if f.image.begins_with("betise_") else "objet_" + f.image
	var im := Ui.image(corps, nom, Ui.r(15, 70, 54, 54))
	if f.get("cache", false):
		im.modulate = Color(0.30, 0.24, 0.18, 0.28)
	Ui.recit(corps, Duo.dit(f.dit), Ui.r(74, 72, 164, 96), 42)
	var t := Ui.touche(corps, "continuer", Ui.r(222, 161, 18, 18), ui.retour)
	t.bruit = "retour"
