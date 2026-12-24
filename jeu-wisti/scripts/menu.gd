class_name Menu
extends CanvasLayer
## Petit menu : son, vibrations, comment jouer, crédits.

signal change

const AIDE := (
	"Glisse le doigt sur lui : tu le caresses.\n"
	+ "Touche le sol, le fauteuil ou le buffet : il y va.\n"
	+ "Glisse à côté de lui : tu tournes autour.\n"
	+ "Écarte deux doigts : tu t'approches."
)
const CREDITS := (
	"Wisti est joué par lui-même.\n\n"
	+ "Modèle 3D de départ : « 3d modelling my cat: Fripouille » de guillaume.bolis (Sketchfab), "
	+ "licence CC BY 4.0, remodelé et animé pour ce jeu.\n\n"
	+ "Meubles et plantes du salon : Poly Haven (CC0), repeints pour ce jeu.\n\n"
	+ "Écritures : Patrick Hand (Patrick Wagesreiter), "
	+ "Caveat Brush (Google), licence OFL.\n\n"
	+ "Fait avec Godot Engine (licence MIT)."
)

var son := true
var vibrations := true

var _panneau: PanelContainer
var _bouton: Button
var _b_son: Button
var _b_vib: Button


func _ready() -> void:
	_bouton = fait_bouton("", 40)
	_bouton.icon = load("res://textures/menu.png")
	_bouton.custom_minimum_size = Vector2(168, 168)
	for etat in ["normal", "hover", "pressed"]:
		var rond := papier("papier_rond_appuye" if etat == "pressed" else "papier_rond", 42, 40)
		rond.set_texture_margin_all(0.0)
		_bouton.add_theme_stylebox_override(etat, rond)
	_bouton.expand_icon = true
	_bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_bouton)
	_bouton.pressed.connect(func() -> void: _panneau.visible = not _panneau.visible)
	_panneau = PanelContainer.new()
	_panneau.add_theme_stylebox_override("panel", papier("papier", 74, 70))
	_panneau.custom_minimum_size = Vector2(860, 0)
	_panneau.visible = false
	add_child(_panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	_panneau.add_child(v)
	_b_son = fait_bouton("", 54)
	_b_vib = fait_bouton("", 54)
	_b_son.pressed.connect(
		func() -> void:
			son = not son
			applique()
	)
	_b_vib.pressed.connect(
		func() -> void:
			vibrations = not vibrations
			applique()
	)
	v.add_child(_b_son)
	v.add_child(_b_vib)
	v.add_child(_fait_texte(AIDE, 46))
	v.add_child(_fait_texte(CREDITS, 32))
	var f := fait_bouton("Retour", 54)
	f.pressed.connect(func() -> void: _panneau.visible = false)
	v.add_child(f)
	# la hauteur du texte n'est connue qu'une fois affiché : le panneau s'y ajuste
	_panneau.minimum_size_changed.connect(_panneau.reset_size, CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_place)
	applique()
	_place()


func applique() -> void:
	_b_son.text = "Son : oui" if son else "Son : non"
	_b_vib.text = "Vibrations : oui" if vibrations else "Vibrations : non"
	AudioServer.set_bus_mute(0, not son)
	change.emit()


func _place() -> void:
	var vue := get_viewport().get_visible_rect().size
	var haut := 40.0
	if OS.has_feature("mobile"):
		# évite l'encoche de l'écran
		var fen := Vector2(DisplayServer.window_get_size())
		haut += DisplayServer.get_display_safe_area().position.y * vue.y / maxf(fen.y, 1.0)
	_bouton.reset_size()
	_bouton.position = Vector2(vue.x - _bouton.size.x - 40.0, haut)
	_panneau.reset_size()
	_panneau.position = Vector2((vue.x - 860.0) * 0.5, haut + 150.0)


static func _fait_texte(texte: String, taille: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", load("res://polices/PatrickHand.woff"))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Color(0.30, 0.21, 0.16))
	return l


## Un morceau de papier découpé (atelier/interface.py) : ses coins ne s'étirent pas.
static func papier(nom: String, marge_x: float, marge_y: float) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://textures/%s.png" % nom)
	s.set_texture_margin_all(96.0)
	s.content_margin_left = marge_x
	s.content_margin_right = marge_x
	s.content_margin_top = marge_y
	s.content_margin_bottom = marge_y + 6.0
	return s


static func fait_bouton(texte: String, taille: int) -> Button:
	var b := Button.new()
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 196)
	b.add_theme_font_override("font", load("res://polices/CaveatBrush.woff"))
	b.add_theme_font_size_override("font_size", taille)
	for etat in ["normal", "hover"]:
		b.add_theme_stylebox_override(etat, papier("papier", 60, 40))
	b.add_theme_stylebox_override("pressed", papier("papier_appuye", 60, 40))
	for etat in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(etat, Color(0.24, 0.16, 0.12))
	return b
