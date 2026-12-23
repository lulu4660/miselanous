class_name Chat
extends Node3D
## Wisti : apparence, humeur et décisions.

signal content(position: Vector3)

const COUCHES_MAX := 4
## Chair de chaque posture (atelier/6b_chair.py) : le ventre s'étale, la cuisse se plie.
const FORMES := ["assis", "couche", "ventre", "etire", "toilette", "patte", "tapi", "frotte"]
const OUVERTE := 8  ## la forme d'après : la mâchoire qui descend
## Sa voix : de tout petits miaulements, et des roucoulements quand il est content.
const MIAOUS := ["miaou1", "miaou2", "miaou3", "miaou4"]
const ROUCOULES := ["rrr1", "rrr2", "rrr3", "rrr4"]
## Postures où il est par terre : il faut d'abord se relever.
const COUCHEES := ["couche", "pain", "rond", "ventre"]
## Vitesses en m/s : un chat flâne, marche, trotte, galope.
const FLANE := 0.42
const MARCHE := 0.62
const TROT := 1.25
const COURSE := 2.3

var modele: Node3D
var squelette: Skeleton3D
var allure: Allure
var lieux := Lieux.new()
var vivant: Vivant
var etat := "assis"
var plaisir := 0.0
var excitation := 0.0
var affection := 0.0
var camera: Camera3D
var plumeau := Vector3.INF  ## position du jouet, INF si rangé
var automatique := true
var etage := Lieux.SOL  ## où il est : sol, fauteuil, buffet
var endroit := ""  ## l'endroit où il est venu exprès
var energie := 0.8

var _pelage: Array[ShaderMaterial] = []
var _oeil: Array[ShaderMaterial] = []
var _jarre: ShaderMaterial
var _meches: Array[MeshInstance3D] = []
var _maille: MeshInstance3D
var _souples: Array[MeshInstance3D] = []  ## peau et poils, qui changent de forme
var _poids: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _duree := 6.0
var _cligne := 2.0
var _roule := 0.0  ## 1 -> 0 pendant qu'il roule sur le dos ou se remet sur ses pattes
var _roule_duree := 1.0
var _fondu := 0.5
var _respire := 0.0
var _pupille := 0.4
var _clair := 1.0  ## lumière de l'endroit où il est, 1 = milieu du tapis
var _plan: Array[Dictionary] = [{fais = "reste", dure = 5.0}]  ## ce qu'il a décidé, étape par étape
var _etape := {}
var _t_etape := 0.0
var _dernier := ""
var _cap_couche := 0.0  ## vers où il était tourné avant de se rouler en boule
var _loin := 0  ## combien de fois de suite il est parti loin de toi
var _caresse := 0.0
var _depuis_caresse := 99.0
var _main := Vector3.ZERO
var _temps_cajole := 0.0
var _regard_libre := Vector3.INF
var _t_regard := 0.0
var _t := 0.0
var _repos_patte := 0.0
var _affut := 0.0  ## depuis combien de temps il guette le plumeau
var _sous_le_nez := 0.0  ## depuis quand le plumeau est à portée de patte (négatif : parti)
var _file := 0.0  ## vitesse du plumeau, en m/s
var _coups := 0  ## coups de patte donnés d'affilée
var _vise := 0.0  ## il a décidé de s'aplatir : il s'arrête, même si le plumeau bouge encore
var _plumeau_avant := Vector3.INF
var _rampe := 0.0  ## 1 : il s'approche ventre à terre
var _son: AudioStreamPlayer
var _voix: AudioStreamPlayer
var _bouche: Gueule
var _ouverte := -1.0  ## la forme de la mâchoire, déjà donnée à la peau
var _t_voix := 14.0  ## avant son prochain miaulement
var _dernier_cri := ""


func _ready() -> void:
	modele = load("res://modeles/wisti.glb").instantiate()
	add_child(modele)
	squelette = modele.find_children("*", "Skeleton3D", true, false)[0]
	allure = Allure.new(squelette)
	allure.hauteur = func(q: Vector3) -> float: return Lieux.hauteur(etage, q)
	allure.pose_net("assis", position, rotation.y)
	vivant = Vivant.new()
	squelette.add_child(vivant)
	_habille()
	_son = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://sons/ronron.wav"):
		_son.stream = load("res://sons/ronron.wav")
		_son.volume_db = -60.0
		add_child(_son)
		_son.play()
	_voix = AudioStreamPlayer.new()
	_voix.volume_db = -7.0
	add_child(_voix)
	_bouche = Gueule.new(squelette)
	squelette.add_child(_bouche)
	_applique()
	# la forme de départ, sur la peau comme sur les poils
	for m in _souples:
		for k in FORMES.size():
			m.set_blend_shape_value(k, _poids[k])


