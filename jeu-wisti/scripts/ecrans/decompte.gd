class_name Decompte
extends Control
## Le compte à rebours de minuit, en grand, puis « Bonne année ! ».

const OR := Color("ffe7a6")
const BORD := Color("4a2f55")

var _t: Tween


func _init() -> void:
	name = "Decompte"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func montre(mots: String) -> void:
	_efface()
	var l := _mot(mots, 340, 250.0)
	_surgit(l)
	_t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)


func crie(mots: String) -> void:
	_efface()
	var l := _mot(mots, 132, 800.0)
	_surgit(l)
	_t.tween_interval(5.0)
	_t.tween_property(l, "modulate:a", 0.0, 1.1)


func _efface() -> void:
	if _t:
		_t.kill()
	for c in get_children():
		c.queue_free()


func _mot(mots: String, taille: int, y: float) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font = load(Ui.ROND)
	s.font_size = taille
	s.font_color = OR
	s.outline_size = taille / 7
	s.outline_color = BORD
	s.shadow_size = taille / 5
	s.shadow_color = Color(1.0, 0.72, 0.35, 0.22)
	s.shadow_offset = Vector2.ZERO
	l.label_settings = s
	l.text = mots
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(Ui.LARGE, taille * 1.3)
	l.position = Vector2((get_viewport_rect().size.x - Ui.LARGE) * 0.5, y)
	l.pivot_offset = l.size * 0.5
	add_child(l)
	return l


func _surgit(l: Label) -> void:
	l.scale = Vector2.ONE * 1.7
	l.modulate.a = 0.0
	_t = create_tween()
	_t.tween_property(l, "modulate:a", 1.0, 0.10)
	(
		_t
		. parallel()
		. tween_property(l, "scale", Vector2.ONE, 0.42)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
