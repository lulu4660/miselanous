class_name Ralenti
extends RefCounted
## Il vient de tomber ? Tout a été gardé, os par os : on peut le revoir au ralenti.

signal pret  ## une chute de plus à revoir
signal fini

const LENT := 0.28  ## la vitesse, pendant la chute
const AVANT := 0.75  ## ce qu'on garde avant qu'il perde pied (s)
const APRES := 0.55  ## et une fois debout
const TROP := 520  ## images : au-delà, on oublie le début

var chat: Chat
var actif := false
var chute := ""  ## ce qu'on peut revoir ; vide : rien
var t := 0.0  ## où en est le film (s)

var _film: Array[Array] = []  ## [t, place, cap, tour, lieu, glisse, chair]
var _bon: Array[Array] = []
var _chocs: Array[Vector2] = []  ## (quand, avec quelle force)
var _bon_chocs: Array[Vector2] = []
var _horloge := 0.0
var _perd := -1.0  ## quand il a perdu pied
var _coupe := -1.0  ## quand arrêter de filmer
var _sorte := ""
var _depart := 0.0
var _i := 0
var _avant := []  ## où il était, et ce qu'il faisait, quand on a lancé le film


func _init(c: Chat) -> void:
	chat = c
	c.cascade.relevee.connect(_releve)
	c.cascade.heurt.connect(
		func(force: float, _ou: Vector3) -> void: _chocs.append(Vector2(_horloge, force))
	)


## À chaque image où il court, saute ou tombe.
func note(dt: float) -> void:
	var a := chat.allure
	_horloge += dt
	var tombe := chat.cascade.actif()
	if not (tombe or _coupe > 0.0 or a.vitesse > 0.8 or a.saut > 0.0):
		_film.clear()
		_chocs.clear()
		_perd = -1.0
		return
	var c := a.corps
	_film.append(
		[
			_horloge,
			a.place,
			a.cap,
			c.tour.duplicate(),
			c.lieu.duplicate(),
			c.glisse.duplicate(),
			a.chair().duplicate()
		]
	)
	if _film.size() > TROP:
		_film.pop_front()
	if tombe and _perd < 0.0:
		_perd = _horloge
	if _coupe > 0.0 and _horloge > _coupe:
		_garde()


func _releve(sorte: String) -> void:
	if sorte == "pose" or _perd < 0.0:
		_perd = -1.0
		return
	_sorte = sorte
	_coupe = _horloge + APRES


func _garde() -> void:
	_bon = _film.duplicate()
	while _bon.size() > 2 and _bon[1][0] < _perd - AVANT:
		_bon.pop_front()
	_bon_chocs = _chocs.duplicate()
	_depart = _perd
	chute = _sorte
	_perd = -1.0
	_coupe = -1.0
	pret.emit()


func oublie() -> void:
	chute = ""
	_bon.clear()


# ---------------------------------------------------------------- on le revoit


func joue() -> void:
	if chute == "" or actif or chat.cascade.actif() or chat.porter.actif:
		return
	var a := chat.allure
	_avant = [a.place, a.cap, chat.etat, chat.etage]
	actif = true
	chat.etat = "chute"
	t = _bon[0][0]
	_i = 0


func arrete() -> void:
	if not actif:
		return
	actif = false
	var a := chat.allure
	a.place = _avant[0]
	a.cap = _avant[1]
	chat.etat = _avant[2]
	chat.etage = _avant[3]
	fini.emit()


## Rien ne bouge que lui, comme sur la pellicule.
func maj(dt: float) -> void:
	var veut := LENT if t > _depart - 0.12 and t < _bon[-1][0] - APRES * 0.6 else 0.75
	var de := t
	t += dt * veut
	for c in _bon_chocs:
		if c.x >= de and c.x < t:
			Bruitages.joue("tombe_tapis", lerpf(0.4, 1.0, c.y), 0.55)
	while _i < _bon.size() - 2 and _bon[_i + 1][0] < t:
		_i += 1
	var a: Array = _bon[_i]
	var b: Array = _bon[mini(_i + 1, _bon.size() - 1)]
	var k := clampf((t - a[0]) / maxf(b[0] - a[0], 1e-4), 0.0, 1.0)
	var al := chat.allure
	var c := al.corps
	al.place = (a[1] as Vector3).lerp(b[1], k)
	al.cap = lerp_angle(a[2], b[2], k)
	for i in c.tour.size():
		var u: Basis = a[3][i]
		var w: Basis = b[3][i]
		c.tour[i] = Basis(u.x.lerp(w.x, k), u.y.lerp(w.y, k), u.z.lerp(w.z, k)).orthonormalized()
		c.lieu[i] = (a[4][i] as Vector3).lerp(b[4][i], k)
	for i in c.glisse.size():
		c.glisse[i] = (a[5][i] as Vector3).lerp(b[5][i], k)
	c.applique()
	if t >= _bon[-1][0]:
		arrete()


func chair() -> PackedFloat32Array:
	return _bon[_i][6]


## Où en est le film, de 0 à 1.
func ou_en_est() -> float:
	return clampf(inverse_lerp(_bon[0][0], _bon[-1][0], t), 0.0, 1.0) if actif else 0.0
