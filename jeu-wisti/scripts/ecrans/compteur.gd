class_name Compteur
extends CanvasLayer
## Le nombre d'images par seconde, dans un coin. Il compte les images vraiment faites, sur une
## demi-seconde ; la pastille passe au jaune sous 50, au rouge sous 30. Dessous, en petit : ce qui
## prend du temps dans une image, et la plus longue des cinq dernières secondes.

const TOUS_LES := 500000  ## (µs)

const GARDE := 10  ## combien de demi-secondes on se rappelle

var _mots: Label
var _details: Label
var _point: StyleBoxFlat
var _finesse: Finesse
var _images := 0
var _depuis := Time.get_ticks_usec()
var _avant := _depuis
var _longue := 0  ## la plus longue image depuis la dernière fois (µs)
var _longues := PackedInt32Array()
var _debut := 0
var _calcul := 0  ## le plus long calcul d'une image depuis la dernière fois, sans le dessin (µs)


func _init(marge: float, finesse: Finesse) -> void:
	_finesse = finesse
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tout := Control.new()
	tout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tout)
	var fond := Ui.plaque(
		tout, Rect2(26, marge + 12, 190, 56), Ui.boite(Color(0.09, 0.08, 0.1, 0.72), 28)
	)
	_point = Ui.boite(Color.GRAY, 9)
	Ui.plaque(fond, Rect2(20, 19, 18, 18), _point)
	_mots = Ui.texte(fond, "... FPS", Rect2(40, 0, 142, 54), 34, Color.WHITE)
	var bas := Ui.plaque(
		tout, Rect2(26, marge + 74, 430, 40), Ui.boite(Color(0.09, 0.08, 0.1, 0.6), 20)
	)
	_details = Ui.texte(bas, "", Rect2(8, 0, 414, 38), 21, Color(1, 1, 1, 0.92))


func _ready() -> void:
	get_tree().process_frame.connect(_commence)
	RenderingServer.frame_pre_draw.connect(_calcule)


func _commence() -> void:
	_debut = Time.get_ticks_usec()


func _calcule() -> void:
	if _debut > 0:
		_calcul = maxi(_calcul, Time.get_ticks_usec() - _debut)


func _process(_delta: float) -> void:
	_images += 1
	var t := Time.get_ticks_usec()
	_longue = maxi(_longue, t - _avant)
	_avant = t
	if t - _depuis < TOUS_LES:
		return
	var fps := roundi(_images * 1e6 / (t - _depuis))
	_images = 0
	_depuis = t
	var repos := Engine.max_fps > 0 and Engine.max_fps < 50  # ils dorment, rien ne presse
	_mots.text = "repos" if repos else "%d FPS" % fps
	_longues.append(_longue)
	_longue = 0
	if _longues.size() > GARDE:
		_longues.remove_at(0)
	var l := Array(_longues)
	_details.text = (
		"calcul %d  dessin %d  pire %d ms  finesse %d"
		% [
			roundi(_calcul / 1000.0),
			roundi(_finesse.dessin()),
			roundi(l.max() / 1000.0),
			_finesse.niveau
		]
	)
	_calcul = 0
	_point.bg_color = Color(
		"7fd06a" if fps >= 50 or repos else ("f2c84b" if fps >= 30 else "e9604f")
	)
