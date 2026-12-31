class_name Musique
extends Node
## La musique : une guitare et un piano à la maison, un ukulélé en balade. Elle se fait petite
## quand on est avec lui, s'étouffe quand il dort, et se tait de temps en temps.

const AIRS := {maison = "res://sons/musique_maison.ogg", balade = "res://sons/musique_balade.ogg"}
const TOURS := 2  ## combien de fois elle se joue avant une pause
const PAUSE := Vector2(35.0, 70.0)

var salon: Node3D

var _voix := {}
var _force := {maison = 0.0, balade = 0.0}
var _jouee := 0.0  ## depuis quand cet air dure
var _pause := 1.2  ## elle laisse d'abord la pièce s'ouvrir
var _air := ""
var _clair := 16000.0


func _init(s: Node3D) -> void:
	salon = s
	Bruitages.canaux()
	for nom: String in AIRS:
		var v := AudioStreamPlayer.new()
		v.bus = &"Musique"
		v.volume_db = -80.0
		if ResourceLoader.exists(AIRS[nom]):
			v.stream = load(AIRS[nom])
			v.stream.loop = true
		_voix[nom] = v
		add_child(v)


## Combien on l'entend, selon ce qu'on fait.
func _volume() -> float:
	if not salon.partie.musique or not salon.partie.son or salon.objets.sorti == "musique":
		return 0.0
	if salon.vie.surprises.lune.en_cours:  # on les écoute
		return 0.0
	if salon.promenade:
		return 0.26
	if not salon.ui.avec:
		return 0.34
	var c: Chat = salon.chat
	if c.etat in Chat.DORMEUSES:
		return 0.13
	return lerpf(0.20, 0.09, clampf(c.plaisir * 1.5, 0.0, 1.0))  # on écoute son ronron


func _process(delta: float) -> void:
	var veut := "balade" if salon.promenade else "maison"
	if veut != _air:
		_air = veut
		_jouee = 0.0
		_pause = 0.8
	_pause -= delta
	var fort := _volume() if _pause <= 0.0 else 0.0
	var v: AudioStreamPlayer = _voix[_air]
	if v.playing and v.stream:
		_jouee += delta
		if _jouee > v.stream.get_length() * TOURS - 5.0:  # les dernières mesures s'éloignent
			_jouee = 0.0
			_pause = randf_range(PAUSE.x, PAUSE.y)
	for nom: String in _voix:
		_regle(nom, fort if nom == _air else 0.0, delta)
	var dort: bool = salon.promenade == null and salon.chat.etat in Chat.DORMEUSES
	_clair = lerpf(_clair, 900.0 if dort and salon.ui.avec else 16000.0, 1.0 - exp(-delta * 0.8))
	var canal := AudioServer.get_bus_index(&"Musique")
	(AudioServer.get_bus_effect(canal, 0) as AudioEffectLowPassFilter).cutoff_hz = _clair


func _regle(nom: String, fort: float, delta: float) -> void:
	var v: AudioStreamPlayer = _voix[nom]
	if v.stream == null:
		return
	_force[nom] = move_toward(_force[nom], fort, delta * (0.10 if fort > _force[nom] else 0.085))
	if _force[nom] <= 0.0005:
		if v.playing:
			v.stop()
		return
	v.volume_db = linear_to_db(_force[nom])
	if not v.playing:
		v.play()
