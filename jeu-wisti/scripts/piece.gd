class_name Piece
extends Node3D
## La pièce où l'on est : ses murs et ses meubles (maison/salle.gd), et sa lumière, qui suit l'heure
## qu'il est. Le téléphone la calcule lui-même par rayons (maison/rayons.gd) : on déplace un canapé,
## on repeint un mur, et tout s'éclaire autrement. Ce qui bouge avec les chats est dans lumieres.gd.

signal lumiere_changee  ## ce que son poil et ses yeux reflètent vient de changer

const POUSSIERE: Array[int] = [0, 20, 40, 60, 90, 90, 90]  ## selon la finesse
const VEILLE := 20.0  ## on regarde l'heure de temps en temps (s)
const GLISSE := 2.6  ## d'un moment à un autre qu'on vient de choisir (s)
const AILLEURS := Vector3(0, -99, 0)  ## la place d'un chat qui n'est pas là
const PRES := 1.7  ## l'ombre d'un chat ne va pas plus loin sur les meubles

var eteint := false  ## la nuit, quelqu'un a éteint les lampes
var salle: Salle
var rayons: Rayons

var _poussiere: CPUParticles3D
var _grains := 0
var _lumieres: Lumieres
var _t_heure := 0.0
var _voulu := {}  ## le moment demandé
var _glisse := {}  ## un passage en cours : de, vers, avance
var _images: Array[Texture2D] = []  ## les jardins du moment affiché
var _les_boules := PackedVector4Array()  ## l'ombre des deux chats : cinq boules chacun
var _les_pattes := PackedVector3Array()  ## et leurs pattes : treize points chacun
var _autour_d_eux := PackedVector4Array()
var _pres: Array[Meuble] = []  ## les meubles où leur ombre tombe
var _t_pres := 0


func _init() -> void:
	var loin := Vector4(AILLEURS.x, AILLEURS.y, AILLEURS.z, 0.0)
	_les_boules.resize(10)
	_les_boules.fill(loin)
	_les_pattes.resize(26)
	_les_pattes.fill(AILLEURS)
	_autour_d_eux = PackedVector4Array([loin, loin])


func _ready() -> void:
	rayons = Rayons.new()
	add_child(rayons)
	RenderingServer.global_shader_parameter_set("clarte_ici", rayons.image())
	salle = Salle.new()
	add_child(salle)
	_lumieres = Lumieres.new()
	add_child(_lumieres)
	_fait_poussiere()
	qualite(POUSSIERE.size() - 1)
	_voulu = _l_heure()
	_t_heure = VEILLE


## On entre dans cette pièce-là.
func habite(plan: Dictionary) -> void:
	_pres.clear()
	salle.monte(plan)
	RenderingServer.global_shader_parameter_set("salle_ici", salle.murs_en_nombres())
	RenderingServer.global_shader_parameter_set("plafond_ici", salle.haut)
	_place_la_poussiere()
	_glisse = {}
	_voulu = _l_heure()
	refait_la_lumiere(false)
	amenagee()


## Un meuble, une couleur ou une fenêtre a changé. doux : la lumière y glisse.
func refait_la_lumiere(doux := true) -> void:
	_pres.clear()
	_lumieres.habite(salle)
	rayons.decrit(salle.decrit())
	_affiche(_voulu, doux)


## On a fini de déplacer les meubles : les chats découvrent leur nouvelle pièce.
func amenagee() -> void:
	salle.adosse()
	Lieux.installe(salle)


# ---------------------------------------------------------------- l'heure qu'il est


func _process(delta: float) -> void:
	if salle.plan.is_empty():
		return
	_t_heure -= delta
	if _t_heure <= 0.0:
		_t_heure = VEILLE
		change_d_heure(_l_heure())
	if not _glisse.is_empty():
		_glisse.avance = minf(_glisse.avance + delta / GLISSE, 1.0)
	var m := _maintenant_voulu()
	if m != _lumieres.maintenant:
		_affiche(m, true)


