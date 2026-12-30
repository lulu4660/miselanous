class_name Chatiere
extends Node3D
## Le battant d'une chatière. Un chat le pousse du nez, il repose sur son dos pendant qu'il passe,
## glisse le long de sa queue, puis il retombe et se balance entre ses deux butées.

const DOS := 0.26  ## la hauteur de son dos, un peu baissé (m)
const NEZ := 0.17
const COUCHE := 1.30  ## couché sur son dos (rad)
const PESE := 46.0  ## comme il retombe (rad/s²)
const FROTTE := 1.5
const AIMANT := 0.05  ## presque droit et presque arrêté, l'aimant le rattrape (rad)

var o: Dictionary
var _battant: Meuble
var _angle := 0.0  ## vers l'autre côté du mur : positif
var _vit := 0.0
var _pousse := 0.0  ## ce qu'un chat lui demande, en ce moment


func _init(cadre: Dictionary, ce: Dictionary) -> void:
	o = {i = ce.battant, c = cadre.get("c", 0), x = 0.0, y = 0.0, z = 0.0}
	position = Vector3(0, ce.bas + ce.gond, -0.045)
	_battant = Meuble.new(o)
	_battant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_battant)
	set_process(false)


func recolore(c: int) -> void:
	o.c = c
	_battant.recolore()


## Un chat est en travers. sens : 1, il passe de l'autre côté ; -1, il arrive. nez, croupe : ce que
## chacun a dépassé du battant (m).
func pousse(sens: float, nez: float, croupe: float) -> void:
	var haut := position.y
	var k := 0.0
	if nez > 0.0:
		k = minf(atan2(nez, haut - NEZ), COUCHE)
	if croupe > 0.10:  # le battant glisse de sa croupe, puis le long de sa queue
		k = lerpf(COUCHE, 1.02, smoothstep(0.10, 0.27, croupe))
		k *= 1.0 - smoothstep(0.44, 0.50, croupe)
	_pousse = k * sens
	if k > 0.02:
		if absf(_angle) < 0.03:
			Bruitages.joue("chatiere", 0.55, randf_range(0.96, 1.06), global_position)
		set_process(true)


func ouverture() -> float:
	return _angle


func _process(delta: float) -> void:
	var tient := absf(_pousse) > 0.02 and _angle * signf(_pousse) <= absf(_pousse) + 0.02
	if tient:
		var avant := _angle
		_angle = lerpf(_angle, _pousse, 1.0 - exp(-delta * 26.0))
		_vit = (_angle - avant) / maxf(delta, 0.001)
	else:
		var avant := _angle
		_vit += (-PESE * sin(_angle) - FROTTE * _vit) * delta
		_angle += _vit * delta
		if avant * _angle < 0.0:  # il retombe dans son cadre, et repart de l'autre côté
			Bruitages.joue("chatiere", clampf(absf(_vit) * 0.09, 0.0, 0.8), randf_range(0.94, 1.08))
			_vit *= 0.66
		if absf(_angle) < AIMANT and absf(_vit) < 0.7 and _pousse == 0.0:
			_angle = 0.0
			_vit = 0.0
			set_process(false)
	_pousse = 0.0
	rotation.x = _angle
