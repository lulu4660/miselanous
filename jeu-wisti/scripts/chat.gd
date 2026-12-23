class_name Chat
extends Node3D
## Wisti : apparence, humeur et décisions.

signal content(position: Vector3)

const COUCHES_MAX := 4
## Du plus léger au plus beau : couches fines sur la peau, puis paquets de mèches en volume.
const VITESSE := 0.297
## Chair de chaque posture (atelier/6b_chair.py) : le ventre s'étale, la cuisse se plie.
const FORMES := ["assis", "couche", "ventre", "etire", "toilette", "patte"]
const BOUCLES := ["debout", "assis", "couche", "marche", "ventre"]

var modele: Node3D
var squelette: Skeleton3D
var anim: AnimationPlayer
var vivant: Vivant
var etat := "assis"
var plaisir := 0.0
var excitation := 0.0
var affection := 0.0
var camera: Camera3D
var plumeau := Vector3.INF  ## position du jouet, INF si rangé
var automatique := true

var _pelage: Array[ShaderMaterial] = []
var _oeil: Array[ShaderMaterial] = []
var _jarre: ShaderMaterial
var _meches: Array[MeshInstance3D] = []
var _maille: MeshInstance3D
var _souples: Array[MeshInstance3D] = []  ## peau et poils, qui changent de forme
var _poids: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _duree := 6.0
var _cligne := 2.0
var _roule := 0.0  ## 1 -> 0 pendant qu'il roule sur le dos ou se remet sur ses pattes
var _roule_duree := 1.0
var _fondu := 0.5
var _respire := 0.0
var _elan := 0.0  ## part de sa vitesse de marche
var _tour := 0.0  ## vitesse à laquelle il tourne sur lui-même
var _pupille := 0.4
var _but := Vector3.INF
var _allure := 1.0
var _ensuite := "assis"
var _caresse := 0.0
var _depuis_caresse := 99.0
var _main := Vector3.ZERO
var _temps_cajole := 0.0
var _regard_libre := Vector3.INF
var _t_regard := 0.0
var _folie := 0
var _t := 0.0
var _repos_patte := 0.0
var _son: AudioStreamPlayer


func _ready() -> void:
	modele = load("res://modeles/wisti.glb").instantiate()
	add_child(modele)
	squelette = modele.find_children("*", "Skeleton3D", true, false)[0]
	anim = modele.find_children("*", "AnimationPlayer", true, false)[0]
	for n in BOUCLES:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.playback_default_blend_time = 0.55
	anim.animation_finished.connect(_fini)
	vivant = Vivant.new()
	squelette.add_child(vivant)
	_habille()
	_son = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://sons/ronron.wav"):
		_son.stream = load("res://sons/ronron.wav")
		_son.volume_db = -60.0
		add_child(_son)
		_son.play()
	anim.play("assis", 0.0)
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
	# moins de mèches : on les élargit pour couvrir pareil
	_jarre.set_shader_parameter("finesse", [1.6, 1.2, 1.0][paquets - 1])
	for i in _pelage.size():
		var m := _pelage[i]
		m.set_shader_parameter("couche", 0.0 if i == 0 else float(i) / maxi(1, n))
		m.next_pass = _pelage[i + 1] if i < n else null


func va(nom: String, fondu := -1.0, allure := 1.0) -> void:
	if (etat == "ventre") != (nom == "ventre") and fondu > 0.0:
		_roule = 1.0
		_roule_duree = fondu
	if fondu > 0.0:
		vivant.change(fondu)
		_fondu = fondu
	etat = nom
	anim.play(nom, fondu, allure)


func _process(delta: float) -> void:
	_t += delta
	_depuis_caresse += delta
	if _depuis_caresse > 0.25:
		_caresse = move_toward(_caresse, 0.0, delta * 1.6)
		plaisir = move_toward(plaisir, 0.0, delta * 0.045)
		_temps_cajole = move_toward(_temps_cajole, 0.0, delta * 0.7)
	excitation = move_toward(excitation, 0.0, delta * 0.05)
	_repos_patte -= delta
	if automatique:
		_decide(delta)
	_marche(delta)
	_chair(delta)
	_au_sol(delta)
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


