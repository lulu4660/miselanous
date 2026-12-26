class_name PageBetises
extends Page
## Le carnet de ses bêtises : un autocollant par bêtise, et combien de fois il l'a faite.

const LARGE := 4


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("corail", "Ses bêtises", Color("b34c34"))
	var n := Betises.vues(partie)
	var tout := Betises.TOUTES.size()
	var mots := "Toutes vues !" if n == tout else "%d sur %d" % [n, tout]
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(corps, mots, Ui.r(38, 6, 90, 16), 44, Color("a5432e"), Ui.ROND, gauche)
	var k := 0
	for nom: String in Betises.TOUTES:
		_case(nom, k)
		k += 1


func _case(nom: String, k: int) -> void:
	var l := 60.5
	var h := 51.0
	var place := Ui.r(6 + (k % LARGE) * (l + 0.6), 32 + (k / LARGE) * (h + 1.2), l, h)
	var t := Ui.touche(corps, "", place, _ouvre.bind(nom))
	var fois := int(partie.betises.get(nom, 0))
	var fond := Color(1, 1, 1, 0.86) if fois > 0 else Color(0.36, 0.28, 0.20, 0.10)
	var s := Ui.boite(fond, 24, Color("e0b8a4"), 3 if fois > 0 else 0)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	var im := Ui.image(t, "betise_" + nom, Ui.r(10, 2, 40, 40))
	var titre: String = Betises.TOUTES[nom].nom if fois > 0 else "?"
	Ui.texte(t, titre, Ui.r(0, 39.5, l, 11), 30 if titre.length() < 20 else 27, Ui.BRUN)
	if fois > 0:
		Ui.texte(t, "×%d" % fois, Ui.r(41, 2, 18, 10), 32, Ui.OR, Ui.ROND)
	else:  # une ombre : à toi de la voir
		im.modulate = Color(0.30, 0.24, 0.18, 0.28)


func _ouvre(nom: String) -> void:
	var b: Dictionary = Betises.TOUTES[nom]
	var fois := int(partie.betises.get(nom, 0))
	var f := {nom = b.nom if fois > 0 else "Pas encore vue", image = "betise_" + nom}
	f.dit = b.dit + "\n\n" + ("Une seule fois." if fois == 1 else "Déjà %d fois !" % fois)
	if fois == 0:
		f.dit = b.aide
		f.cache = true
	ui.va(PageObjet.new.bind(ui, f, "Ses bêtises", "corail"))