func _habille() -> void:
	var sh: Shader = load("res://shaders/pelage.gdshader")
	var dessin: Texture2D = load("res://textures/pelage.png")
	var salle: Texture2D = load("res://decor/salle.png")
	for i in COUCHES_MAX + 1:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("poils", dessin)
		m.set_shader_parameter("salle", salle)
		_pelage.append(m)
	_jarre = ShaderMaterial.new()
	_jarre.shader = load("res://shaders/poils.gdshader")
	_jarre.set_shader_parameter("meches", load("res://textures/meches.png"))
	_jarre.set_shader_parameter("salle", salle)
	var peau: Texture2D = _prive("peau.png")
	var iris: Texture2D = _prive("iris.png")
	for m in _pelage:
		_photo(m, "peau_photo", peau)
	for mi: MeshInstance3D in squelette.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 0.3
		if mi.name.begins_with("Wisti"):
			_maille = mi
			_souples.append(mi)
			mi.material_override = _pelage[0]
		elif mi.name.begins_with("Poils"):
			mi.material_override = _jarre
			_photo(_jarre, "peau_photo", peau)
			_meches.append(mi)
			_souples.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.name.begins_with("Oeil"):
			var o := ShaderMaterial.new()
			o.shader = load("res://shaders/oeil.gdshader")
			o.set_shader_parameter("tache", 1.0 if mi.name.ends_with("R") else 0.0)
			mi.material_override = o
			_photo(o, "iris_photo", iris)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_oeil.append(o)
		else:
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/moustaches.gdshader")
			mi.material_override = w
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Textures tirées des vraies photos de Wisti : hors du dépôt, et le jeu marche sans elles.
func _prive(nom: String) -> Texture2D:
	var chemin := "res://prive/" + nom
	return load(chemin) if ResourceLoader.exists(chemin) else null


func _photo(m: ShaderMaterial, nom: String, image: Texture2D) -> void:
	if image:
		m.set_shader_parameter(nom, image)
		m.set_shader_parameter("photo", 1.0)


## n couches de duvet sur la peau, et de 1 à 3 paquets de mèches.
func pelage(n: int, paquets: int) -> void:
	for i in _meches.size():
		_meches[i].visible = i < paquets
		for k in FORMES.size():
			_meches[i].set_blend_shape_value(k, _poids[k])
		_meches[i].set_blend_shape_value(OUVERTE, maxf(_ouverte, 0.0))
	# moins de mèches : on les élargit pour couvrir pareil
	_jarre.set_shader_parameter("finesse", [1.6, 1.2, 1.0][paquets - 1])
	for i in _pelage.size():
		var m := _pelage[i]
		m.set_shader_parameter("couche", 0.0 if i == 0 else float(i) / maxi(1, n))
		m.next_pass = _pelage[i + 1] if i < n else null


## Change de posture ; fondu négatif : tout de suite.
func va(nom: String, fondu := -1.0) -> void:
	if fondu <= 0.0:
		allure.pose_net(nom, position, rotation.y)
	elif nom != etat:
		if (etat == "ventre") != (nom == "ventre"):
			_roule = 1.0
			_roule_duree = fondu
		allure.change(nom, fondu)
		if nom == "rond":  # en boule, il montre son visage plutôt que son dos
			_cap_couche = rotation.y
			allure.pivote(rotation.y - 1.2)
		elif etat == "rond" and nom == "couche":
			allure.pivote(_cap_couche)
	_fondu = maxf(fondu, 0.0)
	etat = nom


## Le pose quelque part, sans bouger.
func place(ou: Vector3, cap: float) -> void:
	position = ou
	rotation.y = cap
	allure.pose_net(etat, ou, cap)


func _applique() -> void:
	position = allure.place
	rotation.y = allure.cap


func _process(delta: float) -> void:
	_t += delta
	_depuis_caresse += delta
	if _depuis_caresse > 0.25:
		_caresse = move_toward(_caresse, 0.0, delta * 1.6)
		plaisir = move_toward(plaisir, 0.0, delta * 0.045)
		_temps_cajole = move_toward(_temps_cajole, 0.0, delta * 0.7)
	excitation = move_toward(excitation, 0.0, delta * 0.05)
	_repos_patte -= delta
	_rampe = 0.0
	if automatique:
		_decide(delta)
	allure.affut = move_toward(allure.affut, _rampe, delta * 2.2)
	allure.maj(delta)
	_applique()
	_chair()
	_au_sol(delta)
	_parle(delta)
	_visage(delta)
	var force := _caresse
	for m in _pelage:
		m.set_shader_parameter("main_caresse", Vector4(_main.x, _main.y, _main.z, force))
	_jarre.set_shader_parameter("main_caresse", Vector4(_main.x, _main.y, _main.z, force))
	if _son.stream:
		_son.volume_db = lerpf(
			_son.volume_db, linear_to_db(clampf(plaisir * 1.1, 0.001, 0.9)), 1.0 - exp(-delta * 2.0)
		)


## Quand il roule, son flanc reste posé sur le tapis.
func _au_sol(delta: float) -> void:
	if _roule <= 0.0:
		return
	_roule = maxf(0.0, _roule - delta / _roule_duree)
	var bas := INF
	for nom: String in ["bassin", "dos2", "dos4"]:
		bas = minf(bas, _pres(nom, Vector3(0, -0.048, 0)).y - 0.058)
	bas = minf(bas, _pres("tete", Vector3(0, 0.012, 0.055)).y - 0.055)
	for c: String in ["L", "R"]:
		bas = minf(bas, _os("avantbras." + c).y - 0.016)
		bas = minf(bas, _os("doigts." + c).y - 0.012)
	var part := smoothstep(0.0, 0.3, _roule) * (1.0 - smoothstep(0.7, 1.0, _roule))
	modele.position.y -= (bas - global_position.y) * part + modele.position.y * (1.0 - part)


