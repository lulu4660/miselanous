class_name Traces
extends Control
## Les traces de ses coussinets sur la vitre, quand il vient toquer : elles s'effacent doucement.

const DURE := 9.0
const TAILLE := 168.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## p : dans l'image de la pièce.
func pose(p: Vector2) -> void:
	var t := Ui.image(
		self, "empreinte", Rect2(p - Vector2.ONE * TAILLE * 0.5, Vector2.ONE * TAILLE)
	)
	t.pivot_offset = Vector2.ONE * TAILLE * 0.5
	t.rotation = randf_range(-0.22, 0.22)
	t.modulate = Color(1, 1, 1, 0.0)
	var a := t.create_tween()
	a.tween_interval(0.10)  # elle se voit quand la patte s'en va
	a.tween_property(t, "modulate:a", 0.50, 0.12)
	a.tween_property(t, "modulate:a", 0.0, DURE).set_ease(Tween.EASE_IN)
	a.tween_callback(t.queue_free)


func efface() -> void:
	for c in get_children():
		c.queue_free()
