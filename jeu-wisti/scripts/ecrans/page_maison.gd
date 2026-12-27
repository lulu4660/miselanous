class_name PageMaison
extends Page
## L'écran du bas quand on regarde la maison.

var _etat: Etat


func _init(i: Interface) -> void:
	super(i)
	bandeau("vert", "Maison", Color("3f9c26"), false, true)
	Ui.touche(corps, "sauver", Ui.r(2, 1, 27, 27), ui.sauve)
	Ui.touche(corps, "ampoule", Ui.r(227, 0, 28, 29), ui.conseil)
	_ligne("affaires", "Affaires", 36, ui.ouvre_affaires)
	_ligne("sortir", "Sortir", 61, ui.ouvre_sortir)
	var c := carte(1, Duo.nom)
	portrait(c, 1)
	badge(c, 1, ui.ouvre_fiche)
	_etat = Etat.new(self, carte(2, ""), carte(3, ""))
	badge(_etat.humeur, 2, ui.conseil)
	badge(_etat.lien, 3, ui.ouvre_fiche)
	disque(50)
	Ui.touche(corps, "rond_caresser", Ui.r(82, 66, 92, 92), ui.avec_wisti).bruit = "ouvre"
	voisin(Ui.r(158, 57, 32, 32))
	rafraichit()


func _ligne(nom: String, mots: String, y: float, action: Callable) -> void:
	var t := Ui.touche(corps, "", Ui.r(4, y, 104, 23), action)
	var fond := Ui.boite(Color.WHITE, 44, Color("e2dccd"), 3)
	Ui.plaque(t, Ui.r(10, 2.5, 93, 18.5), fond)
	Ui.image(t, nom, Ui.r(0, -1, 25, 25))
	Ui.texte(t, mots, Ui.r(29, 2.5, 62, 18.5), 46, Color("6f6a62"), Ui.GRAS, 0)


func rafraichit() -> void:
	_etat.rafraichit()
