class_name PetitCoup
extends Node
## Un petit coup de doigt sur la pièce, là où rien de l'interface ne l'a pris : ni un appui qui
## dure, ni une caresse.

signal tombe(p: Vector2)  ## où, sur l'image de la pièce

const BREF := 0.4

var _salon: Node3D
var _depart := Vector2.INF
var _index := -1
var _duree := 0.0


func _init(salon: Node3D) -> void:  # son interface n'est pas encore là
	_salon = salon
	name = "PetitCoup"


func _process(delta: float) -> void:
	_duree += delta


func _unhandled_input(e: InputEvent) -> void:
	if e is not InputEventScreenTouch:
		return
	if e.pressed:
		_index = e.index
		_depart = e.position
		_duree = 0.0
	elif e.index == _index:
		_index = -1
		if _duree < BREF and _depart.distance_to(e.position) < Porter.TENU * 1.5:
			tombe.emit(_salon.ui.vers_piece(e.position))