## La forme de la peau suit la posture : ventre qui s'étale, cuisse qui se plie.
func _chair() -> void:
	for i in FORMES.size():
		var but := snappedf(allure.f[Corps.CHAIR + i], 0.004)
		if _poids[i] != but:
			_poids[i] = but
			for m in _souples:
				if m.visible:
					m.set_blend_shape_value(i, but)
	var g := snappedf(allure.gestes.gueule, 0.01)
	if g != _ouverte:
		_ouverte = g
		for m in _souples:
			m.set_blend_shape_value(OUVERTE, g)
		_pelage[0].set_shader_parameter("gueule", g)
	_bouche.regle(g, allure.gestes.langue, allure.gestes.courbe)


# ---------------------------------------------------------------- voix


## Un petit miaulement, très court ; la bouche s'ouvre avec le son.
func miaule(doux := false) -> void:
	if _voix.playing or etat in ["toilette", "saut", "rond"]:
		return
	var choix: Array = (ROUCOULES if doux else MIAOUS).filter(
		func(n: String) -> bool: return n != _dernier_cri
	)
	_dernier_cri = choix.pick_random()
	_voix.stream = load("res://sons/%s.wav" % _dernier_cri)
	_voix.pitch_scale = randf_range(0.96, 1.07)
	_voix.play()
	# il roucoule la bouche fermée
	if not doux:
		allure.gestes.miaule(_voix.stream.get_length() / _voix.pitch_scale)
	_t_voix = randf_range(28.0, 65.0)


## De temps en temps, assis devant toi, il te réclame quelque chose.
func _parle(delta: float) -> void:
	_t_voix -= delta
	if _t_voix > 0.0 or _joue() or _caresse > 0.1:
		return
	if etat in ["assis", "debout"] and etage == Lieux.SOL and allure.progres >= 1.0:
		miaule(randf() < 0.25)
	else:
		_t_voix = 3.0


# ---------------------------------------------------------------- décisions


func _joue() -> bool:
	return plumeau != Vector3.INF


func occupe() -> bool:
	return not _plan.is_empty() or not _etape.is_empty()


func oublie() -> void:
	_plan.clear()
	_etape = {}


## Il suit son plan, étape par étape ; quand il a fini, il en trouve un autre.
func _decide(delta: float) -> void:
	var bouge := allure.vitesse > 0.1
	energie = clampf(energie + delta * (-0.010 - 0.03 * allure.vitesse if bouge else 0.0), 0.0, 1.0)
	if etat in ["rond", "pain"]:
		energie = minf(1.0, energie + delta * 0.03)
	if _joue() and allure.saut <= 0.0:
		if etage != Lieux.SOL:
			if not occupe():
				_descend()
		else:
			if _etape.get("fais", "") != "saute":
				oublie()
				_chasse(delta)
				return
	elif _caresse > 0.3 and allure.saut <= 0.0 and etage == Lieux.SOL:
		_cajole()
		return
	if _etape.is_empty():
		if _plan.is_empty():
			_choisit()
		_etape = _plan.pop_front()
		_t_etape = 0.0
		_commence()
	_t_etape += delta
	if _poursuit(delta):
		_etape = {}


## Caressé, il reste avec toi, puis il se couche et montre son ventre.
func _cajole() -> void:
	oublie()
	allure.stoppe()
	_duree = 2.5
	if etat in ["marche", "renifle", "gratte", "tapi"]:
		if allure.vitesse < 0.05:
			va("debout", 0.5)
	elif etat == "debout" and _temps_cajole > 2.5:
		va("assis", 1.3)
	elif etat in ["assis", "debout"] and _temps_cajole > 5.0:
		va("couche", 1.3)
		_temps_cajole = 1.5
	elif etat in ["rond", "pain"] and _temps_cajole > 3.0:
		va("couche", 1.2)
	elif etat == "couche" and _temps_cajole > 10.0:
		va("ventre", 1.2)
		_temps_cajole = 4.0
	_plan = [{fais = "reste", dure = randf_range(5.0, 8.0)}]


func _choisit() -> void:
	# de temps en temps, il s'ébroue avant de passer à autre chose
	if etat == "debout" and randf() < 0.12:
		allure.gestes.fait("ebroue", 0.7)
	# il ne quitte pas une position confortable d'un bond
	if etat == "ventre":
		_plan = [_pose("couche", 1.2, randf_range(4, 8))]
		return
	if etat in COUCHEES:
		_plan.append_array(_se_leve())
	var envies := {
		"toi": 2.0 + 2.5 * _loin,
		"fenetre": 1.6,
		"soleil": 1.3,
		"plante": 0.8,
		"feuillage": 0.7,
		"tapis": 0.9,
		"fauteuil": 0.7 + 2.0 * (1.0 - energie),
		"buffet": 1.0 * energie,
		"folie": 1.0 if energie > 0.55 else 0.0,
		"toilette": 1.6 if etage == Lieux.SOL else 0.0,
	}
	envies.erase(_dernier)
	var total := 0.0
	for e: String in envies:
		total += envies[e]
	var tire := randf() * total
	var choix := "toi"
	for e: String in envies:
		tire -= envies[e]
		if tire <= 0.0:
			choix = e
			break
	_loin = 0 if choix in ["toi", "toilette", "soleil", "tapis"] else _loin + 1
	_entreprend(choix, FLANE if randf() < 0.4 else MARCHE)


## Il abandonne ce qu'il faisait et part vers un de ses endroits.
func va_vers(quoi: String, vitesse := MARCHE) -> void:
	oublie()
	if etat in ["rond", "ventre"]:
		_plan.append(_pose("couche", 1.2, 0.3))
	_entreprend(quoi, vitesse)


