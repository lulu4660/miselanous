class_name Titre
extends Control
## Le nom du jeu, en trois couches : le chat, les lettres, et ses pattes posées dessus. On le
## taquine ? Son nez chatouille, il éternue, et il file se cacher derrière les lettres.
## Dessiné par atelier/ecrans/logo.py, qui donne la place de chaque couche.

signal eternue

const TAILLE := Vector2(900, 476)
const DE := 900.0 / 940.0  ## du dessin à l'écran
const TETE := Rect2(428, 0, 335, 298)
const MOTS := Rect2(0, 222, 940, 275)
const PATTES := Rect2(454, 204, 283, 99)
const BAS := 448.0  ## derrière les lettres, il ne dépasse pas en dessous
const CACHE := 205.0  ## de combien il descend pour se cacher
const OREILLES := 118.0  ## et quand seules ses oreilles dépassent
const COMBIEN := 3  ## de petits coups avant qu'il éternue
const SOUFFLE := Vector2(595, 205)  ## sa bouche

var _tete: TextureRect
var _pattes: TextureRect
var _mots: TextureRect
var _bruit: Label
var _coups := 0
var _t := 0.0
var _occupe := false
var _cligne := 2.8


func _init() -> void:
	size = TAILLE
	pivot_offset = TAILLE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := Control.new()
	fond.clip_contents = true
	fond.position = Vector2(0, -90) * DE
	fond.size = Vector2(940, BAS + 90) * DE
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	_tete = _couche(fond, "titre_tete", TETE, Vector2(0, 90))
	_mots = _couche(self, "titre_mots", MOTS)
	_pattes = _couche(self, "titre_pattes", PATTES)
	_tete.pivot_offset = Vector2(TETE.size.x * 0.5, TETE.size.y) * DE
	_bruit = Ui.texte(self, "Atchoum !", Rect2(60, 40, 400, 110), 72, Color("fff6df"))
	_bruit.add_theme_color_override("font_outline_color", Color("43263a"))
	_bruit.add_theme_constant_override("outline_size", 26)
	_bruit.pivot_offset = Vector2(400, 90)
	_bruit.rotation = -0.12
	_bruit.modulate.a = 0.0


static func _couche(dans: Node, nom: String, r: Rect2, plus := Vector2.ZERO) -> TextureRect:
	return Ui.image(dans, nom, Rect2((r.position + plus) * DE, r.size * DE))


func _process(delta: float) -> void:
	_t += delta
	if _occupe:
		return
	_cligne -= delta
	if _cligne < 0.0:
		_mine("ravi" if _cligne > -0.13 else "")
		if _cligne < -0.13:
			_cligne = randf_range(2.2, 5.0)


func _mine(quoi: String) -> void:
	_tete.texture = Ui.image_de("titre_tete" + ("_" + quoi if quoi != "" else ""))


## Est-ce lui que le doigt vient de toucher ? p : dans l'écran du titre.
func touche(p: Vector2) -> bool:
	if modulate.a < 0.9:
		return false
	var ici := get_transform().affine_inverse() * p
	if _occupe:
		return Rect2(TETE.position * DE, (TETE.size + Vector2(0, 90)) * DE).has_point(ici)
	if not Rect2(TETE.position * DE, TETE.size * DE).grow(-18.0).has_point(ici):
		return false
	_coups += 1
	if _coups >= COMBIEN:
		_coups = 0
		_eternue()
	else:
		_chatouille(_coups)
	return true


## Un petit coup sur le nez : il plisse les yeux, et ça monte.
func _chatouille(n: int) -> void:
	_occupe = true
	Bruits.joue("tinte", 0.9 + 0.12 * n)
	_mine("ravi" if n == 1 else "pique")
	var t := create_tween()
	t.tween_property(_tete, "scale", Vector2(1.05, 0.93), 0.08)
	t.tween_property(_tete, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_ELASTIC).set_ease(
		Tween.EASE_OUT
	)
	if n > 1:  # son nez le démange
		for i in 6:
			t.tween_property(_tete, "rotation", 0.018 * (1.0 if i % 2 == 0 else -1.0), 0.05)
		t.tween_property(_tete, "rotation", 0.0, 0.05)
	t.tween_interval(0.12)
	t.tween_callback(_fini)


func _fini() -> void:
	_occupe = false
	_mine("")
	_cligne = randf_range(1.5, 3.5)


func _eternue() -> void:
	_occupe = true
	_mine("pique")
	var ici := _tete.position.y
	var t := create_tween()
	# il prend son souffle…
	Bruits.joue("atchoum")
	t.tween_property(_tete, "position:y", ici - 26.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT
	)
	t.parallel().tween_property(_tete, "scale", Vector2(0.97, 1.05), 0.42)
	t.tween_callback(_souffle)
	t.tween_property(_tete, "position:y", ici + 20.0, 0.06)
	t.parallel().tween_property(_tete, "scale", Vector2(1.16, 1.02), 0.06)
	t.tween_property(_tete, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	t.parallel().tween_property(_tete, "position:y", ici, 0.34)
	t.tween_interval(0.35)
	# … et tout confus, il file se cacher
	t.tween_callback(_mine.bind(""))
	t.tween_interval(0.30)
	t.tween_property(_pattes, "modulate:a", 0.0, 0.08)
	t.parallel().tween_property(_tete, "position:y", ici + CACHE * DE, 0.24).set_trans(
		Tween.TRANS_BACK
	)
	t.tween_interval(1.5)
	t.tween_property(_tete, "position:y", ici + OREILLES * DE, 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.8)
	t.tween_callback(_mine.bind("ravi"))
	t.tween_property(_tete, "position:y", ici, 0.40).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	t.parallel().tween_property(_pattes, "modulate:a", 1.0, 0.10).set_delay(0.12)
	t.tween_interval(0.7)
	t.tween_callback(_fini)


## Le souffle : les lettres sursautent, et le mot s'envole.
func _souffle() -> void:
	_mine("atchoum")
	eternue.emit()
	Input.vibrate_handheld(35)
	var la := _mots.position
	var t := create_tween()
	for d: Vector2 in [Vector2(-9, 13), Vector2(8, -6), Vector2(-5, 4), Vector2(3, -2)]:
		t.tween_property(_mots, "position", la + d, 0.05)
	t.tween_property(_mots, "position", la, 0.06)
	var m := create_tween()
	_bruit.scale = Vector2.ONE * 0.4
	m.tween_property(_bruit, "modulate:a", 1.0, 0.05)
	(
		m
		. parallel()
		. tween_property(_bruit, "scale", Vector2.ONE, 0.25)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	m.tween_interval(0.75)
	m.tween_property(_bruit, "modulate:a", 0.0, 0.3)
