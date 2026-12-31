class_name PageJournal
extends Page
## Ce qu'ils ont fait sans toi : trois petites histoires par page, la plus fraîche d'abord. Au
## retour, on lit celles de ton absence, dans l'ordre.

const PAR_PAGE := 3

var _feuille: Control
var _lignes: Array = []
var _page := 0
var _retour := false  ## on vient de revenir : on lit, puis on les retrouve
var _maintenant := Time.get_unix_time_from_system()


## « absence » : les histoires de cette fois-ci ; vide, tout le journal.
func _init(i: Interface, absence: Array = []) -> void:
	super(i, "fond_liste")
	_retour = not absence.is_empty()
	_lignes = absence if _retour else partie.journal.duplicate()
	if not _retour:
		_lignes.reverse()
	bandeau(
		"brun", "Pendant ton absence" if _retour else "Leur journal", Color("6d4620"), not _retour
	)
	var lettre: Lettre = ui.salon.vie.surprises.lettre
	if not _retour and lettre.entiere():
		Ui.touche(corps, "lettre", Ui.r(34, 0, 28, 28), lettre.ouvre)
	_feuille = Control.new()
	_feuille.size = corps.size
	_feuille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_feuille)
	_remplit()


func _remplit() -> void:
	for c in _feuille.get_children():
		c.queue_free()
	if _lignes.is_empty():
		var mots := (
			"Encore rien d'écrit.\nQuand tu t'en iras un moment,\nils continueront leur vie…"
			+ "\net tout sera raconté ici."
		)
		Ui.texte(_feuille, mots, Ui.r(20, 50, 216, 90), 46, Ui.BRUN)
		return
	var pages := (_lignes.size() - 1) / PAR_PAGE + 1
	_page = clampi(_page, 0, pages - 1)
	var haut := 45.5 if _retour else 48.0
	for k in mini(PAR_PAGE, _lignes.size() - _page * PAR_PAGE):
		_histoire(_lignes[_page * PAR_PAGE + k], 33.0 + k * (haut + 1.2), haut)
	if _retour:
		var dernier := _page == pages - 1
		var mots := "Me revoilà !" if dernier else "Et ensuite ?"
		var couleur := Color("6fbf46") if dernier else Color("f0a030")
		Ui.bouton(_feuille, mots, Ui.r(68, 174.5, 120, 20), couleur, _tourne.bind(1))
	elif pages > 1:
		Ui.texte(
			_feuille, "%d / %d" % [_page + 1, pages], Ui.r(228, 98, 28, 16), 36, Ui.GRIS, Ui.ROND
		)
		Ui.touche(_feuille, "fleche_haut", Ui.r(233, 62, 18, 18), _tourne.bind(-1))
		Ui.touche(_feuille, "fleche_bas", Ui.r(233, 132, 18, 18), _tourne.bind(1))


func _tourne(sens: int) -> void:
	if _retour and (_page + 1) * PAR_PAGE >= _lignes.size():
		ui.maison()
		return
	_page += sens
	_remplit()


func _histoire(l: Dictionary, y: float, haut: float) -> void:
	var large := 242.0 if _retour or _lignes.size() <= PAR_PAGE else 220.0
	var fond := Ui.boite(Color(1, 1, 1, 0.86), 26, Color("e0cfa0"), 3)
	var p := Ui.plaque(_feuille, Ui.r(7, y, large, haut), fond)
	Ui.image(p, l.i, Ui.r(3, (haut - 38.0) * 0.5, 38, 38))
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	var quand := Chronique.quand_dit(l.t, _maintenant)
	Ui.texte(p, quand, Ui.r(46, 1.5, large - 74, 12), 32, Ui.OR, Ui.ROND, gauche)
	var c := Ui.recit(p, l.m, Ui.r(46, 13.0, large - 72, haut - 14), 36)
	c.add_theme_constant_override("line_spacing", -5)
	var qui: String = l.q
	Ui.image(p, Duo.portrait_de(qui), Ui.r(large - 27, 3, 25, 25))
