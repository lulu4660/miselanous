extends Node
## Note le squelette de Wisti plusieurs fois par seconde ; anatomie.py mesure ensuite sa vraie
## peau : articulations, pattes qui se traversent, sol, appuis, équilibre.
## Arguments : passages k n (d'une posture à l'autre, part k sur n), ou ceux de l'essai AVEC.
## Réglages : RELEVE (fichier à écrire), AVEC (scène d'un autre essai à suivre),
## PAR (images entre deux notes).
## À lancer avec --headless --fixed-fps 60.

## Le temps que le jeu met pour prendre chaque posture.
const DUREES := {
	debout = 0.5,
	assis = 1.3,
	couche = 1.3,
	ventre = 1.2,
	toilette = 0.6,
	patte = 0.24,
	soin = 1.0,
	pain = 1.4,
	rond = 1.6,
	allonge = 1.5,
	etale = 1.5,
	pacha = 1.7,
	mange = 0.7,
	renifle = 0.5,
	gratte = 0.6,
	etire = 0.6,
	campe = 0.7,
	tapi = 0.35,
	joue = 0.3,
	dresse = 0.4,
	marche = 0.45,
}
## Il ne passe pas de n'importe quelle posture à n'importe quelle autre.
const SUITES := {
	debout = "assis couche mange renifle gratte etire campe tapi joue dresse marche",
	assis = "debout couche toilette patte soin tapi marche etire joue",
	couche = "debout assis ventre pain rond marche etire allonge etale pacha",
	ventre = "couche",
	rond = "couche",
	pain = "couche",
	allonge = "couche",
	etale = "couche",
	pacha = "couche",
	toilette = "assis",
	patte = "assis debout",
	soin = "assis",
	mange = "debout marche assis",
	renifle = "debout marche assis joue",
	gratte = "debout",
	etire = "debout assis marche",
	campe = "debout marche assis",
	tapi = "debout marche joue assis",
	joue = "debout assis couche marche tapi",
	dresse = "debout",
	marche = "debout assis couche mange renifle joue tapi campe",
}

var chat: Chat
var _f: FileAccess
var _noms: Array[String] = []
var _par := 6
var _n := 0
var _formes: MeshInstance3D
var _titre := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_par = maxi(1, int(OS.get_environment("PAR")))
	_f = FileAccess.open(OS.get_environment("RELEVE"), FileAccess.WRITE)
	if OS.has_environment("AVEC"):
		add_child(load(OS.get_environment("AVEC")).instantiate())
		return
	seed(int(a[1]) + 5)
	Partie.efface()
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.set_process(false)
	await _passages(salon.chat, int(a[1]), int(a[2]))
	get_tree().quit()


func _passages(c: Chat, part: int, parts: int) -> void:
	c.automatique = false
	var i := 0
	for de: String in SUITES:
		for vers: String in SUITES[de].split(" "):
			i += 1
			if i % parts != part:
				continue
			_titre = "%s > %s" % [de, vers]
			c.position = Vector3(-0.35, 0, 0.35)
			c.allure.pose_net("debout" if de == "marche" else de, c.position, 0.6)
			c.etat = "debout" if de == "marche" else de
			for t in 240:
				if t == 10 and de == "marche":
					c.va("marche", 0.4)
				if t == 80:
					c.va(vers, DUREES[vers])
				if c.etat == "marche":
					var cap := c.allure.cap
					var la := c.allure.place + Vector3(sin(cap), 0, cos(cap)) * 0.8
					c.allure.suit(PackedVector3Array([la]), Chat.MARCHE)
				await get_tree().process_frame


func _process(_delta: float) -> void:
	if chat != null and is_instance_valid(chat):
		return
	for x in get_tree().root.find_children("*", "Node3D", true, false):
		if x is Chat:
			chat = x
			break
	if chat == null or chat.vivant == null:
		chat = null
		return
	_formes = chat.squelette.find_child("Wisti", true, false)
	chat.vivant.modification_processed.connect(_note)


func _nom(quoi: String) -> float:
	if quoi not in _noms:
		_noms.append(quoi)
	return float(_noms.find(quoi))


func _note() -> void:
	_n += 1
	if _n % _par != 0:
		return
	var al := chat.allure
	var s := chat.squelette
	var l := PackedFloat32Array(
		[
			_n / 60.0,
			_nom(chat.etat),
			_nom(al.nom),
			_nom(_titre if _titre != "" else str(chat._etape.get("fais", ""))),
			al.progres,
			al.saut,
			al.vitesse,
			float(chat.porter.actif),
			Lieux.hauteur(chat.etage, chat.position),
		]
	)
	var g := s.global_transform
	l.append_array([g.origin.x, g.origin.y, g.origin.z, chat.global_rotation.y])
	l.append_array(al.corps.tensions)
	l.append_array(al.corps.libres)
	for k in 16:
		l.append(_formes.get_blend_shape_value(k))
	for i in s.get_bone_count():
		var t := s.get_bone_global_pose(i)
		for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			l.append_array([c.x, c.y, c.z])
	_f.store_buffer(l.to_byte_array())


func _exit_tree() -> void:
	if _f == null or chat == null:
		return
	var os: Array[String] = []
	for i in chat.squelette.get_bone_count():
		os.append(chat.squelette.get_bone_name(i))
	var j := FileAccess.open(OS.get_environment("RELEVE") + ".json", FileAccess.WRITE)
	j.store_string(JSON.stringify({noms = _noms, os = os, tete = 37}))
	_f.close()
