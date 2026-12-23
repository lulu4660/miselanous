class_name Souple
extends RefCounted
## Ce qui suit le mouvement avec un temps de retard : la queue, le ventre, le poids du corps.

var ballant := Vector3.ZERO  ## de combien le ventre se balance, dans le repère du corps (m)
var tangue := 0.0  ## le corps plonge quand il freine, se tasse en arrière quand il démarre (degrés)

var _sens := PackedVector3Array()  ## direction de chaque anneau de la queue, dans la pièce
var _elan := PackedVector3Array()
var _v_ballant := Vector3.ZERO
var _v_tangue := 0.0
var _avant := Vector3.ZERO
var _v_avant := Vector3.ZERO
var _neuf := true


func remet() -> void:
	_neuf = true


## d : directions de la queue dans le repère du corps ; mou : 1 debout, moins quand elle est posée.
func queue(v: PackedVector3Array, cap: float, mou: float, delta: float) -> void:
	var b := Basis(Vector3.UP, cap)
	var inv := b.transposed()
	if _sens.size() != 7:
		_sens.resize(7)
		_elan.resize(7)
	delta = minf(delta, 0.034)
	for i in 7:
		var but := b * v[Corps.QUEUE + i].normalized()
		if _neuf:
			_sens[i] = but
			_elan[i] = Vector3.ZERO
			continue
		# plus on va vers le bout, plus elle traîne
		var raide := lerpf(900.0, lerpf(210.0, 38.0, i / 6.0), mou)
		var frein := 2.0 * sqrt(raide) * lerpf(1.0, 0.62, mou)
		for pas in 2:
			_elan[i] += ((but - _sens[i]) * raide - _elan[i] * frein) * delta * 0.5
			_sens[i] += _elan[i] * delta * 0.5
		var d := _sens[i].normalized()
		_elan[i] -= d * _elan[i].dot(d)
		_sens[i] = d
		v[Corps.QUEUE + i] = inv * d
	_neuf = false


## place : le milieu du ventre dans la pièce.
func poids(place: Vector3, cap: float, delta: float) -> void:
	delta = clampf(delta, 0.004, 0.034)
	var vit := (place - _avant) / delta
	var acc := (vit - _v_avant) / delta
	_avant = place
	_v_avant = vit
	if _neuf or acc.length() > 60.0:
		acc = Vector3.ZERO
	acc = Basis(Vector3.UP, -cap) * acc
	_v_ballant += (-acc * 0.55 - ballant * 190.0 - _v_ballant * 9.0) * delta
	ballant = (ballant + _v_ballant * delta).limit_length(0.009)
	_v_tangue += (-acc.z * 26.0 - tangue * 60.0 - _v_tangue * 9.0) * delta
	tangue = clampf(tangue + _v_tangue * delta, -5.0, 5.0)