func _entreprend(quoi: String, vitesse: float) -> void:
	_dernier = quoi
	match quoi:
		"toilette":
			_plan.append(_pose("assis", 1.3, 0.8))
			_plan.append(_pose("toilette", 0.8, randf_range(10, 18)))
			_plan.append(_pose("assis", 0.9, 1.5))
		"folie":  # le petit quart d'heure de folie
			for i in randi_range(3, 5):
				var p := lieux.accessible(
					Vector3(randf_range(-1.5, 0.9), 0, randf_range(-0.9, 1.0))
				)
				_plan.append({fais = "va", vers = p, allure = COURSE if i > 0 else TROT})
			_plan.append(_pose("tapi", 0.35, 0.9))
			_plan.append_array(_vers_toi(MARCHE))
		"toi":
			_plan.append_array(_vers_toi(vitesse))
		_:
			_plan.append_array(_vers(quoi, vitesse))


## Vient s'asseoir devant toi, la queue en l'air.
func _vers_toi(vitesse: float) -> Array[Dictionary]:
	var c := camera.global_position if camera else Vector3(0, 0, 2)
	var d := Vector3(c.x, 0, c.z)
	var devant := lieux.accessible(
		Vector3(0, 0, 0.25).lerp(d, 0.18) + Vector3(randf_range(-0.2, 0.2), 0, 0)
	)
	var suite: Array[Dictionary] = [
		{fais = "va", vers = devant, allure = vitesse, cap = "toi", queue = 1.0},
		_pose("assis", 1.3, randf_range(5, 9)),
	]
	var r := randf()
	if r < 0.35:
		suite.append(_pose("toilette", 0.8, randf_range(9, 15)))
		suite.append(_pose("assis", 0.9, randf_range(2, 4)))
	elif r < 0.75:
		suite.append(_pose("couche", 1.3, randf_range(6, 11)))
		if randf() < 0.3:
			suite.append(_pose("ventre", 1.3, randf_range(5, 8)))
	return suite


## Tout ce qu'il fait en allant quelque part : le trajet, puis ce qui l'intéresse là-bas.
func _vers(lieu: String, vitesse: float) -> Array[Dictionary]:
	var l: Dictionary = Lieux.ENDROITS[lieu]
	var suite: Array[Dictionary] = []
	if l.etage != Lieux.SOL:
		var s: Array = Lieux.SAUTS[l.etage].monte
		suite.append({fais = "va", vers = s[0], allure = vitesse, cap = _cap(s[0], s[1])})
		suite.append({fais = "saute", vers = s[1], etage = l.etage, lieu = lieu})
	else:
		suite.append({fais = "va", vers = l.ou, allure = vitesse, cap = l.cap, lieu = lieu})
	match lieu:
		"fenetre":  # il regarde dehors
			suite.append(_pose("assis", 1.3, randf_range(9, 16)))
			if randf() < 0.4:
				suite.append(_pose("pain", 1.4, randf_range(8, 14)))
		"soleil":  # la sieste au chaud
			suite.append(_pose("couche", 1.4, randf_range(5, 9)))
			suite.append(
				_pose(
					"rond" if energie < 0.5 or randf() < 0.4 else "pain", 1.6, randf_range(12, 22)
				)
			)
		"plante", "feuillage":
			suite.append(_pose("renifle", 0.7, randf_range(2, 3.5)))
			suite.append(_pose("debout", 0.6, randf_range(0.8, 1.6)))
		"tapis":  # il fait ses griffes, puis s'étire
			suite.append(_pose("gratte", 0.8, randf_range(2.6, 4)))
			suite.append(_pose("etire", 0.6, 1.3))
			suite.append(_pose("debout", 0.7, 0.8))
		"fauteuil":  # il se tourne, se couche, puis s'endort en rond
			suite.append({fais = "tourne", cap = l.cap})
			suite.append(_pose("couche", 1.4, randf_range(4, 7)))
			suite.append(_pose("rond", 1.8, randf_range(18, 32)))
		"buffet":  # il surveille son royaume
			suite.append({fais = "va", vers = l.ou, allure = 0.3, cap = l.cap})
			suite.append(_pose("assis", 1.35, randf_range(9, 15)))
			if randf() < 0.35:
				suite.append(_pose("pain", 1.4, randf_range(8, 14)))
	return suite


## Se lever, pour un chat, c'est toute une histoire : se redresser, puis s'étirer.
func _se_leve() -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if etat in ["rond", "ventre"]:
		suite.append(_pose("couche", 1.5, 1.2))
	if randf() < 0.65 and etage == Lieux.SOL:
		suite.append(_pose("etire", 1.1, 1.4))
		suite.append(_pose("debout", 0.8, 0.5))
	else:
		suite.append(_pose("debout", 1.1, 0.5))
	return suite


func _pose(nom: String, fondu: float, dure: float) -> Dictionary:
	return {fais = "pose", nom = nom, fondu = fondu, dure = dure}


static func _cap(de: Vector3, vers: Vector3) -> float:
	return atan2(vers.x - de.x, vers.z - de.z)


func _descend() -> void:
	oublie()
	var s: Array = Lieux.SAUTS[etage].descend
	if etat in ["rond", "ventre"]:
		_plan.append(_pose("couche", 1.0, 0.1))
	_plan.append({fais = "va", vers = s[0], allure = 0.3, cap = _cap(s[0], s[1])})
	_plan.append({fais = "saute", vers = s[1], etage = Lieux.SOL})


