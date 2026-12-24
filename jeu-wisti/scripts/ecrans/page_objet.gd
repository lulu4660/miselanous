class_name PageObjet
extends Page
## Une affaire en détail : son nom, son dessin, et ce qu'on en dit.


func _init(i: Interface, f: Dictionary) -> void:
	super(i, "fond_liste")
	bandeau("jaune", "Affaires", Color("a08c10"))
	Ui.plaque(corps, Ui.r(10, 36, 236, 22), Ui.boite(Color("efe3a0"), 30, Color("dcc65a"), 3))
	Ui.texte(corps, f.nom, Ui.r(10, 36, 236, 22), 52)
	var s := Ui.boite(Color(1, 1, 1, 0.9), 36, Color("dcc65a"), 3)
	Ui.plaque(corps, Ui.r(10, 63, 236, 120), s)
	Ui.image(corps, "objet_" + f.image, Ui.r(15, 70, 52, 50))
	Ui.recit(corps, f.dit, Ui.r(74, 72, 164, 96), 42)
	var t := Ui.touche(corps, "continuer", Ui.r(222, 161, 18, 18), ui.retour)
	t.bruit = "retour"
