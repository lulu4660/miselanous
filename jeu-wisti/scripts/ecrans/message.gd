class_name Message
extends Control
## La boîte de texte : on touche pour continuer, ou on répond oui ou non.

const HAUTE := 330.0
const TEXTE := Rect2(58, 38, 884, 230)  ## la place des mots ; elle grandit s'il y en a plus

var _file: Array[Dictionary] = []
var _boite: Control
var _t := 0.0
var _patte: Control
var _marge := 0.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func pose(taille: Vector2, marge: float) -> void:
	size = taille
	_marge = marge


func dit(mots: String, suite := Callable(), question := false) -> void:
	_file.append({mots = mots, suite = suite, question = question})
	if _file.size() == 1:
		_ouvre()


func ouvert() -> bool:
	return visible


## Comme si on répondait non, ou qu'on touchait la boîte.
func passe() -> void:
	if not _file.is_empty():
		_ferme(not _file[0].question)


func _ouvre() -> void:
	var m: Dictionary = _file[0]
	visible = true
	_t = 0.0
	Bruits.joue("message")
	_boite = Control.new()
	_boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boite)
	var l := Ui.recit(_boite, m.mots, Rect2(TEXTE.position, Vector2(TEXTE.size.x, 1200)), 46)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plus := maxf(0.0, Ui.hauteur_de(l) - TEXTE.size.y)
	l.size.y = TEXTE.size.y + plus
	var haute := HAUTE + plus + (110.0 if m.question else 0.0)
	_boite.size = Vector2(1000, haute)
	_boite.position = Vector2((size.x - 1000.0) * 0.5, size.y - haute - _marge - 30.0)
	var s := Ui.boite(Color("fffdf7"), 46, Color("e0a83a"), 9)
	s.shadow_color = Color(0.1, 0.08, 0.1, 0.35)
	s.shadow_size = 18
	Ui.plaque(_boite, Rect2(Vector2.ZERO, _boite.size), s)
	l.move_to_front()
	if m.question:
		Ui.bouton(
			_boite, "Oui", Rect2(110, 290 + plus, 360, 108), Color("6fbf46"), _ferme.bind(true)
		)
		var non := Rect2(530, 290 + plus, 360, 108)
		Ui.bouton(_boite, "Non", non, Color("ee8a6c"), _ferme.bind(false)).bruit = "retour"
		_patte = null
	else:
		_patte = Ui.image(_boite, "continuer", Rect2(900, haute - 92.0, 72, 72))
	_boite.pivot_offset = _boite.size * 0.5
	_boite.scale = Vector2.ONE * 0.86
	_boite.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_boite, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	t.tween_property(_boite, "modulate:a", 1.0, 0.12)


func _process(delta: float) -> void:
	_t += delta
	if visible and _patte:
		_patte.pivot_offset = _patte.size * 0.5
		_patte.scale = Vector2.ONE * (1.0 + 0.10 * sin(_t * 5.0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 0.25:
		accept_event()
		if not _file.is_empty() and not _file[0].question:
			Bruits.joue("clic")
			_ferme(true)


func _ferme(oui: bool) -> void:
	var m: Dictionary = _file.pop_front()
	_boite.queue_free()
	_boite = null
	visible = false
	if oui and m.suite.is_valid():
		m.suite.call()
	if not _file.is_empty() and _boite == null:
		_ouvre()
