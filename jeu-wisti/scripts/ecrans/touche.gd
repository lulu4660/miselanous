class_name Touche
extends TextureButton
## Un bouton qui s'enfonce sous le doigt, avec son petit bruit.

var bruit := "clic"
var _t: Tween


func _init(ou := Rect2(), action := Callable()) -> void:
	position = ou.position
	size = ou.size
	pivot_offset = ou.size * 0.5
	focus_mode = Control.FOCUS_NONE
	button_down.connect(_va.bind(0.92, 0.06))
	button_up.connect(_va.bind(1.0, 0.32))
	pressed.connect(
		func() -> void:
			Bruits.joue(bruit)
			if action.is_valid():
				action.call()
	)


func _va(taille: float, dure: float) -> void:
	if not is_inside_tree():
		return
	if _t:
		_t.kill()
	_t = create_tween()
	var elan := Tween.TRANS_BACK if taille == 1.0 else Tween.TRANS_QUAD
	_t.tween_property(self, "scale", Vector2.ONE * taille, dure).set_trans(elan).set_ease(
		Tween.EASE_OUT
	)
