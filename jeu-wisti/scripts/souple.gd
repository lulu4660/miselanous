class_name Souple
extends RefCounted
## Ce qui a du poids et suit avec un temps de retard : la queue, le ventre, le corps entier quand il
## freine, retombe ou se fait bousculer.

const PLIE := 1.05  ## la queue ne s'écarte jamais plus de là où il la tient (radians)
const POUSSE := 16.0  ## au-delà, une accélération ne la secoue pas davantage (m/s²)

var ballant := Vector3.ZERO  ## de combien le ventre se balance, dans le repère du corps (m)
var tangue := 0.0  ## le corps plonge quand il freine, se tasse en arrière quand il démarre (degrés)
var tasse := 0.0  ## ses pattes plient sous le choc : de combien il descend (m)
var roule := 0.0  ## bousculé, il penche (degrés)

var _sens := PackedVector3Array()  ## direction de chaque anneau de la queue, dans la pièce
var _elan := PackedVector3Array()
var _base := Vector3.INF  ## où elle s'attache, à l'image d'avant
var _v_base := Vector3.ZERO
var _pousse := Vector3.ZERO  ## l'accélération de cette attache, adoucie
var _v_ballant := Vector3.ZERO
var _v_tangue := 0.0
var _v_tasse := 0.0
var _v_roule := 0.0
var _avant := Vector3.ZERO
var _v_avant := Vector3.ZERO
var _neuf := true


func remet() -> void:
	_neuf = true
	_base = Vector3.INF
	_pousse = Vector3.ZERO
	tasse = 0.0
	roule = 0.0
	_v_tasse = 0.0
	_v_roule = 0.0


## Un choc, dans le repère du corps (m/s) : il retombe (y négatif), on le pousse de côté (x)...
func choc(v: Vector3) -> void:
	_v_tasse += clampf(v.y, -1.6, 0.8)
	_v_roule += clampf(v.x, -1.5, 1.5) * 85.0
	_v_tangue += clampf(v.z, -1.5, 1.5) * 60.0


## Elle n'est pas seulement attachée à lui : elle a son poids. Quand il démarre, freine, retombe ou
## se secoue, elle part dans l'autre sens, et le mouvement court d'anneau en anneau jusqu'au bout.
## v : directions de la queue dans le repère du corps ; mou : 1 debout, moins quand elle est posée ;
## attache : d'où elle part, dans la pièce.
func queue(v: PackedVector3Array, cap: float, mou: float, delta: float, attache: Vector3) -> void:
	var b := Basis(Vector3.UP, cap)
	var inv := b.transposed()
	if _sens.size() != 7:
		_sens.resize(7)
		_elan.resize(7)
	_tire(attache, delta)
	delta = minf(delta, 0.034)
	var suit := Quaternion.IDENTITY
	for i in 7:
		var but := b * v[Corps.QUEUE + i].normalized()
		if _neuf:
			_sens[i] = but
			_elan[i] = Vector3.ZERO
			continue
		var tenu := (suit * but).normalized()
		var bout := i / 6.0
		# plus on va vers le bout, plus elle traîne
		var raide := lerpf(900.0, lerpf(230.0, 46.0, bout), mou)
		var frein := 2.0 * sqrt(raide) * lerpf(1.0, 0.46, mou)
		var poids := -_pousse * mou * lerpf(1.2, 3.6, bout)
		for pas in 2:
			var d := _sens[i]
			var f := (tenu - d) * raide - _elan[i] * frein + poids - d * poids.dot(d)
			_elan[i] += f * delta * 0.5
			_sens[i] = (d + _elan[i] * delta * 0.5).normalized()
		_elan[i] -= _sens[i] * _elan[i].dot(_sens[i])
		var ecart := but.angle_to(_sens[i])
		if ecart > PLIE:
			_sens[i] = but.slerp(_sens[i], PLIE / ecart)
			_elan[i] *= 0.6
		# l'anneau d'après part de là où celui-ci est vraiment
		suit = Quaternion.IDENTITY.slerp(Quaternion(but, _sens[i]), 0.62 * mou)
		v[Corps.QUEUE + i] = inv * _sens[i]
	_neuf = false


func _tire(attache: Vector3, delta: float) -> void:
	delta = clampf(delta, 0.004, 0.034)
	if _neuf or not _base.is_finite() or attache.distance_to(_base) > 0.25:
		_base = attache
		_v_base = Vector3.ZERO
		_pousse = Vector3.ZERO
		return
	var vit := (attache - _base) / delta
	var acc := ((vit - _v_base) / delta).limit_length(POUSSE)
	_base = attache
	_v_base = vit
	_pousse = _pousse.lerp(acc, 1.0 - exp(-delta * 16.0))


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
	# ses pattes rendent le choc comme des ressorts bien amortis
	_v_tasse += (-tasse * 230.0 - _v_tasse * 19.0) * delta
	tasse = clampf(tasse + _v_tasse * delta, -0.045, 0.012)
	_v_roule += (-roule * 120.0 - _v_roule * 11.0) * delta
	roule = clampf(roule + _v_roule * delta, -14.0, 14.0)
