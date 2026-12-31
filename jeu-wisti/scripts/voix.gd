class_name Voix
extends RefCounted
## La voix de chacun. Celle de Wisti est la sienne, d'après ses enregistrements (atelier/voix.py,
## prive/) ; les autres, et lui s'il n'a pas les siens, prennent les voix du jeu.

const MIAOUS := ["miaou1", "miaou2", "miaou3", "miaou4"]
const ROUCOULES := ["rrr1", "rrr2", "rrr3", "rrr4"]
## Chacun son timbre, avec ces voix-là ; les quatre derniers vivent au refuge.
const TIMBRES := {wisti = 1.0, bibou = 0.87, roux = 0.84, ecaille = 1.05, gris = 0.92, tigre = 1.08}
## Quand il souffle, dans la boucle de son ronron : c'est là qu'il ronronne le plus fort (s).
const SOUFFLES := [0.0, 0.88, 2.30, 3.20, 4.60, 5.50, 7.00, 8.00]

static var _prets := {}  ## ceux qu'on a déjà ouverts restent là


## Un de ses cris, prêt à jouer.
static func son(fichier: String) -> AudioStream:
	if not _prets.has(fichier):
		_prets[fichier] = load(fichier)
	return _prets[fichier]


## Tous ses cris d'avance : en ouvrir un en plein jeu ferait sauter une image.
static func prepare(qui: String) -> void:
	for doux: bool in [false, true]:
		for f: String in cris(qui, doux).choix:
			son(f)


## Ses cris : les fichiers, et le timbre qu'il leur donne.
static func cris(qui: String, doux: bool) -> Dictionary:
	var a_lui: Array[String] = []
	for i in range(1, 5):
		var f := "res://prive/%s_%s%d.wav" % ["rrr" if doux else "miaou", qui, i]
		if ResourceLoader.exists(f):
			a_lui.append(f)
	if not a_lui.is_empty():
		return {choix = a_lui, timbre = 1.0}
	var l: Array[String] = []
	for nom: String in ROUCOULES if doux else MIAOUS:
		l.append("res://sons/%s.wav" % nom)
	return {choix = l, timbre = TIMBRES[qui]}


## Son ronron, sans fin.
static func ronron(ou: AudioStreamPlayer, qui: String) -> void:
	prepare(qui)
	var f := "res://prive/ronron_%s.wav" % qui
	var a_lui := ResourceLoader.exists(f)
	var s: AudioStreamWAV = load(f if a_lui else "res://sons/ronron.wav")
	if a_lui:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	ou.stream = s
	ou.volume_db = -60.0
	ou.pitch_scale = 1.0 if a_lui else TIMBRES[qui]
	ou.set_meta("a_lui", a_lui)


## De combien il fait vibrer ta main à cet instant : plus fort quand il souffle.
static func tremble(son: AudioStreamPlayer) -> float:
	if not son.get_meta("a_lui", false):
		return 1.0
	var t := son.get_playback_position()
	for i in range(0, SOUFFLES.size(), 2):
		if t >= SOUFFLES[i] and t < SOUFFLES[i + 1]:
			return 1.35
	return 0.65