## Le moment qu'il est, ou la nuit noire si les lampes sont éteintes.
func _l_heure() -> Dictionary:
	if eteint and il_fait_nuit():
		return {de = "noire", vers = "noire", k = 0.0}
	return Heure.moment()


## Les lampes sont allumées, et il fait vraiment nuit : on peut les éteindre.
static func il_fait_nuit() -> bool:
	return Heure.etat() == "nuit"


## Clic. Tout ou rien, comme un vrai interrupteur. Faux si ce n'est pas l'heure.
func allume(oui: bool) -> bool:
	if eteint != oui or not il_fait_nuit():
		return false
	eteint = not oui
	_glisse = {}
	_voulu = _l_heure()
	_affiche(_voulu, false)
	return true


## Un autre moment de la journée. S'il est loin de celui qu'on voit, la lumière y glisse.
func change_d_heure(m: Dictionary) -> void:
	if m == _voulu:
		return
	var vu: Dictionary = _glisse if not _glisse.is_empty() else _lumieres.maintenant
	var proche: bool = m.de == _voulu.de and m.vers == _voulu.vers or m.de == _voulu.vers
	_voulu = m
	if not proche:
		var de: String = vu.vers if vu.get("k", 1.0) >= 0.5 else vu.de
		var a: String = m.vers if m.k >= 0.5 else m.de
		_glisse = {de = de, vers = a, avance = 0.0} if de != a else {}


## On vient de choisir une autre lumière : elle y glisse tout de suite.
func regarde_l_heure() -> void:
	eteint = false
	_t_heure = 0.0


## On rentre de promenade : la lumière de la maison, à l'heure qu'il est maintenant.
func reprend() -> void:
	_t_heure = VEILLE
	_glisse = {}
	_voulu = _l_heure()
	_affiche(_voulu, false)


func _maintenant_voulu() -> Dictionary:
	if _glisse.is_empty():
		return _voulu
	if _glisse.avance >= 1.0:
		_glisse = {}
		return _voulu
	var k := snappedf(smoothstep(0.0, 1.0, _glisse.avance), 1.0 / 64.0)
	return {de = _glisse.de, vers = _glisse.vers, k = k}


static func _image(nom: String, etat: String) -> Texture2D:
	if etat == "or":
		return load("res://decor/%s.jpg" % nom)
	return load("res://decor/heures/%s_%s.jpg" % [nom, "nuit" if etat == "noire" else etat])


func _affiche(m: Dictionary, doux: bool) -> void:
	var avant := _images
	_images = []
	_met(salle.jardins, "jardin", m)
	_met(salle.dalles, "terrasse", m)
	avant.clear()
	for x in salle.jardins:
		x.set_shader_parameter("eclat", Lumieres.entre(m, "jardin"))
	for x in salle.dalles:
		x.set_shader_parameter("ombre", Lumieres.entre(m, "ombre"))
		x.set_shader_parameter("plein", Lumieres.entre(m, "plein"))
	rayons.decrit(_lumieres.eclaire(m))
	rayons.relance(doux)
	_poussiere.visible = _grains > 0 and _lumieres.brille()
	if not m.de in Lumieres.NUITS:
		eteint = false
	lumiere_changee.emit()


func _met(matieres: Array[ShaderMaterial], nom: String, m: Dictionary) -> void:
	var a := _image(nom, m.de)
	var b: Texture2D = _image(nom, m.vers) if m.k > 0.0 else null
	_images.append(a)
	if b:
		_images.append(b)
	for x in matieres:
		x.set_shader_parameter("image", a)
		x.set_shader_parameter("image2", b)


## Ses griffes sont plantées là : les plis du rideau y convergent. force : 0 à 1.
func tire_le_rideau(ou: Vector3, force: float) -> void:
	for r in salle.rideaux:
		if force <= 0.0 or ou.distance_to(r.global_position + Vector3(0, ou.y, 0)) < 1.6:
			r.tire(ou, force)


