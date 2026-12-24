class_name Horloge
extends Control
## L'heure qu'il est vraiment : à aiguilles, ou à chiffres.

var partie: Partie
var _t := 0.0
# gardées ici : une image lâchée avant d'être dessinée ne se voit pas
var _ronde := Ui.image_de("horloge_ronde")
var _noire := Ui.image_de("horloge_noire")
var _chiffres: Font = load(Ui.ROND)


func _init(p: Partie, place: Rect2) -> void:
	partie = p
	position = place.position
	size = place.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t -= delta
	if _t < 0.0 and is_visible_in_tree():
		_t = 1.0
		queue_redraw()


func _draw() -> void:
	var h := Time.get_time_dict_from_system()
	var tout := Rect2(Vector2.ZERO, size)
	var c := size * 0.5
	var k := size.x / 200.0
	if not partie.ronde:
		draw_texture_rect(_noire, tout, false, Ui.FOND)
		var mots := "%02d:%02d" % [h.hour, h.minute]
		var t := int(46.0 * k)
		var l := _chiffres.get_string_size(mots, HORIZONTAL_ALIGNMENT_LEFT, -1, t)
		var ou := c + Vector2(-l.x * 0.5, t * 0.36)
		draw_string(_chiffres, ou, mots, HORIZONTAL_ALIGNMENT_LEFT, -1, t, Color("e8b45c"))
		return
	draw_texture_rect(_ronde, tout, false, Ui.FOND)
	_aiguille(c, (h.hour % 12 + h.minute / 60.0) / 12.0, 33.0 * k, 8.0 * k, k)
	_aiguille(c, (h.minute + h.second / 60.0) / 60.0, 50.0 * k, 6.0 * k, k)
	draw_circle(c, 9.0 * k, Color("cc4034"), true, -1.0, true)
	draw_circle(c, 4.2 * k, Color.WHITE, true, -1.0, true)


func _aiguille(c: Vector2, tour: float, long: float, large: float, k: float) -> void:
	var d := Vector2.from_angle(tour * TAU - PI * 0.5)
	var n := d.orthogonal()
	var q := PackedVector2Array(
		[
			c - n * large * 0.32,
			c + d * long * 0.55 - n * large * 0.5,
			c + d * long,
			c + d * long * 0.55 + n * large * 0.5,
			c + n * large * 0.32
		]
	)
	draw_colored_polygon(q, Color.WHITE)
	q.append(q[0])
	draw_polyline(q, Color("5d666c"), 2.0 * k, true)