## Mélange les formes comme l'AnimationPlayer mélange les postures.
func _chair(delta: float) -> void:
	var d := 1.0
	var t := 0.0
	if anim.current_animation != "":
		d = anim.current_animation_length
		t = anim.current_animation_position / d
	var veut := {}
	match etat:
		"assis", "couche", "ventre":
			veut[etat] = 1.0
		"etire":
			veut["etire"] = _cloche(t, 0.32, 0.70)
		"toilette":
			veut["toilette"] = _cloche(t, 0.14, 0.86)
			veut["assis"] = 1.0 - veut["toilette"]
		"patte":
			veut["patte"] = _cloche(t, 0.18, 0.80)
			veut["assis"] = 1.0 - veut["patte"]
	for i in FORMES.size():
		var but: float = veut.get(FORMES[i], 0.0)
		if _poids[i] != but:
			_poids[i] = move_toward(_poids[i], but, delta / maxf(0.35, _fondu))
			for m in _souples:
				if m.visible:
					m.set_blend_shape_value(i, _poids[i])


## Monte jusqu'à a, reste, redescend à partir de b (comme dans atelier/postures.py).
func _cloche(t: float, a: float, b: float) -> float:
	return smoothstep(0.0, a, t) * (1.0 - smoothstep(b, 1.0, t))


# ---------------------------------------------------------------- décisions


func _joue() -> bool:
	return plumeau != Vector3.INF


func _decide(delta: float) -> void:
	_duree -= delta
	if _joue():
		_chasse()
		return
	if _caresse > 0.3:
		_duree = maxf(_duree, 2.5)
		if etat == "marche":
			_but = Vector3.INF
			va("assis", 0.7)
		if etat in ["assis", "debout"] and _temps_cajole > 5.0:
			va("couche", 0.9)
			_temps_cajole = 1.5
			_duree = 12.0
		elif etat == "couche" and _temps_cajole > 10.0:
			va("ventre", 1.0)
			_temps_cajole = 4.0
			_duree = 9.0
		return
	if _duree > 0.0:
		return
	match etat:
		"ventre":
			va("couche", 1.0)
			_duree = randf_range(5, 9)
		"couche":
			va("etire" if randf() < 0.6 else "assis", 0.9)
			_duree = randf_range(5, 9)
		"assis", "debout":
			var r := randf()
			if r < 0.26:
				va("toilette", 0.4)
				_duree = 99.0
			elif r < 0.44:
				va("couche", 0.9)
				_duree = randf_range(8, 15)
			elif r < 0.56:
				va("etire", 0.7)
				_duree = 99.0
			elif r < 0.68:
				_folie = randi_range(2, 4)  # le petit quart d'heure de folie
				excitation = 1.0
				_promene(2.1)
			else:
				_promene(1.0)


func _promene(allure: float) -> void:
	_allure = allure
	_but = Vector3(randf_range(-0.42, 0.42), 0, randf_range(-0.55, 0.30))
	_ensuite = "assis"
	_duree = 99.0


func _chasse() -> void:
	excitation = maxf(excitation, 0.75)
	if etat in ["toilette", "etire", "patte"]:
		return
	var p := Vector3(plumeau.x, 0, plumeau.z)
	var v := p - position
	v.y = 0
	var dist := v.length()
	var angle := absf(angle_difference(rotation.y, atan2(v.x, v.z)))
	if dist > 0.44 or angle > 1.0:
		if etat == "ventre":  # il roule d'abord sur ses pattes
			va("couche", 0.8)
			_repos_patte = 0.8
			return
		if etat == "couche":
			if _repos_patte < 0.0:
				va("assis", 0.6)
			return
		_but = p - v.normalized() * 0.30
		_allure = 1.7
		_ensuite = "assis"
	elif _but == Vector3.INF and _repos_patte < 0.0:
		va("patte", 0.16)
		_repos_patte = randf_range(1.7, 3.2)


func _fini(nom: StringName) -> void:
	if nom == "etire":
		va("debout", 0.5)
	elif nom in ["toilette", "patte"]:
		va("assis", 0.35)
	_duree = randf_range(3, 7)


