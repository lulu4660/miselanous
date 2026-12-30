class_name Compteur
extends CanvasLayer
## Le nombre d'images par seconde, dans un coin. Il compte les images vraiment faites, sur une
## demi-seconde ; la pastille passe au jaune sous 50, au rouge sous 30.

const TOUS_LES := 500000  ## (µs)

var _mots: Label
var _point: StyleBoxFlat
var _images := 0
var _depuis := Time.get_ticks_usec()


func _init(marge: float) -> void:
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


func _process(_delta: float) -> void:
	_images += 1
	var t := Time.get_ticks_usec()
	if t - _depuis < TOUS_LES:
		return
	var fps := roundi(_images * 1e6 / (t - _depuis))
	_images = 0
	_depuis = t
	_mots.text = "%d FPS" % fps
	_point.bg_color = Color("7fd06a" if fps >= 50 else ("f2c84b" if fps >= 30 else "e9604f"))
