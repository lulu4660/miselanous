class_name Bulle
extends Control
## Un petit mot en haut de l'image, avec son dessin : il ne coupe rien, et il s'en va tout seul.

const TAILLE := Vector2(690, 126)
const DURE := 3.4

var _t := 0.0
var _anime: Tween


func _init() -> void:
	size = TAILLE
	pivot_offset = TAILLE * 0.5
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func dit(mots: String, image: String, dure := DURE) -> void:
	for c in get_children():
		c.free()
	var x := 34.0 if image == "" else 134.0
	var place := Rect2(x, 8, size.x - x - 26.0, TAILLE.y - 16.0)
	var l := Ui.texte(self, mots, place, 40, Ui.BRUN, Ui.GRAS, HORIZONTAL_ALIGNMENT_LEFT, true)
	# plus il y a à lire, plus elle est haute
	size.y = maxf(TAILLE.y, Ui.hauteur_de(l) + 22.0)
	l.size.y = size.y - 16.0
	var s := Ui.boite(Color("fffdf7f2"), 42, Color("e0a83a"), 6)
	s.shadow_color = Color(0.1, 0.08, 0.1, 0.28)
	s.shadow_size = 10
	Ui.plaque(self, Rect2(Vector2.ZERO, size), s)
	if image != "":
		Ui.image(self, image, Rect2(18, (size.y - 104.0) * 0.5, 104, 104))
	l.move_to_front()
	visible = true
	_t = dure
	_vers(1.0, 0.28, Tween.TRANS_BACK)


## Il a compris : elle s'en va sans attendre.
func efface() -> void:
	_t = minf(_t, 0.01)


func ferme() -> void:
	visible = false
	_t = 0.0


func _process(delta: float) -> void:
	if _t > 0.0:
		_t -= delta
		if _t <= 0.0:
			_vers(0.0, 0.25, Tween.TRANS_QUAD)
			_anime.tween_callback(hide)


func _vers(k: float, dure: float, elan: Tween.TransitionType) -> void:
	if _anime:
		_anime.kill()
	if k > 0.0:
		modulate.a = 0.0
		scale = Vector2.ONE * 0.8
	_anime = create_tween()
	_anime.tween_property(self, "modulate:a", k, dure)
	(
		_anime
		. parallel()
		. tween_property(self, "scale", Vector2.ONE * lerpf(0.9, 1.0, k), dure)
		. set_trans(elan)
		. set_ease(Tween.EASE_OUT)
	)
