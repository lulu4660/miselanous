class_name Outils
extends Control
## Ce qui est posé sur la pièce : la flèche de la maison, les affaires, l'objet sorti, l'ampoule,
## et la main qui suit le doigt.

var ui: Interface
var manche: Manche  ## dehors, le rond sous le doigt qui guide Wisti
var _avec: Control  ## les boutons, quand on est avec lui
var _heure: Label  ## la petite heure, quand on est à la maison
var _ampoule: Touche
var _objet: Touche
var _nom := ""
var _main: TextureRect
var _main_nom := ""
var _prise := 0.0  ## l'anneau qui se remplit pendant qu'on garde le doigt sur lui
var _ou := Vector2.ZERO


func _init(i: Interface) -> void:
	ui = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func pose() -> void:
	for c in get_children():
		c.free()
	_objet = null
	_nom = ""
	_main_nom = ""
	manche = Manche.new()
	manche.size = size
	add_child(manche)
	if ui.salon.promenade and not ui.salon.partie.sait_guider:
		manche.enseigne()
	_avec = Control.new()
	_avec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avec.size = size
	add_child(_avec)
	if ui.salon.promenade:
		_icone("maisonnette", "rentrer", 14.0, ui.rentrer)
	else:
		_icone("retour", "maison", 14.0, ui.maison).bruit = "ouvre"
		_icone("affaires", "affaires", 200.0, ui.ouvre_affaires)
	_ampoule = Ui.touche(_avec, "ampoule", Rect2(size.x - 172, 18, 150, 150), ui.conseil)
	_heure = Ui.etiquette(
		self, "", Rect2(size.x - 210, size.y - 84, 186, 60), HORIZONTAL_ALIGNMENT_RIGHT
	)
	_heure.add_theme_font_size_override("font_size", 54)
	_heure.add_theme_color_override("font_color", Color("3a7fb5"))
	_main = Ui.image(self, "main", Rect2(0, 0, 150, 150))
	_main.pivot_offset = Vector2(75, 75)
	_main.visible = false
	rafraichit()


func _icone(nom: String, mots: String, y: float, action: Callable) -> Touche:
	var t := Ui.touche(_avec, "", Rect2(14, y, 170, 176), action)
	Ui.image(t, nom, Rect2(8, 32, 144, 144))
	Ui.etiquette(t, mots, Rect2(8, 0, 200, 44), HORIZONTAL_ALIGNMENT_LEFT)
	return t


## k : 0 à la maison, 1 avec lui.
func regle(k: float) -> void:
	_avec.modulate.a = k
	_avec.visible = k > 0.02
	_heure.modulate.a = 1.0 - k


func ferme() -> void:
	montre_main("", Vector2.ZERO)


func rafraichit() -> void:
	var h := Time.get_time_dict_from_system()
	_heure.text = "%02d:%02d" % [h.hour, h.minute]
	var allume: bool = ui.salon.promenade != null or ui.veut_quelque_chose()
	var nom := "ampoule" if allume else "ampoule_eteinte"
	(_ampoule.get_child(0) as TextureRect).texture = Ui.image_de(nom)


## La boîte de l'objet sorti : la toucher le range.
func montre_objet(nom: String) -> void:
	if nom == _nom:
		return
	_nom = nom
	if _objet:
		_objet.queue_free()
		_objet = null
	if nom != "":
		_objet = _icone("ranger_" + nom, "ranger", 386.0, ui.salon.range_objet)
		_objet.bruit = "retour"
		_objet.scale = Vector2.ONE * 0.4
		var t := _objet.create_tween()
		t.tween_property(_objet, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)


## On va le prendre : l'anneau se remplit autour du doigt (k de 0 à 1) ; p dans la pièce.
func montre_prise(k: float, p: Vector2) -> void:
	if k == _prise and (k == 0.0 or p == _ou):
		return
	_prise = k
	_ou = p
	queue_redraw()


func _draw() -> void:
	if _prise <= 0.0 or _prise >= 1.0:
		return
	var vu := smoothstep(0.0, 0.25, _prise)
	draw_arc(_ou, 118.0, 0.0, TAU, 72, Color(1, 1, 1, 0.40 * vu), 13.0, true)
	var fin := -PI * 0.5 + TAU * _prise
	draw_arc(_ou, 118.0, -PI * 0.5, fin, 72, Color(1.0, 0.85, 0.45, vu), 13.0, true)


## La main (ou la brosse) sous le doigt ; p dans la pièce.
func montre_main(nom: String, p: Vector2) -> void:
	_main.visible = nom != ""
	if nom == "":
		return
	if nom != _main_nom:
		_main_nom = nom
		_main.texture = Ui.image_de(nom)
	_main.position = p - Vector2(75, 95)