# ---------------------------------------------------------------- les chats


## Des boules (centre monde, rayon) assombrissent le sol autour de lui, et le parquet le reflète.
## lequel : 0 ou 1, la place de ce chat-là dans les ombreurs (DEUX_CHATS).
func eclaire(chat: Chat, lequel := 0) -> void:
	_lumieres.suit(lequel, chat.global_position, chat.visage())
	var boules := chat.boules()
	var pattes := Toucher.pattes(chat)
	for i in boules.size():
		_les_boules[lequel * boules.size() + i] = boules[i]
	for i in pattes.size():
		_les_pattes[lequel * pattes.size() + i] = pattes[i]
	_autour_d_eux[lequel] = Toucher.autour(boules, pattes)
	for m in salle.au_sol:
		m.set_shader_parameter("boules", _les_boules)
		m.set_shader_parameter("sa_boule", _autour_d_eux)
		m.set_shader_parameter("pattes", _les_pattes)
	_t_pres -= 1
	if _t_pres < 0:
		_t_pres = 12
		_cherche_les_meubles_pres()
	for n in _pres:
		n.m.set_shader_parameter("boules", _les_boules)
		n.m.set_shader_parameter("sa_boule", _autour_d_eux)


## Ils ne sont pas dans la pièce : plus d'ombre, plus de reflet.
func sans_personne() -> void:
	_les_boules.fill(Vector4(0, -99, 0, 0.001))
	_les_pattes.fill(Vector3(0, -99, 0))
	_autour_d_eux.fill(Vector4(0, -99, 0, 0.0))
	for m in salle.au_sol:
		m.set_shader_parameter("sa_boule", Salle.PERSONNE)
		m.set_shader_parameter("pattes", _les_pattes)
	for n in _pres:
		n.m.set_shader_parameter("sa_boule", Salle.PERSONNE)
	_pres.clear()


## Leur ombre ne tombe que sur les meubles d'à côté : les autres n'ont pas à le savoir.
func _cherche_les_meubles_pres() -> void:
	var la: Array[Meuble] = []
	for n in salle.meubles:
		for b in _autour_d_eux:
			if (
				Vector2(b.x - n.position.x, b.z - n.position.z).length()
				< PRES + n.ce.taille[0] * 0.5
			):
				la.append(n)
				break
	for n in _pres:
		if not n in la:
			n.m.set_shader_parameter("sa_boule", Salle.PERSONNE)
	_pres = la


## Les grains de poussière dorés qui flottent dans le soleil.
func _fait_poussiere() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.0056, 0.0056)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/poussiere.gdshader")
	q.material = m
	_poussiere = CPUParticles3D.new()
	_poussiere.mesh = q
	_poussiere.lifetime = 14.0
	_poussiere.preprocess = 14.0
	_poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_poussiere.gravity = Vector3(0, -0.0008, 0)
	_poussiere.direction = Vector3(1, 0.2, 0.4)
	_poussiere.spread = 180.0
	_poussiere.initial_velocity_min = 0.004
	_poussiere.initial_velocity_max = 0.022
	_poussiere.scale_amount_min = 0.35
	_poussiere.scale_amount_max = 1.0
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poussiere)


func _place_la_poussiere() -> void:
	var c := salle.bornes.get_center()
	_poussiere.position = Vector3(c.x, 0.75, c.y)
	_poussiere.emission_box_extents = Vector3(
		salle.bornes.size.x * 0.32, 0.7, salle.bornes.size.y * 0.27
	)


func qualite(niveau: int) -> void:
	_lumieres.qualite(niveau)
	rayons.par_image = 2 if niveau >= 3 else 1
	_grains = POUSSIERE[clampi(niveau, 0, POUSSIERE.size() - 1)]
	_poussiere.visible = _grains > 0 and _lumieres.brille()  # un grain ne se voit qu'au soleil
	if _grains > 0 and _poussiere.amount != _grains:
		_poussiere.amount = _grains
