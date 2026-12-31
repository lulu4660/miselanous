extends Node
## Joue une petite scène (caresses puis plumeau) pour la filmer ou en tirer des images.

var salon: Node3D
var chat: Chat
var t := 0.0


func _ready() -> void:
	seed(11)
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false  # sans la scène des retrouvailles
	salon.chat.place(Vector3.ZERO, 0.35)
	chat = salon.chat
	salon.ui._mots.passe_tout()
	salon.ui.avec_wisti()
	salon.regle_qualite(5)
	salon.finesse.plafond = 6


func _envoie(p: Vector2, appui: int) -> void:
	var e: InputEvent
	if appui == 0:
		e = InputEventScreenDrag.new()
	else:
		e = InputEventScreenTouch.new()
		e.pressed = appui > 0
	e.index = 0
	e.position = p
	get_viewport().push_input(e, true)


func _process(d: float) -> void:
	t += d
	salon.finesse.recommence()
	if t < 1.6:
		pass
	elif t < 7.0:
		var tete := chat._os("tete") + Vector3(0, 0.055, 0.03)
		var p: Vector2 = salon.ui.depuis_piece(salon.camera.unproject_position(tete))
		p += Vector2(sin(t * 7.0) * 60.0, 0)
		_envoie(p, 1 if salon._mode == "" else 0)
		salon._recul_voulu = 1.05
	elif t < 8.5:
		if salon._mode != "":
			_envoie(Vector2.ZERO, -1)
		salon._recul_voulu = 1.75
	else:
		if salon.objets.sorti != "plumeau":
			salon.sort_objet("plumeau")
		var c: Vector2 = salon.ui.cadre.position + salon.ui.cadre.size * 0.5
		_envoie(
			c + Vector2(sin(t * 2.6) * 210.0, cos(t * 3.7) * 70.0), 1 if salon._mode == "" else 0
		)
