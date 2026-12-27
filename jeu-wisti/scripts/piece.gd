class_name Piece
extends Node3D
## Le salon peint à la gouache. La lumière (soleil, ciel, lampes, tous les rebonds) est lancée par
## rayons dans Blender (atelier/piece), pour cinq moments de la journée ; elle passe doucement de
## l'un à l'autre. Ce qui bouge avec Wisti est dans lumieres.gd.

signal lumiere_changee  ## ce que son poil et ses yeux reflètent vient de changer

const POUSSIERE: Array[int] = [0, 20, 40, 60, 90, 90, 90]  ## selon la finesse
const TAPIS := Vector2(1.8, 1.52)
const VEILLE := 20.0  ## on regarde l'heure de temps en temps (s)
const GLISSE := 2.6  ## d'un moment à un autre qu'on vient de choisir (s)
const AILLEURS := Vector3(0, -99, 0)  ## la place d'un chat qui n'est pas là

var eteint := false  ## la nuit, quelqu'un a éteint les lampes
var autour := {}  ## ce que son poil (murs) et ses yeux (tour) reflètent

var _au_sol: Array[ShaderMaterial] = []
var _pattes: Array[ShaderMaterial] = []
var _poussiere: CPUParticles3D
var _grains := 0
var _lumieres: Lumieres
var _peints := {}  ## nom de l'image de lumière -> les matières qui s'en servent
var _vues: Array[ShaderMaterial] = []  ## le jardin, par la porte puis par la fenêtre
var _dalles: Array[ShaderMaterial] = []
var _vives: Array[ShaderMaterial] = []
var _t_heure := 0.0
var _voulu := {}  ## le moment demandé
var _glisse := {}  ## un passage en cours : de, vers, avance
var _calcul := -1  ## le mélange qui se prépare à côté
var _pret := {}  ## ce qu'il a donné
var _attend := {}  ## le moment qu'il prépare
var _toutes_pretes := {}  ## la nuit : lampes allumées, et éteintes
var _taches: Array[Array] = []  ## ce qui se calcule à côté : [moment, tâche, résultat]
var _a_garder: Array[String] = []  ## les images qui arrivent
var _gardees: Array[Texture2D] = []
var _garde: Array[Texture2D] = []  ## les images du moment affiché
var _les_boules := PackedVector4Array()  ## l'ombre des deux chats : cinq boules chacun
var _les_pattes := PackedVector3Array()  ## et leurs pattes : treize points chacun
var _autour_d_eux := PackedVector4Array()


func _ready() -> void:
	var loin := Vector4(AILLEURS.x, AILLEURS.y, AILLEURS.z, 0.0)
	_les_boules.resize(10)
	_les_boules.fill(loin)
	_les_pattes.resize(26)
	_les_pattes.fill(AILLEURS)
	_autour_d_eux = PackedVector4Array([loin, loin])
	_lumieres = Lumieres.new()
	add_child(_lumieres)
	_decor()
	_sol()
	_franges()
	_fait_poussiere()
	_jardin()
	qualite(POUSSIERE.size() - 1)
	_voulu = _l_heure()
	_affiche(_voulu, _melange_ici(_voulu))
	_t_heure = VEILLE


func _exit_tree() -> void:
	if _calcul >= 0:
		WorkerThreadPool.wait_for_task_completion(_calcul)
		_calcul = -1


# ---------------------------------------------------------------- l'heure qu'il est


func _process(delta: float) -> void:
	_t_heure -= delta
	if _t_heure <= 0.0:
		_t_heure = VEILLE
		change_d_heure(_l_heure())
	if not _taches.is_empty() or not _a_garder.is_empty():
		_range_ce_qui_est_pret()
	if not _glisse.is_empty():
		_glisse.avance = minf(_glisse.avance + delta / GLISSE, 1.0)
	if _calcul >= 0:
		if not WorkerThreadPool.is_task_completed(_calcul):
			return
		WorkerThreadPool.wait_for_task_completion(_calcul)
		_calcul = -1
		_affiche(_attend, Melange.textures(_pret))
	var m := _maintenant_voulu()
	if m != _lumieres.maintenant:
		_prepare(m)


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
	if _calcul >= 0:
		WorkerThreadPool.wait_for_task_completion(_calcul)
		_calcul = -1
	_affiche(_voulu, _toutes_pretes.get(_voulu.de, _melange_ici(_voulu)))
	return true


