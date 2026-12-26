class_name Bruitages
extends Node
## Ce qu'on entend de lui : ses pas selon le sol, ses réceptions, sa langue, ses croquettes, ses
## griffes, ta main dans son poil, ses jouets. Les sons viennent d'atelier/ecrans/bruitages.py.

const VOIX := 10  ## combien de bruits peuvent se chevaucher
const FILS := ["caresse", "brosse", "roule", "mecanique"]  ## ceux qui durent
## Combien de versions de chaque bruit : jamais deux fois le même à la suite.
const VERSIONS := {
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
}

static var _ici: Bruitages

var salon: Node3D
var chat: Chat

var _voix: Array[AudioStreamPlayer] = []
var _tour := 0
var _sons := {}
var _dernier := {}
var _fils := {}
var _voulu := {}  ## la force que chaque bruit qui dure devrait avoir (0 à 1)
var _en_l_air := [false, false, false, false]
var _volait := false
var _haut := 0.0  ## d'où il saute
var _langue := 0.0
var _gueule := 0.0
var _tire := [0, 0]
var _ficelle := Vector3.ZERO  ## l'élan du plumeau, un instant plus tôt
var _t_grelot := 0.0
var _air: AudioStreamPlayer
var _nuit: AudioStreamPlayer


func _init(s: Node3D) -> void:
	_ici = self
	salon = s
	chat = s.chat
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


## Un bruit bref. force : 0 à 1.
static func joue(nom: String, force := 1.0, hauteur := 1.0) -> void:
	if is_instance_valid(_ici) and _ici.is_inside_tree():
		_ici._joue(nom, force, hauteur)


func _joue(nom: String, force: float, hauteur: float) -> void:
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


## Le sol sous ce point.
func sol(p: Vector3) -> String:
	if salon.promenade:
		return salon.promenade.quartier.sol_pour_ses_pas(p)
	if chat.etage == Lieux.FAUTEUIL:
		return "tapis"
	if chat.etage == Lieux.BUFFET:
		return "bois"
	var bord := Piece.TAPIS * 0.5
	return "tapis" if absf(p.x) < bord.x and absf(p.z + 0.02) < bord.y else "bois"


func _process(delta: float) -> void:
	_pas()
	_bond()
	_bouche()
	_griffes()
	_jouets(delta)
	var dedans := 0.0 if salon.promenade else 1.0
	var nuit := Heure.nuit()
	_monte(_air, dedans * 0.13 * (1.0 - 0.8 * nuit), delta, 1.2)
	_monte(_nuit, dedans * 0.10 * nuit, delta, 1.2)  # les grillons, derrière la vitre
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


## Une patte vient de toucher le sol.
func _pas() -> void:
	var a := chat.allure
	for i in 4:
		var leve: bool = a._etat[i] == Allure.LEVEE
		if _en_l_air[i] and not leve and a.saut <= 0.0 and not a.porte and a._libre[i] < 0.5:
			var fort := lerpf(0.16, 0.62, smoothstep(0.1, 1.5, absf(a.vitesse)))
			fort *= lerpf(1.0, 0.45, a.affut) * (1.0 if i < 2 else 0.72)
			_joue("pas_" + sol(a._sol[i]), fort, 1.0)
		_en_l_air[i] = leve


## Il s'élance, puis tout son poids retombe.
func _bond() -> void:
	var a := chat.allure
	var vole: bool = a.saut > 0.0 and a._saut.etape == 1
	if vole and not _volait:
		_haut = a._saut.de.y + 0.10
		_joue("pas_" + sol(a.place), 0.55, 0.9)
	elif _volait and not vole and a._saut:
		var chute := clampf((_haut - a._saut.vers.y) / 0.6, 0.0, 1.0)
		_joue("tombe_" + _dur(sol(a._saut.vers)), lerpf(0.34, 0.9, chute), 1.0)
	_volait = vole


static func _dur(quoi: String) -> String:
	return "bois" if quoi in ["bois", "pave"] else "tapis"


## Sa langue, ses dents.
func _bouche() -> void:
	var g := chat.allure.gestes
	var a_table := chat.etat == "mange" and chat.allure.progres > 0.9
	if g.langue > 0.45 and _langue <= 0.45:
		if a_table and g.boit:
			_joue("lape", 0.42, 1.0)
		elif not a_table and chat.etat != "ventre":
			_joue("leche", 0.24, 1.0)
	if a_table and not g.boit and g.gueule < 0.13 and _gueule >= 0.13:
		if salon.objets.sorti == "patee":
			_joue("lape", 0.20, 0.72)
		else:
			_joue("croque", randf_range(0.18, 0.44), 1.0)
	_langue = g.langue
	_gueule = g.gueule


## Chaque patte tire à son tour : la laine craque.
func _griffes() -> void:
	if chat.etat != "gratte":
		return
	for k in 2:
		var n := floori(1.05 * chat.allure.temps + 0.5 * k - 0.5)
		if n != _tire[k] and chat.allure.progres > 0.85:
			_joue("griffe", 0.5, 1.0)
		_tire[k] = n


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
				_joue("grelot", 0.10 + 0.20 * fort, 1.0)
				_joue("fouette", 0.35 * fort, 1.0)
			_ficelle = _ficelle.lerp(o._vit, 1.0 - exp(-delta * 7.0))