## Tu l'appelles : tu as touché le sol ou un meuble.
func appelle(ou: int, point: Vector3) -> void:
	if allure.saut > 0.0 or _joue():
		return
	oublie()
	energie = maxf(energie, 0.6)
	_dernier = ""
	if _t_voix < 45.0 and randf() < 0.6:  # il répond quand on l'appelle
		miaule(randf() < 0.5)
	if ou == etage and ou != Lieux.SOL:
		return
	if etage != Lieux.SOL:
		_descend()
	if ou == Lieux.SOL:
		var p := lieux.accessible(point)
		var vite := TROT if p.distance_to(position) > 1.3 else 0.75
		_plan.append({fais = "va", vers = p, allure = vite, cap = "toi", queue = 1.0})
		_plan.append(_pose("assis", 1.3, randf_range(7, 11)))
	else:
		_plan.append_array(_vers("fauteuil" if ou == Lieux.FAUTEUIL else "buffet", 0.8))


# ---------------------------------------------------------------- actions


func _commence() -> void:
	var nom: String = _etape.get("nom", "")
	if etat in ["rond", "ventre"] and nom not in ["couche", etat] and _etape.fais != "reste":
		_plan.push_front(_etape)
		_etape = _pose("couche", 1.3, 0.2)
	elif nom in ["rond", "ventre"] and etat not in ["couche", nom]:
		_plan.push_front(_etape)
		_etape = _pose("couche", 1.3, 0.6)
	elif _etape.fais == "va" and etage != Lieux.SOL and _etape.vers.y < 0.1:
		# il descend d'abord, si c'est ailleurs
		var suite := _plan.duplicate()
		suite.push_front(_etape)
		_descend()
		_plan.append_array(suite)
		_etape = {fais = "reste", dure = 0.0}
	if _etape.fais == "pose":
		va(_etape.nom, _etape.fondu)


## Continue l'étape en cours ; vrai quand elle est finie.
# gdlint: disable=max-returns
func _poursuit(delta: float) -> bool:
	match _etape.fais:
		"reste":
			return _t_etape > _etape.dure
		"pose":
			return allure.progres >= 1.0 and _t_etape > _etape.fondu + _etape.dure
		"tourne", "va":
			return _chemine(delta)
		"saute":
			if not _etape.has("parti"):
				_etape.parti = true
				_regard_libre = _etape.vers + Vector3(0, 0.1, 0)
				_t_regard = 1.2
				etat = "saut"
				endroit = _etape.get("lieu", "")
				allure.saute(_etape.vers, _cap(position, _etape.vers), _etape.get("vite", false))
				return false
			# en l'air, il change d'étage
			if allure.saut > 0.0:
				if allure.decolle():
					etage = _etape.etage
				return false
			etat = "debout"
			return true
	return true


## Il regarde d'abord où il va, se lève, y va, puis se tourne comme il faut.
func _chemine(_delta: float) -> bool:
	if not _etape.has("parti"):
		if _etape.fais == "va":
			_regard_libre = _etape.vers + Vector3(0, 0.12, 0)
			_t_regard = 0.8
		var presse: float = 0.0 if etat in ["marche", "debout"] else 0.35
		if _t_etape < presse:
			return false
		_etape.parti = true
		endroit = ""
		if etat != "marche":
			va("marche", 1.0 if etat in COUCHEES else (0.65 if etat != "debout" else 0.35))
		var fin := INF
		if _etape.has("cap"):
			fin = (
				_vers_camera(_etape.get("vers", position))
				if _etape.cap is String
				else float(_etape.cap)
			)
		var trajet := PackedVector3Array()
		if _etape.fais == "va":
			trajet = (
				lieux.chemin(position, _etape.vers)
				if etage == Lieux.SOL
				else PackedVector3Array([_etape.vers])
			)
		allure.queue_haute = _etape.get("queue", 0.0)
		allure.suit(trajet, _etape.get("allure", 0.4), fin)
		if _etape.get("allure", 0.0) > 1.6:
			excitation = 1.0
		return false
	if allure.en_route():
		return false
	if _etape.has("lieu"):
		endroit = _etape.lieu
	if not _plan.is_empty() and _plan[0].fais != "va":
		allure.queue_haute = 0.0
	return true


## De face, un peu de trois quarts.
func _vers_camera(de: Vector3) -> float:
	if camera == null:
		return 0.3
	return _cap(de, camera.global_position) + 0.25


# ---------------------------------------------------------------- chasse au plumeau


