class_name Objectif
extends Camera3D
## La caméra, tenue par quelqu'un qui respire : quelques millimètres, très lentement. Quand on
## aménage, elle ne bouge plus.

const AMPLE := Vector2(0.0030, 0.0024)  ## (m)

var _t := randf() * 40.0
var _force := 0.0
var _fixe: Callable  ## dit s'il faut la poser


func _init(fixe := Callable()) -> void:
	_fixe = fixe


func _process(delta: float) -> void:
	_t += delta
	var posee: bool = _fixe.is_valid() and _fixe.call()
	_force = move_toward(_force, 0.0 if posee else 1.0, delta * (4.0 if posee else 0.5))
	h_offset = _force * AMPLE.x * (sin(_t * 0.47) + 0.45 * sin(_t * 0.83 + 1.3)) / 1.45
	v_offset = _force * AMPLE.y * (sin(_t * 0.61 + 0.7) + 0.35 * sin(_t * 1.07)) / 1.35