## Il s'approche de l'interrupteur : l'autre lumière se prépare, pour que le clic soit net.
func prepare_le_noir() -> void:
	if _taches.is_empty() and _toutes_pretes.is_empty():
		for e: String in ["nuit", "noire"]:
			var fait := {}
			var calcule := func() -> void:
				fait.images = Melange.images(Melange.lit(e), Melange.lit(e), 0.0)
			_taches.append([e, WorkerThreadPool.add_task(calcule), fait])
			for f in _images_de(e):
				if not ResourceLoader.has_cached(f):
					ResourceLoader.load_threaded_request(f)
				_a_garder.append(f)


## Ce qui est prêt se range, sans jamais faire attendre l'image.
func _range_ce_qui_est_pret() -> void:
	for t: Array in _taches.duplicate():
		if WorkerThreadPool.is_task_completed(t[1]):
			WorkerThreadPool.wait_for_task_completion(t[1])
			_toutes_pretes[t[0]] = Melange.textures(t[2].images)
			_taches.erase(t)
	for f in _a_garder.duplicate():
		var ou := ResourceLoader.load_threaded_get_status(f)
		if ou == ResourceLoader.THREAD_LOAD_LOADED or ResourceLoader.has_cached(f):
			_gardees.append(load(f))
			_a_garder.erase(f)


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
	_affiche(_voulu, _melange_ici(_voulu))


func _maintenant_voulu() -> Dictionary:
	if _glisse.is_empty():
		return _voulu
	if _glisse.avance >= 1.0:
		_glisse = {}
		return _voulu
	var k := snappedf(smoothstep(0.0, 1.0, _glisse.avance), 1.0 / 64.0)
	return {de = _glisse.de, vers = _glisse.vers, k = k}


func _melange_ici(m: Dictionary) -> Dictionary:
	return Melange.textures(Melange.images(Melange.lit(m.de), Melange.lit(m.vers), m.k))


func _prepare(m: Dictionary) -> void:
	var attendu := false
	for e: String in [m.de, m.vers]:
		for f in _images_de(e):
			if ResourceLoader.has_cached(f):
				continue
			if (
				ResourceLoader.load_threaded_get_status(f)
				== ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			):
				ResourceLoader.load_threaded_request(f)
			if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				attendu = true
			else:
				_garde.append(ResourceLoader.load_threaded_get(f))
	if attendu:
		return
	_attend = m
	var a := Melange.lit(m.de)
	var b := Melange.lit(m.vers)
	_calcul = WorkerThreadPool.add_task(func() -> void: _pret = Melange.images(a, b, m.k))


static func _image(nom: String, etat: String) -> String:
	if etat == "or":
		return "res://decor/" + nom
	if etat == "noire" and nom in ["jardin.jpg", "terrasse.jpg"]:
		etat = "nuit"
	return "res://decor/heures/%s_%s.%s" % [nom.get_basename(), etat, nom.get_extension()]


func _images_de(etat: String) -> Array[String]:
	var r: Array[String] = [_image("jardin.jpg", etat), _image("terrasse.jpg", etat)]
	for nom: String in _peints:
		r.append(_image(nom, etat))
	return r


func _affiche(m: Dictionary, t: Dictionary) -> void:
	var avant := _garde
	_garde = []
	var seconde: bool = m.k > 0.0
	for nom: String in _peints:
		_met(_peints[nom], "lumiere", nom, m, seconde)
	_met(_vues, "image", "jardin.jpg", m, seconde)
	_met(_dalles, "image", "terrasse.jpg", m, seconde)
	avant.clear()
	for x in _vues:
		x.set_shader_parameter("eclat", Lumieres.entre(m, "jardin"))
	for x in _dalles:
		x.set_shader_parameter("ombre", Lumieres.entre(m, "ombre"))
		x.set_shader_parameter("plein", Lumieres.entre(m, "plein"))
	for x in _vives:
		x.set_shader_parameter("teintes", t.teintes)
	_pattes[0].set_shader_parameter("reflet", t.reflet)
	autour = t
	_lumieres.eclaire(m, t)
	_poussiere.visible = _grains > 0 and _lumieres.brille()
	if not m.de in Lumieres.NUITS:
		eteint = false
		for tache in _taches:
			WorkerThreadPool.wait_for_task_completion(tache[1])
		_taches.clear()
		_a_garder.clear()
		_toutes_pretes.clear()
		_gardees.clear()
		Melange.garde([m.de, m.vers] as Array[String])
	lumiere_changee.emit()