func _marche(delta: float) -> void:
	vivant.traine = _tour
	if _but == Vector3.INF:
		if _elan > 0.0:
			_elan = 0.0
			anim.speed_scale = 1.0
		if absf(_tour) > 0.0 and not _pivote():
			_tourne_vers(0.0, delta)
		return
	var v := _but - position
	v.y = 0
	if v.length() < 0.05:
		_but = Vector3.INF
		if _folie > 0:
			_folie -= 1
			_promene(2.1)
			return
		# revient s'asseoir face à toi
		va(_ensuite, 0.6)
		_duree = randf_range(4, 9)
		return
	if etat != "marche":
		va("marche", 0.35, _allure)
	var cap := atan2(v.x, v.z)
	var ecart := angle_difference(rotation.y, cap)
	_tourne_vers(clampf(ecart * 3.2, -2.2 * _allure, 2.2 * _allure), delta)
	var va_tout_droit := clampf(cos(ecart), 0.15, 1.0)
	# il ralentit avant d'arriver, et ses pattes ralentissent avec lui
	var veut := va_tout_droit * clampf(v.length() / 0.16, 0.45, 1.0)
	_elan = move_toward(_elan, veut, delta * 2.6)
	anim.speed_scale = clampf(_elan, 0.35, 1.0)
	position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * VITESSE * _allure * _elan * delta


## Tourne sur lui-même sans à-coup.
func _tourne_vers(vitesse: float, delta: float) -> void:
	_tour = move_toward(_tour, vitesse, delta * 7.0)
	rotation.y += _tour * delta


# ---------------------------------------------------------------- expression


func _ecart_vers_toi() -> float:
	var c := camera.global_position - global_position
	return angle_difference(rotation.y, atan2(c.x, c.z) + 0.30)


func _pivote() -> bool:
	return (
		etat in ["assis", "couche"]
		and _but == Vector3.INF
		and camera != null
		and not _joue()
		and absf(_ecart_vers_toi()) > 0.5
	)


func _visage(delta: float) -> void:
	if etat in ["assis", "couche"] and _but == Vector3.INF and camera and not _joue():
		# se tourne doucement vers toi quand il est posé
		var e := _ecart_vers_toi()
		_tourne_vers(clampf(e, -0.45, 0.45) if _pivote() else 0.0, delta)
	_t_regard -= delta
	if _t_regard < 0.0:
		_t_regard = randf_range(2.0, 5.5)
		_regard_libre = Vector3.INF
		if randf() < 0.38:
			_regard_libre = (
				global_position
				+ Vector3(randf_range(-1.2, 1.2), randf_range(0.05, 0.6), randf_range(0.2, 1.5))
			)
	var vise := camera.global_position if camera else Vector3(0, 0.3, 2)
	var att := 1.0
	if _joue():
		vise = plumeau
	elif _caresse < 0.2 and _regard_libre != Vector3.INF:
		vise = _regard_libre
	if etat == "marche" and not _joue():
		att = 0.25
	elif etat in ["toilette", "ventre", "etire"]:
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
	if etat == "toilette":
		ferme = 0.45
	elif etat == "couche" and _caresse < 0.1:
		ferme = 0.18 + 0.12 * sin(_t * 0.4)
	if _joue():
		ferme = -0.34
	vivant.paupieres = lerpf(vivant.paupieres, ferme, 1.0 - exp(-delta * 3.5))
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
	_respire += delta * lerpf(2.1, 3.4, excitation)
	var souffle := sin(_respire) * 0.0016
	var crane := visage() + Vector3(0, 0.005, -0.01)
	var tete := Vector4(crane.x, crane.y, crane.z, 0.056)
	var genoux := (_os("jambe.L") + _os("jambe.R")) * 0.5
	var talons := (_os("meta.L") + _os("meta.R")) * 0.5
	var cuisses := Vector4(genoux.x, genoux.y, genoux.z, _poids[0] + _poids[4] + _poids[5])
	for m: ShaderMaterial in _pelage + ([_jarre] as Array[ShaderMaterial]):
		m.set_shader_parameter("souffle", souffle)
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
