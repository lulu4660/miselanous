class_name Bruitages
extends Node
## Ce qu'on entend de lui : ses pas selon le sol, ses réceptions, sa langue, ses croquettes, ses
## griffes, ta main dans son poil, ses jouets. Les sons viennent d'atelier/ecrans/bruitages.py.

const VOIX := 10  ## combien de bruits peuvent se chevaucher
## ceux qui durent
const FILS := ["caresse", "brosse", "roule", "mecanique", "sable", "tamis", "verse", "halete"]
## Combien de versions de chaque bruit : jamais deux fois le même à la suite.
const VERSIONS := {
	aboie = 3,
	aboie_loin = 3,
	geint = 2,
	truffe = 2,
	ronfle_chien = 2,
	feule = 2,
	chatiere = 3,
	pas_bois = 4,
	pas_tapis = 4,
	pas_herbe = 4,
	pas_pave = 4,
	tombe_bois = 2,
	tombe_tapis = 2,
	croque = 5,
	lape = 4,
	leche = 4,
	griffe = 4,
	couic = 2,
	grelot = 3,
	fouette = 3,
	tape = 3,
	rebond_bois = 2,
	rebond_tapis = 2,
	derape = 3,
	pop = 3,
	gobelet = 3,
	racle = 2,
	carton = 3,
	papier = 3,
	toc = 2,
	motte = 3,
	seau = 3,
	creuse = 4,
	fusee = 3,
	bouquet = 4,
}

static var _ici: Bruitages

var salon: Node3D

var _voix: Array[AudioStreamPlayer] = []
var _tour := 0
var _sons := {}
var _a_preparer: Array[String] = []
var _dernier := {}
var _fils := {}
var _voulu := {}  ## la force que chaque bruit qui dure devrait avoir (0 à 1)
var _eux: Array[SesBruits] = []  ## les pas, la langue et les griffes de chacun
var _ficelle := Vector3.ZERO  ## l'élan du plumeau, un instant plus tôt
var _t_grelot := 0.0
var _air: AudioStreamPlayer
var _nuit: AudioStreamPlayer
var _dehors: AudioStreamPlayer
var _pluie: AudioStreamPlayer  ## sur nous, au jardin et en balade
var _carreau: AudioStreamPlayer  ## et derrière les vitres
var _souffle: AudioStreamPlayer  ## le vent


func _init(s: Node3D) -> void:
	_ici = self
	salon = s
	for c: Chat in s.duo.chats:
		_eux.append(SesBruits.new(c, self))
	process_priority = 50  # après lui
	canaux()
	for i in VOIX:
		var v := AudioStreamPlayer.new()
		v.bus = &"Vie"
		_voix.append(v)
		add_child(v)
	for nom: String in FILS:
		_fils[nom] = _fil("v_" + nom, &"Vie")
		_voulu[nom] = 0.0
	_air = _fil("dedans", &"Air")
	_nuit = _fil("nuit", &"Air")
	_dehors = _fil("dehors", &"Air")
	_pluie = _fil("v_pluie", &"Air")
	_carreau = _fil("v_carreau", &"Air")
	_souffle = _fil("v_vent", &"Air")
	for f in ResourceLoader.list_directory("res://sons"):
		if f.begins_with("v_") or f.begins_with("ui_"):
			_a_preparer.append(f.get_basename())


## Trois canaux : sa vie, l'air de la pièce, et la musique, qui peut s'étouffer.
static func canaux() -> void:
	if AudioServer.get_bus_index(&"Vie") >= 0:
		return
	for nom: StringName in [&"Vie", &"Air", &"Musique"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nom)
		AudioServer.set_bus_send(i, &"Master")
	var sourdine := AudioEffectLowPassFilter.new()
	sourdine.cutoff_hz = 16000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Musique"), sourdine)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	AudioServer.set_bus_volume_db(0, 5.0)  # mesuré : tout sort net sur un petit haut-parleur


func _fil(nom: String, canal: StringName) -> AudioStreamPlayer:
	var v := AudioStreamPlayer.new()
	v.bus = canal
	v.volume_db = -80.0
	v.stream = _son(nom)
	add_child(v)
	return v


func _son(nom: String) -> AudioStream:
	if not _sons.has(nom):
		var ou := "res://sons/%s.wav" % nom
		_sons[nom] = load(ou) if ResourceLoader.exists(ou) else null
	return _sons[nom]


## Un bruit bref. force : 0 à 1. Avec sa place, les chats l'entendent aussi (de : qui l'a fait).
static func joue(
	nom: String, force := 1.0, hauteur := 1.0, ou := Vector3.INF, de: Chat = null
) -> void:
	if ou.is_finite():
		Attention.bruit(ou, force, nom.get_slice("_", 0), de)
	if is_instance_valid(_ici) and _ici.is_inside_tree():
		_ici.bruit(nom, force, hauteur)


## Un bruit qui dure, tant qu'on le redit à chaque image.
static func dure(nom: String, force: float) -> void:
	if is_instance_valid(_ici):
		_ici._voulu[nom] = maxf(_ici._voulu[nom], force)