func _met(
	matieres: Array[ShaderMaterial], place: String, nom: String, m: Dictionary, seconde: bool
) -> void:
	var a: Texture2D = load(_image(nom, m.de))
	var b: Texture2D = load(_image(nom, m.vers)) if seconde else null
	_garde.append(a)
	if b:
		_garde.append(b)
	for x in matieres:
		x.set_shader_parameter(place, a)
		x.set_shader_parameter(place + "2", b)


## Ses griffes sont plantées là : les plis du rideau y convergent. force : 0 à 1.
func tire_le_rideau(ou: Vector3, force: float) -> void:
	_vives[1].set_shader_parameter("tire", Vector4(ou.x, ou.y, ou.z, force))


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
	for m in _au_sol:
		m.set_shader_parameter("boules", _les_boules)
		m.set_shader_parameter("sa_boule", _autour_d_eux)
	for m in _pattes:
		m.set_shader_parameter("pattes", _les_pattes)


func _matiere(ombreur: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % ombreur)
	m.render_priority = Robe.DERNIER if ombreur == "vives" else 0
	for nom: String in textures:
		m.set_shader_parameter(nom, load("res://decor/%s" % textures[nom]))
	return m


## Une matière éclairée par une image de lumière, qui change avec l'heure.
func _peinte(ombreur: String, textures: Dictionary, lumiere: String) -> ShaderMaterial:
	var m := _matiere(ombreur, textures)
	if not _peints.has(lumiere):
		_peints[lumiere] = [] as Array[ShaderMaterial]
	_peints[lumiere].append(m)
	return m


func _pieces(chemin: String) -> Array[Node]:
	var n: Node = load(chemin).instantiate()
	add_child(n)
	return n.find_children("*", "MeshInstance3D", true, false)


func _decor() -> void:
	var murs := _peinte("decor", {"image": "murs.png"}, "murs_lumiere.png")
	murs.set_shader_parameter("metres", Vector2(4.8, 7.8))
	murs.set_shader_parameter("derive", 0.35)
	murs.set_shader_parameter("eclat", Vector3(1.50, 1.62, 1.78))
	var meubles := _peinte("meubles", {"image": "meubles.png"}, "meubles_lumiere.png")
	meubles.set_shader_parameter("derive", 0.28)
	_au_sol.append(meubles)
	var rideaux := _matiere("vives", {})
	rideaux.set_shader_parameter("rideau", true)
	_vives = [_matiere("vives", {"image": "feuilles.png"}), rideaux]
	var m := {
		"Murs": murs,
		"Meubles": meubles,
		"Feuilles": _vives[0],
		"Rideaux": rideaux,
	}
	for f: String in ["murs", "meubles", "vives"]:
		for mi: MeshInstance3D in _pieces("res://decor/%s.glb" % f):
			# découpés en objets (atelier/piece/decoupe.py) : on ne dessine que ce qu'on voit
			mi.material_override = m[mi.name.get_slice("_", 0)]
			mi.extra_cull_margin = 0.15 if f == "vives" else 0.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# version légère, invisible : elle découpe le soleil sur Wisti
	for mi: MeshInstance3D in _pieces("res://decor/ombres.glb"):
		var noir := StandardMaterial3D.new()
		noir.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = noir
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _plan(taille: Vector2, pos: Vector3, m: Material) -> void:
	var plan := PlaneMesh.new()
	plan.size = taille
	_ajoute(plan, pos, m)