## Il guette, tapi, puis fonce, bondit, et donne des coups de patte.
func _chasse(delta: float) -> void:
	excitation = maxf(excitation, 0.75)
	allure.queue_haute = 0.0
	if _plumeau_avant.is_finite():
		var saut := plumeau.distance_to(_plumeau_avant) / maxf(delta, 0.001)
		_file = lerpf(_file, saut, 1.0 - exp(-delta * 5.0))
	_plumeau_avant = plumeau
	if etat in COUCHEES:
		if allure.progres >= 1.0:
			va("couche" if etat in ["ventre", "rond"] else "debout", 0.8)
		return
	if etat in ["etire", "gratte", "renifle", "toilette"]:
		va("debout", 0.5)
		return
	if etat == "patte":
		if allure.temps > 1.35:
			va("assis", 0.35)
		return
	var p := lieux.accessible(Vector3(plumeau.x, 0, plumeau.z))
	var v := p - position
	v.y = 0
	var dist := v.length()
	var cap := atan2(v.x, v.z)
	var angle := absf(angle_difference(rotation.y, cap))
	if etat == "tapi":
		_affut += delta
		# prêt depuis assez longtemps, ou la proie lui passe sous le nez : il bondit
		var pret := _affut > 1.1 and dist > 0.40
		if allure.progres >= 1.0 and dist < 0.52:
			pret = true
		if dist < 0.22 or dist > 1.3:
			va("debout", 0.35)
			_repos_patte = 0.3
		elif pret and angle < 0.9:  # au besoin, il se tourne en l'air
			_affut = 0.0
			etat = "saut"
			# il retombe les pattes sur le plumeau
			_etape = {
				fais = "saute",
				vers = position + v * ((dist - 0.24) / dist),
				etage = Lieux.SOL,
				vite = true
			}
			_etape.parti = true
			allure.saute(_etape.vers, cap, true)
		elif angle > 1.3:
			va("marche", 0.3)
			_repos_patte = 0.4
		return
	# assis, il suit d'abord des yeux : il ne se relève pas au premier écart
	var a_portee := dist <= 0.46 and angle <= 0.9
	if etat == "assis":
		a_portee = dist <= 0.60 and angle <= 1.2
	_sous_le_nez = maxf(_sous_le_nez, 0.0) + delta if a_portee else minf(_sous_le_nez, 0.0) - delta
	if not a_portee:
		if etat == "assis" and (_repos_patte > 0.0 or _sous_le_nez > -0.4 or allure.temps < 1.6):
			return
		if etat != "marche":
			va("marche", 0.4)
		# assez près et bien en face : il s'aplatit et vise
		if dist < 1.05 and dist > 0.40 and angle < 0.7 and _repos_patte < 0.0:
			_vise = 0.7
		_vise -= delta
		if _vise > 0.0 and _repos_patte < 0.0:
			_s_aplatit()
			return
		var but := p - v.normalized() * 0.30 if dist > 0.35 else position
		# loin, il fonce ; à portée de bond, il rampe
		var guette := dist > 0.55 and dist < 1.35 and _repos_patte < 0.8
		_rampe = 1.0 if guette else 0.0
		allure.suit(
			lieux.chemin(position, but), 0.42 if guette else (1.9 if dist > 0.9 else 0.8), cap
		)
	else:
		allure.stoppe()
		if etat in ["marche", "debout"]:
			# il ne s'assoit que si le plumeau se calme sous son nez
			if allure.vitesse < 0.05 and _sous_le_nez > 0.5 and _file < 0.45:
				va("assis", 0.6)
				_repos_patte = 0.5
			elif _file >= 0.45 and dist > 0.30 and _repos_patte < 0.0:
				_s_aplatit()
		elif etat == "assis" and allure.progres >= 1.0 and _repos_patte < 0.0:
			# quelques coups de patte, puis il se couche en affût pour bondir
			if _coups >= 2 and dist > 0.30 and randf() < 0.5:
				_s_aplatit()
				return
			_coups += 1
			va("patte", 0.24)
			_repos_patte = randf_range(1.7, 3.0)


func _s_aplatit() -> void:
	allure.stoppe()
	if allure.vitesse < 0.12:
		_affut = randf_range(-0.4, 0.4)  # parfois il hésite, parfois non
		_repos_patte = randf_range(1.8, 4.0)
		_vise = 0.0
		_coups = 0
		va("tapi", 0.35)


# ---------------------------------------------------------------- expression


## La lumière là où il est : vive sur le tapis, plus douce au fond de la pièce et sur les meubles.
func _lumiere() -> float:
	if etage != Lieux.SOL:
		return 0.50 if etage == Lieux.FAUTEUIL else 0.62
	var fond := smoothstep(0.1, -0.9, position.z) * smoothstep(-0.7, 0.4, position.x)
	return 1.0 - 0.32 * fond


