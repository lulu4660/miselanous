class_name PageAffaires
extends Page
## Les affaires de Wisti, rangées par boîtes : trois, une, trois.

const CASES := [
	["jouets", 0, 0, "plumeau", "a9d3ea"],
	["douceurs", 1, 0, "friandise", "f3b3bf"],
	["tresors", 2, 0, "tresors", "a8dca0"],
	["soins", 1, 1, "croquettes", "b4c2ec"],
	["musique", 0, 2, "musique", "cdbdeb"],
	["horloge", 1, 2, "horloge", "f1e49c"],
	["livres", 2, 2, "album", "f3b795"],
]


func _init(i: Interface) -> void:
	super(i, "fond_affaires")
	bandeau("jaune", "Affaires", Color("a08c10"))
	var bord := Color("dcb24a")
	for y: float in [31, 82, 133, 184]:
		var place := Ui.r(0, y - 0.35, 256, 0.7)
		Ui.plaque(corps, place, Ui.boite(bord, 0))
	for q: Array in CASES:
		_case(q[0], q[1], q[2], q[3], Color(q[4] as String))


func _case(rayon: String, x: int, y: int, image: String, couleur: Color) -> void:
	var l := 256.0 / 3.0
	var t := Ui.touche(corps, "", Ui.r(x * l, 31.5 + y * 51.0, l, 50.0), _ouvre.bind(rayon))
	var s := Ui.boite(Color(1, 1, 1, 0.30), 0, Color("dcb24a"), 3)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	couleur.a = 0.78
	Ui.plaque(t, Ui.r(0.8, 37.5, l - 1.6, 11.7), Ui.boite(couleur, 0))
	Ui.image(t, "boite_" + image, Ui.r(20, 1.5, 45, 37))
	Ui.texte(t, Catalogue.RAYONS[rayon], Ui.r(0, 37.3, l, 12), 42, Color("55524a"))


func _ouvre(rayon: String) -> void:
	ui.va(PageListe.new.bind(ui, rayon))
