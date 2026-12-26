class_name PageBetises
extends Page
## Le carnet de ses bêtises : un autocollant par bêtise, et combien de fois il l'a faite.
## Neuf par page ; on tourne les pages sur le côté.

const LARGE := 3
const PAR_PAGE := 9

static var _ouverte := 0  ## la page où on l'a laissé

var _feuille: Control


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("corail", "Ses bêtises", Color("b34c34"))
	var n := Betises.vues(partie)
	var tout := Betises.TOUTES.size()
	var mots := "Toutes vues !" if n == tout else "%d sur %d" % [n, tout]
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(corps, mots, Ui.r(38, 6, 90, 16), 44, Color("a5432e"), Ui.ROND, gauche)
	_feuille = Control.new()
	_feuille.size = corps.size
	_feuille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_feuille)
	_remplit()


func _remplit() -> void:
	for c in _feuille.get_children():
		c.queue_free()
	var noms: Array = Betises.TOUTES.keys()
	var pages := (noms.size() - 1) / PAR_PAGE + 1
	_ouverte = posmod(_ouverte, pages)
	var debut := _ouverte * PAR_PAGE
	for k in mini(PAR_PAGE, noms.size() - debut):
		_case(noms[debut + k], k)
	var mots := "%d / %d" % [_ouverte + 1, pages]
	Ui.texte(_feuille, mots, Ui.r(228, 98, 28, 16), 36, Ui.GRIS, Ui.ROND)
	Ui.touche(_feuille, "fleche_haut", Ui.r(233, 62, 18, 18), _tourne.bind(-1))
	Ui.touche(_feuille, "fleche_bas", Ui.r(233, 132, 18, 18), _tourne.bind(1))


func _tourne(sens: int) -> void:
	_ouverte += sens
	_remplit()


func _case(nom: String, k: int) -> void:
	var l := 73.0
	var h := 51.0
	var place := Ui.r(7 + (k % LARGE) * (l + 1.4), 32 + (k / LARGE) * (h + 1.2), l, h)
	var t := Ui.touche(_feuille, "", place, _ouvre.bind(nom))
	var fois := int(partie.betises.get(nom, 0))
	var fond := Color(1, 1, 1, 0.86) if fois > 0 else Color(0.36, 0.28, 0.20, 0.10)
	var s := Ui.boite(fond, 24, Color("e0b8a4"), 3 if fois > 0 else 0)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	var im := Ui.image(t, "betise_" + nom, Ui.r(16.5, 1.5, 40, 40))
	var titre: String = Betises.TOUTES[nom].nom if fois > 0 else "?"
	Ui.texte(t, titre, Ui.r(0, 39.5, l, 11), 31 if titre.length() < 24 else 28, Ui.BRUN)
	if fois > 0:
		Ui.texte(t, "×%d" % fois, Ui.r(53, 2, 18, 10), 32, Ui.OR, Ui.ROND)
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