func _visage(delta: float) -> void:
	vivant.traine = allure.rotation
	var clair := lerpf(_clair, _lumiere(), 1.0 - exp(-delta * 4.0))
	if absf(clair - _clair) > 0.0005:
		_clair = clair
		for m: ShaderMaterial in _pelage + ([_jarre] as Array[ShaderMaterial]):
			m.set_shader_parameter("clair", clair)
	_t_regard -= delta
	if _t_regard < 0.0:
		_t_regard = randf_range(2.0, 5.5)
		_regard_libre = Vector3.INF
		var devant := global_basis.z
		if endroit == "fenetre":  # un oiseau, une feuille qui bouge dans le jardin
			_regard_libre = Vector3(randf_range(-2.0, 0.2), randf_range(0.15, 1.1), -4.0)
		elif endroit == "buffet" and randf() < 0.7:
			_regard_libre = Vector3(randf_range(-1.5, 1.0), 0.0, randf_range(-0.6, 1.6))
		elif randf() < 0.38:
			_regard_libre = (
				global_position
				+ devant * randf_range(0.6, 1.5)
				+ global_basis.x * randf_range(-1.0, 1.0)
				+ Vector3(0, randf_range(0.05, 0.6), 0)
			)
	var vise := camera.global_position if camera else Vector3(0, 0.3, 2)
	var att := 1.0
	if _joue():
		vise = plumeau
	elif _caresse < 0.2 and _regard_libre != Vector3.INF:
		vise = _regard_libre
	if etat == "saut":
		vise = allure.cible_du_saut() + Vector3(0, 0.05, 0)
		att = 0.55
		if not vise.is_finite():
			vise = global_position + global_basis.z + Vector3(0, 0.25, 0)
	elif etat == "marche" and not _joue():
		# en marchant, il regarde où il va
		vise = allure.regarde_devant()
		att = 0.6
	elif etat in ["toilette", "ventre", "etire", "rond", "renifle", "gratte"]:
		att = 0.0
	elif etat == "patte":
		att = 0.7
	vivant.cible = vivant.cible.lerp(vise, 1.0 - exp(-delta * (14.0 if _joue() else 5.0)))
	vivant.attention = move_toward(vivant.attention, att, delta * 1.6)
	vivant.agitation = lerpf(
		vivant.agitation, clampf(excitation, 0.0, 1.0), 1.0 - exp(-delta * 3.0)
	)
	vivant.ronron = plaisir
	vivant.oreilles_arriere = lerpf(
		vivant.oreilles_arriere, _caresse * 0.45, 1.0 - exp(-delta * 5.0)
	)
	# yeux mi-clos de bonheur
	var ferme := (
		lerpf(0.08, -0.34, smoothstep(0.1, 0.8, excitation))
		+ 0.52 * smoothstep(0.15, 0.8, plaisir) * smoothstep(0.0, 0.5, _caresse + plaisir * 0.6)
	)
	if etat == "rond":
		ferme = 0.96
	elif etat == "pain":
		ferme = maxf(ferme, 0.50 + 0.25 * sin(_t * 0.3))
	elif etat in ["etire", "gratte"]:
		ferme = 0.4
	elif etat == "couche" and _caresse < 0.1:
		ferme = 0.18 + 0.12 * sin(_t * 0.4)
	if _joue():
		ferme = -0.34
	ferme = maxf(ferme, allure.gestes.yeux)
	vivant.couchee = allure.gestes.oreille
	vivant.claque = allure.gestes.ebroue
	vivant.paupieres = lerpf(
		vivant.paupieres, ferme, 1.0 - exp(-delta * (9.0 if allure.gestes.yeux > 0.1 else 3.5))
	)
	_cligne -= delta
	if _cligne < 0.0:
		_cligne = randf_range(2.2, 6.5)
	vivant.clin = smoothstep(0.0, 1.0, maxf(0.0, 1.0 - absf(_cligne - 0.12) / 0.12))
	# pupilles : rondes quand il joue, fines au calme
	var pu := 0.20 + 0.80 * clampf(excitation, 0, 1) + 0.18 * plaisir + 0.03 * sin(_t * 1.7)
	_pupille = lerpf(_pupille, clampf(pu, 0.0, 1.0), 1.0 - exp(-delta * 4.0))
	for o in _oeil:
		var k := int(o.get_shader_parameter("tache"))
		o.set_shader_parameter("pupille", _pupille)
		o.set_shader_parameter("axe", vivant.axes[k])
		o.set_shader_parameter("dessus", vivant.dessus[k])
		o.set_shader_parameter("angle", vivant.angles[k])
		o.set_shader_parameter("ferme", vivant.ferme())
	_respire += (
		delta * lerpf(1.5 if etat == "rond" else 2.1, 4.2, maxf(excitation * 0.6, allure.effort))
	)
	var souffle := sin(_respire) * 0.0016
	var crane := visage() + Vector3(0, 0.005, -0.01)
	var tete := Vector4(crane.x, crane.y, crane.z, 0.056)
	var genoux := (_os("jambe.L") + _os("jambe.R")) * 0.5
	var talons := (_os("meta.L") + _os("meta.R")) * 0.5
	var cuisses := Vector4(
		genoux.x, genoux.y, genoux.z, _poids[0] + _poids[4] + _poids[5] + _poids[7]
	)
	# le pli sous la queue : juste derrière et sous son premier anneau
	var croupe := squelette.global_transform.basis * Vector3(0, -0.018, -0.006)
	var pli := _os("queue1").lerp(_os("queue2"), 0.4) + croupe
	for m: ShaderMaterial in _pelage + ([_jarre] as Array[ShaderMaterial]):
		m.set_shader_parameter("souffle", souffle)
		m.set_shader_parameter("ballant", allure.ballant())
		m.set_shader_parameter("queue_monde", pli)
		m.set_shader_parameter("tete_monde", tete)
		m.set_shader_parameter("creux_haut", cuisses)
		m.set_shader_parameter("creux_bas", talons)


# ---------------------------------------------------------------- caresses


func _os(nom: String) -> Vector3:
	return (
		squelette.global_transform * squelette.get_bone_global_pose(squelette.find_bone(nom)).origin
	)


## Un point accroché à un os, décalé dans le repère de la posture debout.
func _pres(nom: String, ecart: Vector3) -> Vector3:
	var i := squelette.find_bone(nom)
	var pose := squelette.get_bone_global_pose(i)
	var tourne := pose.basis * squelette.get_bone_global_rest(i).basis.inverse()
	return squelette.global_transform * (pose.origin + tourne * ecart)


