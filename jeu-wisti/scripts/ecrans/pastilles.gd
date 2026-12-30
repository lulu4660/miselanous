class_name Pastilles
extends Control
## Une rangée de couleurs à toucher : chaque rond montre un jeu de couleurs entier.
## S'il y en a trop, le doigt les fait défiler.

signal choisie(i: int)

var pas := 108.0
var choix := -1

var _l: Array[PackedColorArray] = []
var _rangs := 1
var _de := 0.0
var _doigt := false
var _bouge := 0.0


func _init(place: Rect2, l: Array[PackedColorArray], i := -1, rangs := 1) -> void:
	position = place.position
	size = place.size
	_l = l
	_rangs = rangs
	pas = minf(size.y / rangs, 108.0)
	choix = i
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if i >= 0:
		_de = clampf((i / rangs + 0.5) * pas - size.x * 0.5, 0.0, _fin())


func _fin() -> float:
	return maxf(ceilf(float(_l.size()) / _rangs) * pas + 8.0 - size.x, 0.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_doigt = true
			_bouge = 0.0
		elif _doigt:
			_doigt = false
			var i := int((e.position.x + _de - 4.0) / pas) * _rangs + int(e.position.y / pas)
			if _bouge < 24.0 and i >= 0 and i < _l.size() and e.position.y < pas * _rangs:
				choix = i
				choisie.emit(i)
			queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _doigt:
		_bouge += absf(e.relative.x)
		if _bouge >= 24.0:
			_de = clampf(_de - e.relative.x, 0.0, _fin())
			queue_redraw()
		accept_event()


func _draw() -> void:
	for i in _l.size():
		var o := Vector2((i / _rangs + 0.5) * pas + 4.0 - _de, (i % _rangs + 0.5) * pas)
		if o.x < -pas or o.x > size.x + pas:
			continue
		var r := pas * 0.36
		draw_circle(
			o,
			r + (13.0 if i == choix else 6.0),
			Color("f0a52c") if i == choix else Color("d9d0bd"),
			true,
			-1.0,
			true
		)
		draw_circle(o, r + 5.0, Color.WHITE, true, -1.0, true)
		_rond(o, r, _l[i])


## Le rond, en parts : une par couleur.
func _rond(o: Vector2, r: float, c: PackedColorArray) -> void:
	var n := mini(c.size(), 4)
	if n < 2:
		draw_circle(o, r, c[0] if n else Color.WHITE, true, -1.0, true)
		return
	draw_circle(o, r, c[0], true, -1.0, true)
	for k in range(1, n):
		var de := -PI * 0.25 + TAU * k / n
		var p := PackedVector2Array([o])
		for j in 13:
			p.append(o + Vector2.from_angle(de + TAU / n * j / 12.0) * r)
		draw_colored_polygon(p, c[k])
