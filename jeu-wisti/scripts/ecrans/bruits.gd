class_name Bruits
extends Node
## Les petits sons de l'interface (atelier/ecrans/sons.py).

static var _ici: Bruits

var _voix: Array[AudioStreamPlayer] = []
var _tour := 0


func _init() -> void:
	_ici = self
	for i in 4:
		var v := AudioStreamPlayer.new()
		v.volume_db = -9.0
		_voix.append(v)
		add_child(v)


static func joue(nom: String, hauteur := 1.0) -> void:
	var ou := "res://sons/ui_%s.wav" % nom
	if not is_instance_valid(_ici) or not _ici.is_inside_tree() or not ResourceLoader.exists(ou):
		return
	var v := _ici._voix[_ici._tour]
	_ici._tour = (_ici._tour + 1) % _ici._voix.size()
	v.stream = load(ou)
	v.pitch_scale = hauteur
	v.play()