func bruit(nom: String, force: float, hauteur: float) -> void:
	if force < 0.02:
		return
	var n: int = VERSIONS.get(nom, 0)
	var fichier := "v_" + nom
	if n > 0:
		var i := randi() % n
		if i == _dernier.get(nom, -1):
			i = (i + 1) % n
		_dernier[nom] = i
		fichier += str(i)
	var son := _son(fichier)
	if son == null:
		return
	var v := _voix[_tour]
	_tour = (_tour + 1) % VOIX
	v.stream = son
	v.volume_db = linear_to_db(clampf(force, 0.0, 1.0)) - 4.0
	v.pitch_scale = hauteur * randf_range(0.94, 1.07)
	v.play()


## Ta main ou la brosse glisse dans son poil. vite : mètres par seconde.
func frotte(nom: String, vite: float) -> void:
	_voulu[nom] = maxf(_voulu[nom], smoothstep(0.02, 0.55, vite))


## Le sol sous ce point, pour ce chat.
func sol(p: Vector3, chat: Chat) -> String:
	if salon.promenade:
		return salon.promenade.quartier.sol_pour_ses_pas(p)
	if chat.etage >= Lieux.PREMIER:
		return "tapis" if Lieux.mou(chat.etage) else "bois"
	if Lieux.au_jardin():
		return Jardin.pas(Lieux.chez.salle, p)
	return "tapis" if Relief.sur_un_tapis(p) else "bois"


func _process(delta: float) -> void:
	if not _a_preparer.is_empty():  # un par image, dès le titre : aucun ne se fera attendre
		_son(_a_preparer.pop_back())
	for e in _eux:
		if e.chat == salon.chat or not salon.promenade:
			e.maj()
	_jouets(delta)
	var dedans := 0.0 if salon.promenade else 1.0
	var nuit := Heure.nuit()
	var jardin := dedans if Lieux.au_jardin() else 0.0
	_monte(_air, (dedans - jardin) * 0.13 * (1.0 - 0.8 * nuit), delta, 1.2)
	var pluie := Meteo.nombres().y if Heure.sous_le_ciel() else 0.0
	var ouvert := maxf(jardin, 1.0 - dedans)
	_monte(_pluie, ouvert * pluie * 0.34, delta, 1.2)
	_monte(_carreau, (1.0 - ouvert) * pluie * 0.26, delta, 1.2)
	var ciel := Meteo.ici() if Heure.sous_le_ciel() else {}
	var vent := smoothstep(0.35, 1.0, ciel.get("vent", 0.0))
	_monte(_souffle, vent * lerpf(0.13, 0.42, ouvert), delta, 0.8)
	# sous la pluie et dans la neige, plus un grillon, plus un oiseau ; et l'hiver, pas de grillons
	nuit *= (1.0 - pluie) * smoothstep(4.0, 11.0, ciel.get("degres", 15.0))
	pluie = maxf(pluie, 0.75 * ciel.get("neige", 0.0))
	_monte(_nuit, (dedans * 0.10 + jardin * 0.16) * nuit, delta, 1.2)  # les grillons
	_monte(_dehors, jardin * 0.30 * (1.0 - nuit) * (1.0 - 0.8 * pluie), delta, 1.2)
	for nom: String in FILS:
		_monte(_fils[nom], _voulu[nom] * (0.5 if nom != "mecanique" else 0.32), delta, 11.0)
		_voulu[nom] = move_toward(_voulu[nom], 0.0, delta * 7.0)


## La force glisse vers celle qu'on veut ; à zéro, le bruit s'arrête pour de bon.
func _monte(v: AudioStreamPlayer, force: float, delta: float, vite: float) -> void:
	if v.stream == null:
		return
	var f := db_to_linear(v.volume_db) if v.playing else 0.0
	f = lerpf(f, force, 1.0 - exp(-delta * vite))
	if f < 0.002 and force <= 0.0:
		v.stop()
		return
	v.volume_db = linear_to_db(maxf(f, 0.0001))
	if not v.playing:
		v.play(randf() * v.stream.get_length() * 0.9)


func _jouets(delta: float) -> void:
	var o: Objets = salon.objets
	_t_grelot -= delta
	match o.sorti:
		"balle":
			var file := Vector2(o._vit.x, o._vit.z).length()
			if o.dans == "" and not o._tenu and o._pos.y < Objets.SOL + 0.004:
				_voulu.roule = maxf(_voulu.roule, smoothstep(0.05, 1.3, file))
				_fils.roule.pitch_scale = lerpf(0.75, 1.5, smoothstep(0.1, 1.8, file))
		"souris":
			var file := Vector2(o._vit.x, o._vit.z).length()
			if o.dans == "" and file > 0.06:
				_voulu.mecanique = maxf(_voulu.mecanique, smoothstep(0.05, 0.6, file))
				_fils.mecanique.pitch_scale = lerpf(0.8, 1.35, smoothstep(0.1, 0.9, file))
		"plumeau":
			var secousse := (o._vit - _ficelle).length()
			if _t_grelot < 0.0 and secousse > 0.42 and o._vit.length() > 0.35:
				_t_grelot = randf_range(0.28, 0.5)
				var fort := smoothstep(0.4, 2.6, o._vit.length())
				bruit("grelot", 0.10 + 0.20 * fort, 1.0)
				bruit("fouette", 0.35 * fort, 1.0)
			_ficelle = _ficelle.lerp(o._vit, 1.0 - exp(-delta * 7.0))
