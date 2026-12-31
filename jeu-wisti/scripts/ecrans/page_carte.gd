class_name PageCarte
extends Page
## Avant de sortir : on trace du doigt le chemin de la balade sur la carte du quartier.

const PLACE := Rect2(14, 132, 829, 663)

static var _prevues: Array[Dictionary] = []  ## ce qui attend dehors, jusqu'à la prochaine sortie

var _carte: Carte
var _trajet: Trajet
var _reste: Panel
var _metres: Label
var _dit: Label
var _part: Touche
var _efface: Touche
var _tient := false
var _parti := false


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	Quartier.prepare()
	bandeau("brun", "Balade", Color("6d4620"), true, true)
	if _prevues.is_empty():
		_prevues = Rencontres.tire()
		if ui.salon.vie.surprises.lettre.manque("balade"):  # la première lueur : celle du chemin
			for r in _prevues:
				if r.quoi == "tresor":
					r.contient = "lettre"
					break
	_trajet = Trajet.new(partie.souffle())
	Ui.plaque(corps, PLACE.grow(7), Ui.boite(Color("fffdf6"), 26, Color("e0a83a"), 5))
	_carte = Carte.new(PLACE)
	_carte.marques = _prevues
	_carte.bout = true
	_carte.tete = PlanQuartier.CROISEMENTS[Trajet.MAISON]
	_carte.mouse_filter = Control.MOUSE_FILTER_STOP
	_carte.gui_input.connect(_trace)
	corps.add_child(_carte)
	var s := Ui.boite(Color("fffdf6ee"), 26, Color("e0a83a"), 4)
	var p := Ui.plaque(corps, Rect2(119, 146, 620, 66), s)
	_dit = Ui.texte(p, "Trace son chemin du bout du doigt", Rect2(0, 0, 620, 66), 36)
	_colonne()
	_montre()


func _colonne() -> void:
	var x := 866.0
	Ui.texte(corps, "Souffle", Rect2(x, 134, 200, 50), 42, Ui.GRIS)
	Ui.plaque(corps, Rect2(x + 62, 190, 76, 236), Ui.boite(Color("e6dcc4"), 38, Color.WHITE, 6))
	_reste = Ui.plaque(corps, Rect2(x + 70, 198, 60, 220), Ui.boite(Color("7cc653"), 30))
	_metres = Ui.texte(corps, "", Rect2(x, 430, 200, 50), 40, Ui.GRIS)
	_efface = Ui.bouton(corps, "Effacer", Rect2(x, 498, 200, 96), Color("a79a89"), _recommence)
	_efface.bruit = "retour"
	_part = Ui.bouton(corps, "Partir !", Rect2(x, 614, 200, 180), Color("6fbf46"), _en_route)


func _exit_tree() -> void:
	if not _parti:
		Quartier.oublie()


func _trace(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_tient = e.pressed
	if not _tient or not (e is InputEventMouse):
		return
	_carte.accept_event()
	if _trajet.vers(_carte.en_metres(e.position)):
		_montre()


func _recommence() -> void:
	_trajet.efface()
	_montre()


func _montre() -> void:
	var vide := _trajet.vide()
	_carte.trait_fait = _trajet.ligne()
	_carte.trait_fin = PackedVector2Array() if vide else _trajet.fin()
	var libre := clampf(1.0 - _trajet.total() / _trajet.souffle, 0.0, 1.0)
	_reste.size.y = maxf(220.0 * libre, 60.0)
	_reste.position.y = 198.0 + 220.0 - _reste.size.y
	_reste.modulate = Color(1.7, 0.95, 0.75) if libre < 0.16 else Color.WHITE
	_metres.text = "%d m" % roundi(_trajet.total())
	_part.disabled = vide
	_part.modulate.a = 0.45 if vide else 1.0
	_efface.modulate.a = 0.45 if vide else 1.0
	(_dit.get_parent() as Control).visible = vide or _trajet.a_bout()
	if not vide:
		_dit.text = "Plus loin, il serait trop fatigué."


func _en_route() -> void:
	_parti = true
	var prevues := _prevues
	_prevues = []
	ui.salon.part_en_balade(_trajet.complet(), prevues)


static func oublie() -> void:
	_prevues.clear()
