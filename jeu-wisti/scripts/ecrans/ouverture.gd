class_name Ouverture
extends Control
## L'écran du titre : la pièce en plein écran, eux deux au soleil, leurs noms peints dessus.
## On touche : l'image se range à sa place et les menus montent, sans jamais couper.

signal fini

const MONTE := 1.15  ## le temps que tout se range
const AXE := 0.60  ## où il est dans la hauteur de l'écran
const LARGE := 0.86  ## la vue, un peu plus serrée qu'à la maison

var plein := 1.0  ## 1 : tout l'écran, 0 : le jeu est en place
var axe := AXE

var _titre: TextureRect
var _mots: Label
var _t := 0.0
var _la := false  ## le rideau est ouvert : avant, rien ne s'écrit et rien ne s'écoute
var _part := false
var _arrive: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_titre = Ui.image(self, "titre_deux" if Duo.possible() else "titre", Rect2())
	_titre.size = Vector2(760, 554) if Duo.possible() else Vector2(820, 352)
	_titre.pivot_offset = _titre.size * 0.5
	_titre.modulate.a = 0.0
	_mots = Ui.texte(self, "Touche l'écran", Rect2(0, 0, 900, 90), 58, Color("fff6df"))
	_mots.add_theme_color_override("font_outline_color", Color("3a2529"))
	_mots.add_theme_constant_override("outline_size", 22)
	_mots.modulate.a = 0.0


func pose(taille: Vector2, marge: float) -> void:
	size = taille
	_titre.position = Vector2((size.x - _titre.size.x) * 0.5, size.y * 0.07 + marge)
	_mots.position = Vector2((size.x - 900.0) * 0.5, size.y * 0.88 - marge)


## Le rideau vient de s'ouvrir : son nom arrive.
func montre() -> void:
	_t = 0.0
	_la = true
	_titre.scale = Vector2.ONE * 0.7
	var t := create_tween()
	_arrive = t
	t.tween_interval(0.25)
	t.tween_property(_titre, "modulate:a", 1.0, 0.25)
	(
		t
		. parallel()
		. tween_property(_titre, "scale", Vector2.ONE, 0.75)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	t.tween_interval(0.5)
	t.tween_property(_mots, "modulate:a", 1.0, 0.5)


func _process(delta: float) -> void:
	if not _la:
		return
	_t += delta
	_titre.rotation = sin(_t * 0.9) * 0.012
	if not _part and _t > 2.0:
		_mots.modulate.a = 0.86 + 0.14 * cos((_t - 2.0) * 2.6)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		commence()


func commence() -> void:
	if _part or _t < 0.45:
		return
	Bruits.joue("ouvre")
	var t := _quitte_le_titre()
	t.parallel().tween_property(self, "plein", 0.0, MONTE).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_IN_OUT
	)
	t.tween_callback(fini.emit)


## Il prend son élan, et s'envole.
func _quitte_le_titre() -> Tween:
	_part = true
	if _arrive:
		_arrive.kill()
	_titre.modulate.a = 1.0
	var t := create_tween()
	t.tween_property(_mots, "modulate:a", 0.0, 0.15)
	t.parallel().tween_property(_titre, "scale", Vector2.ONE * 1.06, 0.12)
	(
		t
		. tween_property(_titre, "position:y", -40.0 - _titre.size.y, 0.45)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_IN)
	)
	return t
