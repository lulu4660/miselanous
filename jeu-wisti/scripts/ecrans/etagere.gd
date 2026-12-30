class_name Etagere
extends Control
## Le rayon d'un magasin : deux rangées de cartes que le doigt fait défiler. Il ne dessine que ce
## qu'on voit, et charge les images au fil du défilement.

signal choisi(quoi: String)

const FROTTE := 3.6
const PAR_IMAGE := 3  ## vignettes chargées par image, au plus

var rangs := 2
var large := 196.0  ## d'une carte
var nue := false  ## des onglets : rien que l'image
var de := 0.0  ## de combien c'est défilé
var marque := ""  ## la carte entourée : ce qui est posé en ce moment

var _l: Array[Dictionary] = []
var _doigt := false
var _parti := 0.0
var _bouge := 0.0
var _elan := 0.0
var _enfonce := -1
var _images := {}
var _fond := Ui.boite(Color.WHITE, 26, Color("e2dccd"), 3)
var _a_toi := Ui.boite(Color("f1f8e6"), 26, Color("a9cf86"), 4)
var _entoure := Ui.boite(Color.TRANSPARENT, 28, Color("f0a52c"), 9)
var _gras: Font = load(Ui.GRAS)
var _piece := Ui.image_de("piece")


func _init(place: Rect2, n := 2, onglets := false) -> void:
	position = place.position
	size = place.size
	rangs = n
	nue = onglets
	if onglets:
		large = 112.0
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


## l : {quoi, prix, n, image, mots} ; n : combien on en a, prix : 0 si c'est à toi pour toujours.
func montre(l: Array[Dictionary], ou := 0.0) -> void:
	_l = l
	de = clampf(ou, 0.0, _fin())
	_elan = 0.0
	queue_redraw()


func _fin() -> float:
	return maxf(ceilf(float(_l.size()) / rangs) * large + 12.0 - size.x, 0.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_doigt = true
			_parti = e.position.x
			_bouge = 0.0
			_elan = 0.0
			_enfonce = _sous(e.position)
			queue_redraw()
		elif _doigt:
			_doigt = false
			var i := _enfonce
			_enfonce = -1
			queue_redraw()
			if i >= 0 and i == _sous(e.position) and _bouge < 26.0:
				choisi.emit(_l[i].quoi)
		accept_event()
	elif e is InputEventMouseMotion and _doigt:
		_bouge += absf(e.relative.x)
		if _bouge >= 26.0:
			_enfonce = -1
			de = clampf(de - e.relative.x, 0.0, _fin())
			_elan = lerpf(_elan, -e.velocity.x, 0.5)
			queue_redraw()
		accept_event()


func _sous(p: Vector2) -> int:
	var i := int((p.x + de - 6.0) / large) * rangs + int(p.y / (size.y / rangs))
	return i if i >= 0 and i < _l.size() and p.y < size.y else -1


func _process(delta: float) -> void:
	if not _doigt and absf(_elan) > 8.0:
		var avant := de
		de = clampf(de + _elan * delta, 0.0, _fin())
		_elan = 0.0 if de == avant else _elan * exp(-delta * FROTTE)
		queue_redraw()


func _draw() -> void:
	var h := size.y / rangs
	var reste := PAR_IMAGE
	for i in range(int(de / large) * rangs, _l.size()):
		var x := 6.0 + (i / rangs) * large - de
		if x > size.x:
			break
		var r := Rect2(x + 5, (i % rangs) * h + 4, large - 10, h - 9)
		if i == _enfonce:
			r = r.grow(-5)
		var l := _l[i]
		draw_style_box(_a_toi if l.n > 0 else _fond, r)
		if not _images.has(l.image) and reste > 0:
			reste -= 1
			_images[l.image] = load(l.image) if ResourceLoader.exists(l.image) else null
		if _images.get(l.image):
			var cote := minf(r.size.x - 8, r.size.y - (6 if nue else 46))
			var o := Vector2(r.get_center().x - cote * 0.5, r.position.y + (3 if nue else 4))
			draw_texture_rect(_images[l.image], Rect2(o, Vector2.ONE * cote), false)
		if not nue:
			_dessous(l, r)
		if l.quoi == marque:
			draw_style_box(_entoure, r)
	if reste == 0:
		queue_redraw.call_deferred()


## Sous l'image : combien on en a, ou son prix.
func _dessous(l: Dictionary, r: Rect2) -> void:
	var mots: String = l.get("mots", "")
	var c := Color("5f8f3c")
	if mots == "":
		mots = "× %d" % l.n if l.n > 0 else ("à toi" if l.prix == 0 else str(l.prix))
		if l.n <= 0 and l.prix > 0:
			c = Ui.BRUN if l.get("assez", true) else Color("c07a63")
	var large := _gras.get_string_size(mots, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var piece: bool = l.n <= 0 and l.prix > 0 and not l.has("mots")
	var x := r.get_center().x - (large + (40.0 if piece else 0.0)) * 0.5
	var y := r.end.y - 14
	if piece:
		draw_texture_rect(_piece, Rect2(x - 2, y - 33, 40, 40), false)
		x += 40.0
	draw_string(_gras, Vector2(x, y), mots, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, c)