func _ajoute(maille: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = maille
	mi.position = pos
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _sol() -> void:
	_pattes = [
		_peinte("sol", {"couleur": "parquet.jpg"}, "sol_lumiere.png"),
		_peinte("tapis", {"couleur": "tapis.png"}, "tapis_lumiere.png")
	]
	_au_sol.append_array(_pattes)
	_plan(Vector2(4.8, 4.6), Vector3(0, 0, 0.3), _pattes[0])
	_plan(TAPIS, Vector3(0, 0.003, -0.02), _pattes[1])


## Les franges du tapis, à gauche et à droite : de petits brins noués, chacun un peu de travers.
func _franges() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 5
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	for cote: float in [-1.0, 1.0]:
		for k in 118:
			var z := (k + 0.5) / 118.0 * TAPIS.y - TAPIS.y / 2.0
			var long := hasard.randf_range(0.034, 0.046)
			var fuite := hasard.randf_range(-0.010, 0.010)
			var teinte := Color(hasard.randf(), 0, 0)
			var base := p.size()
			for j in 4:
				var t := j / 3.0
				var l := 0.0042 * (1.0 - 0.45 * t)
				var x := cote * (TAPIS.x / 2.0 - 0.002 + long * t)
				for s: float in [-l, l]:
					p.append(Vector3(x, 0.0032 - 0.0014 * t, z + fuite * t * t + s))
					uv.append(Vector2(0, t))
					c.append(teinte)
			for j in 3:
				var b := base + j * 2
				i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_COLOR] = c
	t[Mesh.ARRAY_INDEX] = i
	var brins := ArrayMesh.new()
	brins.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	var m := _peinte("franges", {}, "sol_lumiere.png")
	_au_sol.append(m)
	_ajoute(brins, Vector3(0, 0, -0.02), m)


## Les grains de poussière dorés qui flottent dans le soleil.
func _fait_poussiere() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.0056, 0.0056)
	q.material = _matiere("poussiere", {})
	_poussiere = CPUParticles3D.new()
	_poussiere.mesh = q
	_poussiere.lifetime = 14.0
	_poussiere.preprocess = 14.0
	_poussiere.position = Vector3(-0.3, 0.75, -0.1)
	_poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_poussiere.emission_box_extents = Vector3(1.5, 0.7, 1.2)
	_poussiere.gravity = Vector3(0, -0.0008, 0)
	_poussiere.direction = Vector3(1, 0.2, 0.4)
	_poussiere.spread = 180.0
	_poussiere.initial_velocity_min = 0.004
	_poussiere.initial_velocity_max = 0.022
	_poussiere.scale_amount_min = 0.35
	_poussiere.scale_amount_max = 1.0
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poussiere)


func qualite(niveau: int) -> void:
	_lumieres.qualite(niveau)
	_grains = POUSSIERE[clampi(niveau, 0, POUSSIERE.size() - 1)]
	_poussiere.visible = _grains > 0 and _lumieres.brille()  # un grain ne se voit qu'au soleil
	if _grains > 0 and _poussiere.amount != _grains:
		_poussiere.amount = _grains


func _jardin() -> void:
	for i in 2:
		var m := _matiere("jardin", {})
		_vues.append(m)
		m.set_shader_parameter("moitie", float(i))
		var q := QuadMesh.new()
		q.size = Vector2(6.4, 4.2)
		var ou := Vector3(-1.2, 1.5, -4.6) if i == 0 else Vector3(-4.6, 1.5, 1.8)
		_ajoute(q, ou, m).rotation.y = 0.0 if i == 0 else PI / 2.0
	# en bas : la terrasse et l'herbe, jusqu'au pied du tableau
	for i in 2:
		var sol := _matiere("terrasse", {})
		_dalles.append(sol)
		sol.set_shader_parameter("zone", Vector2(1.0, 0.0) if i == 0 else Vector2(0.45, 0.0))
		var plan := PlaneMesh.new()
		plan.size = Vector2(6.6, 2.7) if i == 0 else Vector2(2.3, 6.6)
		_ajoute(plan, Vector3(-1.3, -0.06, -3.36) if i == 0 else Vector3(-3.6, -0.06, 1.28), sol)