## Son corps en quelques boules (centre, rayon), pour l'ombre douce au sol.
func boules() -> PackedVector4Array:
	var b := PackedVector4Array()
	for o in [["bassin", 0.088], ["dos2", 0.092], ["cou1", 0.078], ["tete", 0.055]]:
		var p := _pres(o[0], Vector3(0, 0 if o[0] == "tete" else -0.045, 0))
		b.append(Vector4(p.x, p.y, p.z, o[1]))
	var q := _os("queue5")
	b.append(Vector4(q.x, q.y, q.z, 0.022))
	return b


func visage() -> Vector3:
	return _os("tete") + Vector3(0, 0.0, 0.03)


## Cherche où le doigt touche Wisti. Renvoie {} ou {zone, point}.
func touche(origine: Vector3, dir: Vector3) -> Dictionary:
	var it := squelette.find_bone("tete")
	var gt := squelette.global_transform * squelette.get_bone_global_pose(it)
	var br := (
		squelette.global_transform.basis
		* squelette.get_bone_global_pose(it).basis
		* squelette.get_bone_global_rest(it).basis.inverse()
	)
	var crane := gt.origin + br * Vector3(0, 0.012, 0.055)
	var museau := gt.origin + br * Vector3(0, -0.035, 0.125)
	# la colonne passe au ras du dos : le milieu du corps est 5 cm plus bas
	var ventre := _pres("dos2", Vector3(0, -0.048, 0))
	var hanches := _pres("bassin", Vector3(0, -0.048, 0))
	var formes := [
		["tete", crane, crane + br * Vector3(0, 0.03, 0), 0.068],
		["menton", museau, museau + br * Vector3(0, -0.01, -0.05), 0.036],
		["oreille", crane, crane + br * Vector3(0.062, 0.085, -0.02), 0.026],
		["oreille", crane, crane + br * Vector3(-0.062, 0.085, -0.02), 0.026],
		["cou", _os("cou1"), _os("tete"), 0.070],
		[
			"cou",
			_pres("cou1", Vector3(0, -0.075, 0.03)),
			_pres("tete", Vector3(0, -0.02, 0.02)),
			0.062
		],
		["corps", ventre, _pres("cou1", Vector3(0, -0.055, 0)), 0.092],
		["corps", hanches, ventre, 0.094],
		["corps", hanches, _pres("queue1", Vector3(0, -0.03, 0)), 0.070],
		["queue", _os("queue1"), _os("queue4"), 0.026],
		["queue", _os("queue4"), _os("queue7"), 0.024],
	]
	for c in ["L", "R"]:
		formes.append(["corps", _os("epaule." + c), _os("avantbras." + c), 0.045])
		formes.append(["patte", _os("avantbras." + c), _os("doigts." + c), 0.030])
		formes.append(["patte", _os("jambe." + c), _os("meta." + c), 0.040])
		formes.append(["patte", _os("meta." + c), _os("pied." + c), 0.028])
		formes.append(["patte", _os("cuisse." + c), _os("jambe." + c), 0.060])
	var meilleur := {}
	var prof := 1e9
	for f in formes:
		var pts := Geometry3D.get_closest_points_between_segments(
			origine, origine + dir * 6.0, f[1], f[2]
		)
		var ecart: float = pts[0].distance_to(pts[1])
		if ecart < f[3]:
			var t: float = (pts[0] - origine).dot(dir) - sqrt(f[3] * f[3] - ecart * ecart)
			if t < prof:
				prof = t
				meilleur = {zone = f[0], point = origine + dir * t}
	if meilleur and meilleur.zone == "corps" and etat == "ventre":
		meilleur.zone = "ventre"
	return meilleur


func caresse(zone: String, point: Vector3, mouvement: Vector3, delta: float) -> void:
	_main = point
	_depuis_caresse = 0.0
	var vitesse := mouvement.length() / maxf(delta, 0.001)
	_caresse = move_toward(_caresse, 1.0, delta * 5.0)
	if mouvement.length() > 0.0004:
		for m in _pelage:
			m.set_shader_parameter("sens_caresse", mouvement.normalized() * 0.8)
		_jarre.set_shader_parameter("sens_caresse", mouvement.normalized())
	var aime: float = {
		tete = 1.0,
		menton = 1.25,
		oreille = 0.9,
		cou = 1.0,
		corps = 0.8,
		ventre = 0.9,
		queue = 0.15,
		patte = 0.3
	}[zone]
	var rythme := smoothstep(0.01, 0.10, vitesse) * (1.0 - 0.6 * smoothstep(0.9, 2.0, vitesse))
	plaisir = clampf(plaisir + aime * rythme * delta * 0.42, 0.0, 1.0)
	affection = minf(affection + aime * rythme * delta * 0.4, 100.0)
	_temps_cajole += delta * rythme * aime
	excitation = move_toward(excitation, 0.0, delta * 0.2)
	if plaisir > 0.35 and randf() < delta * 1.5 * plaisir:
		content.emit(point)
	# la tête vient appuyer contre la main
	if zone in ["tete", "menton", "oreille", "cou"]:
		var local := squelette.global_transform.affine_inverse().basis * (point - _os("tete"))
		var but := Vector2(
			clampf(local.x * 5.0, -0.35, 0.35),
			0.22 if zone == "menton" else clampf(0.10 + local.y, 0.0, 0.25)
		)
		vivant.pousse = vivant.pousse.lerp(but, 1.0 - exp(-delta * 4.0))


func relache(delta: float) -> void:
	vivant.pousse = vivant.pousse.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.5))
