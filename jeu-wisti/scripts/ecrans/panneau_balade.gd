class_name PanneauBalade
extends Page
## L'écran du haut pendant la balade : la carte, où l'on se suit, et ce qu'on a trouvé.

const PLACE := Rect2(14, 132, 829, 663)

var _carte: Carte
var _metres: Label
var _temps: Label
var _pieces: Label
var _coins: Array[TextureRect] = []
var _trouves := -1


func _init(i: Interface) -> void:
	super(i, "fond_liste", true)
	bandeau("vert", "En balade", Color("3f9c26"), false, true)
	Ui.plaque(corps, PLACE.grow(7), Ui.boite(Color("fffdf6"), 26, Color("e0a83a"), 5))
	_carte = Carte.new(PLACE)
	corps.add_child(_carte)
	var x := 866.0
	_metres = _ligne("empreinte", Rect2(x, 140, 200, 76))
	_temps = _ligne("objet_horloge", Rect2(x, 232, 200, 76))
	_pieces = _ligne("piece", Rect2(x, 324, 200, 76))
	Ui.texte(corps, "Trouvés", Rect2(x, 420, 200, 50), 40, Ui.GRIS)
	for k in 3:
		var place := Rect2(x + 47, 474 + k * 108, 106, 104)
		Ui.plaque(corps, place, Ui.boite(Color("fffdf6"), 30, Color("e6dcc4"), 5))
		_coins.append(Ui.image(corps, "question", place.grow(-10)))
		_coins[k].modulate = Color(1, 1, 1, 0.22)
	rafraichit()


func _ligne(image: String, place: Rect2) -> Label:
	Ui.plaque(corps, place, Ui.boite(Color("fffdf6"), 34, Color("e6dcc4"), 4))
	Ui.image(corps, image, Rect2(place.position + Vector2(8, 8), Vector2(60, 60)))
	var ou := Rect2(place.position + Vector2(70, 0), place.size - Vector2(80, 0))
	return Ui.texte(corps, "", ou, 40, Ui.GRIS)


func _process(_delta: float) -> void:
	var p: Promenade = ui.salon.promenade
	if p == null:
		return
	_carte.tete = Vector2(p.chat.position.x, p.chat.position.z)
	_carte.empreintes = p.trace


func rafraichit() -> void:
	var p: Promenade = ui.salon.promenade
	if p == null:
		return
	_carte.marques = p.rencontres.liste
	_carte.trait_fait = p.reste_du_chemin()
	_metres.text = "%d m" % int(p.bilan.metres)
	_temps.text = "%d:%02d" % [int(p.bilan.temps) / 60, int(p.bilan.temps) % 60]
	_pieces.text = str(p.bilan.pieces)
	var l: Array = p.bilan.tresors
	if l.size() != _trouves:
		_trouves = l.size()
		for k in mini(l.size(), _coins.size()):
			_coins[k].texture = Ui.image_de("objet_" + l[k])
			_coins[k].modulate = Color.WHITE
