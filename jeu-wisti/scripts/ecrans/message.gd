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
var _lui: Luciano  ## celui qui parle, quand c'est Luciano
var _tapes := 0  ## combien de fois, coup sur coup, on a tapoté ses lunettes
var _t_tape := 9.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func pose(taille: Vector2, marge: float) -> void:
	size = taille
	_marge = marge


## geste : c'est Luciano qui le dit, et ce qu'il fait en le disant.
func dit(mots: String, suite := Callable(), question := false, geste := "") -> void:
	if geste != "" and not Luciano.existe():
		geste = ""
	if geste != "" and _file.size() < 2:  # jamais plus d'un dessin d'avance : ils sont grands
		Luciano.prepare(Luciano.CHEZ_TOI, geste)
	_file.append({mots = mots, suite = suite, question = question, geste = geste})
	if _file.size() == 1:
		_ouvre()


func ouvert() -> bool:
	return visible


## Comme si on répondait non, ou qu'on touchait la boîte.
func passe() -> void:
	if not _file.is_empty():
		_ferme(not _file[0].question)


## Tout ce qui attendait, d'un coup.
func passe_tout() -> void:
	for i in 30:
		if _file.is_empty():
			return
		passe()


func _ouvre() -> void:
	var m: Dictionary = _file[0]
	if _file.size() > 1 and _file[1].geste != "":
		Luciano.prepare(Luciano.CHEZ_TOI, _file[1].geste)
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
	_fait_parler(m, l)
	_boite.pivot_offset = _boite.size * 0.5
	_boite.scale = Vector2.ONE * 0.86
	_boite.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_boite, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	t.tween_property(_boite, "modulate:a", 1.0, 0.12)


## Luciano se tient derrière la boîte ; il reste là tant que c'est lui qui parle.
func _fait_parler(m: Dictionary, l: Label) -> void:
	if m.geste == "":
		if _lui:
			_lui.s_en_va()
		_lui = null
		return
	Luciano.etiquette(_boite)
	var place := Rect2(_boite.position, _boite.size)
	if _lui:
		_lui.reste(place)
	else:
		_lui = Luciano.new()
		add_child(_lui)
		move_child(_lui, 0)
		_lui.arrive(place)
	_lui.parle(m.geste, l)


func _process(delta: float) -> void:
	_t += delta
	_t_tape += delta
	if visible and _patte:
		_patte.pivot_offset = _patte.size * 0.5
		_patte.scale = Vector2.ONE * (1.0 + 0.10 * sin(_t * 5.0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 0.25:
		accept_event()
		if _lui and _lui.touche_ses_lunettes(e.position, _tapes):
			_sur_ses_lunettes()
			return
		if _lui and _lui.finit_sa_phrase():
			return
		if not _file.is_empty() and not _file[0].question:
			Bruits.joue("clic")
			_ferme(true)


## Cinq fois de suite : il les enlève, les essuie, et en dit trop. Puis il reprend où il en était.
func _sur_ses_lunettes() -> void:
	_tapes = _tapes + 1 if _t_tape < 1.6 else 1
	_t_tape = 0.0
	if _tapes < 5 or _file[0].geste in ["essuie", "rougit"]:
		return
	_tapes = 0
	var ui := get_parent() as Interface
	var n := int(ui.partie.sait.get("lunettes", 0))
	ui.partie.sait["lunettes"] = n + 1
	var l: Array = Luciano.LUNETTES[n % Luciano.LUNETTES.size()]
	for k: int in [1, 0]:
		var g: String = ["essuie", "rougit"][k]
		Luciano.prepare(Luciano.CHEZ_TOI, g)
		_file.push_front({mots = l[k], suite = Callable(), question = false, geste = g})
	_boite.queue_free()
	_ouvre()
	Bruits.joue("essuie")
	ui.salon.vie.surprises.trouve("lunettes")


func _ferme(oui: bool) -> void:
	var m: Dictionary = _file.pop_front()
	_boite.queue_free()
	_boite = null
	visible = false
	if _lui and _file.is_empty():
		_lui.queue_free()
		_lui = null
	if oui and m.suite.is_valid():
		m.suite.call()
	if not _file.is_empty() and _boite == null:
		_ouvre()
