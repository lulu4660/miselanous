class_name Objets
extends Node3D
## L'objet qu'on a sorti : le plumeau, la balle, la souris, un bol, la boîte à musique ou la brosse.

signal vide(nom: String)  ## le bol est fini

const JOUETS := ["plumeau", "balle", "souris"]
const PRES := 0.46  ## d'ici, il touche l'objet de la patte
const POSTE := Vector3(0.20, 0, 0.34)  ## où l'on pose les bols
const CAP_REPAS := 0.95  ## il mange de trois quarts : on voit son museau
const SOL := 0.031
const DEVANT := 0.62  ## plus près, un jouet sortirait de l'image
const REPAS := {
	croquettes = {dure = 15.0, ventre = 0.45},
	patee = {dure = 17.0, ventre = 0.75},
	eau = {dure = 11.0, soif = 1.0},
	friandise = {dure = 4.5, ventre = 0.08},
}

var chat: Chat
var partie: Partie
var camera: Camera3D
var sorti := ""
var niveau := 0.0  ## ce qu'il reste dans le bol

var _objet: Node3D
var _dedans: Node3D
var _ombre: MeshInstance3D
var _manivelle: Node3D
var _voix: AudioStreamPlayer
var _pos := Vector3.ZERO
var _vit := Vector3.ZERO
var _but := Vector3.ZERO
var _tenu := false
var _t := 0.0
var _t_coup := 0.0
var _interet := 0.0  ## combien de temps ce jouet l'amuse encore
var _saute := false
var _t_appel := 0.0


func _init(c: Chat, p: Partie, cam: Camera3D) -> void:
	chat = c
	partie = p
	camera = cam


func sort(nom: String) -> void:
	range_tout()
	sorti = nom
	_objet = Node3D.new()
	add_child(_objet)
	_tenu = false
	_vit = Vector3.ZERO
	_interet = 25.0
	match nom:
		"plumeau":
			Plumeau.fait(_objet)
			_pos = Vector3(0.12, 0.9, 0.40)
			_but = Vector3(0.12, 0.34, 0.40)
		"balle":
			Formes.balle(_objet)
			_ombre = Formes.ombre(self, 0.10)
			_pos = Vector3(0.24, 0.55, 0.32)
			_vit = Vector3(-0.22, 0.2, 0.05)
		"souris":
			Formes.souris(_objet)
			_ombre = Formes.ombre(_objet, 0.11)
			_pos = Vector3(0.34, 0, 0.42)
			_but = Vector3(-0.12, 0, 0.33)
		"croquettes", "patee", "eau":
			var couleur := Color("4a97bd") if nom == "eau" else Color("d8432f")
			_dedans = Formes.bol(_objet, couleur, nom)
			_sert(nom)
		"friandise":
			_dedans = Node3D.new()
			_objet.add_child(_dedans)
			Formes.poisson(_dedans)
			_sert(nom)
		"musique":
			_manivelle = Formes.boite_a_musique(_objet)
			_pos = chat.lieux.accessible(Vector3(0.22, 0, 0.25))
			_objet.rotation.y = -0.4
			_joue_la_musique()
	_objet.position = _pos


func range_tout() -> void:
	if sorti == "":
		return
	sorti = ""
	chat.plumeau = Vector3.INF
	for n: Node in [_objet, _ombre, _voix]:
		if is_instance_valid(n):
			n.queue_free()
	_objet = null
	_ombre = null
	_dedans = null
	_manivelle = null
	_voix = null


func _joue_la_musique() -> void:
	_voix = AudioStreamPlayer.new()
	_voix.stream = load("res://sons/boite_a_musique.wav")
	_voix.volume_db = -11.0
	add_child(_voix)
	_voix.play()


# ---------------------------------------------------------------- le doigt


## Le doigt se pose ; vrai si c'est pour l'objet.
func prend(o: Vector3, d: Vector3) -> bool:
	match sorti:
		"plumeau":
			_tenu = true
		"balle":
			var pres := Geometry3D.get_closest_point_to_segment(_pos, o, o + d * 6.0)
			_tenu = pres.distance_to(_pos) < 0.10
		"souris":
			var s := Lieux.touche(o, d)
			_tenu = not s.is_empty() and s.etage == Lieux.SOL and chat.touche(o, d).is_empty()
	if _tenu:
		_interet = 25.0
		suit(o, d)
	return _tenu


func suit(o: Vector3, d: Vector3) -> void:
	if sorti == "souris":
		var s := Lieux.touche(o, d)
		if not s.is_empty() and s.etage == Lieux.SOL:
			_but = chat.lieux.accessible(s.point)
		return
	var devant := camera.global_basis.z
	var plan := Plane(devant, chat.global_position + devant * 0.30)
	var p: Variant = plan.intersects_ray(o, d)
	if p == null:
		return
	var bas := 0.15 if sorti == "plumeau" else SOL
	_but = (p + Vector3(0, 0.05, 0)).clamp(Vector3(-1.5, bas, -1.1), Vector3(0.95, 0.85, 1.1))


## Le doigt se lève : la balle part avec son élan.
func lache() -> void:
	if _tenu and sorti == "balle":
		# elle part aussi vers le fond de la pièce : on la lance devant soi
		var elan := _vit.limit_length(3.2)
		elan -= camera.global_basis.z * maxf(elan.y, 0.0) * 0.8
		_vit = elan * 0.9
	_tenu = false


func tient() -> bool:
	return _tenu


# ---------------------------------------------------------------- la vie des objets


func _process(delta: float) -> void:
	_t += delta
	_t_coup -= delta
	var d := minf(delta, 0.033)
	match sorti:
		"plumeau":
			_bouge_plumeau(d)
		"balle":
			_bouge_balle(d)
		"souris":
			_bouge_souris(d)
		"musique":
			_manivelle.rotation.x += delta * 2.2
		"croquettes", "patee", "eau", "friandise":
			_nourrit(delta)


func _bouge_plumeau(d: float) -> void:
	_vit += ((_but - _pos) * 70.0 - _vit * 9.0) * d
	_pos += _vit * d
	_objet.position = _pos
	_objet.rotation = Vector3(_vit.z * 0.35, _objet.rotation.y + d * 0.8, -_vit.x * 0.35)
	chat.plumeau = _pos - Vector3(0, 0.07, 0)


## Il joue tant que ça l'amuse ; un jouet immobile finit par l'ennuyer.
func _amuse(d: float, file: float) -> void:
	_interet = maxf(_interet - d * (0.35 if file > 0.15 else 1.0), 0.0)
	chat.plumeau = _pos if _interet > 0.0 else Vector3.INF
	# un coup de patte, ou il retombe dessus : le jouet file
	var pres := Vector2(_pos.x, _pos.z).distance_to(Vector2(chat.position.x, chat.position.z))
	var saut := chat.allure.saut > 0.0
	var atterrit := _saute and not saut
	_saute = saut
	var tape := chat.etat == "patte" and chat.allure.temps > 0.35 and chat.allure.temps < 0.6
	if _tenu or _t_coup > 0.0 or pres > PRES or not (tape or atterrit) or _pos.y > 0.25:
		return
	_t_coup = 0.8
	var loin := (_pos - chat.position) * Vector3(1, 0, 1)
	var ou := atan2(loin.x, loin.z) + randf_range(-0.9, 0.9)
	_vit = (
		Vector3(sin(ou), 0, cos(ou)) * randf_range(0.7, 1.5) + Vector3(0, randf_range(0.3, 0.9), 0)
	)
	if sorti == "souris":
		_but = chat.lieux.accessible(_pos + Vector3(_vit.x, 0, _vit.z) * 0.5)
	Bruits.joue("rebond", randf_range(0.9, 1.2))


func _bouge_balle(d: float) -> void:
	if _tenu:
		_vit += ((_but - _pos) * 160.0 - _vit * 20.0) * d
		_pos += _vit * d
	else:
		_vit.y -= 9.0 * d
		_pos += _vit * d
		if _pos.y < SOL:
			_pos.y = SOL
			if _vit.y < -0.5:
				Bruits.joue("rebond", randf_range(0.95, 1.1))
			_vit.y = -_vit.y * 0.58 if _vit.y < -0.35 else 0.0
			_vit.x *= exp(-d * 1.1)
			_vit.z *= exp(-d * 1.1)
		_cogne()
	_pos.y = maxf(_pos.y, SOL)
	_objet.position = _pos
	var v := Vector3(_vit.x, 0, _vit.z)
	if v.length() > 0.01 and not _tenu:
		_objet.global_rotate(Vector3.UP.cross(v).normalized(), v.length() * d / 0.030)
	_ombre.position = Vector3(_pos.x, 0.010, _pos.z)
	_ombre.scale = Vector3.ONE * (1.0 + _pos.y * 2.5)
	(_ombre.material_override as ShaderMaterial).set_shader_parameter(
		"force", 1.0 - smoothstep(0.03, 0.6, _pos.y) * 0.8
	)
	_amuse(d, _vit.length())


## Elle rebondit contre les meubles, les murs, et contre lui.
func _cogne() -> void:
	var p := Vector2(_pos.x, _pos.z)
	var a := Lieux.air(p)
	if a < SOL:
		const E := 0.01
		var n := (
			Vector2(
				Lieux.air(p + Vector2(E, 0)) - Lieux.air(p - Vector2(E, 0)),
				Lieux.air(p + Vector2(0, E)) - Lieux.air(p - Vector2(0, E))
			)
			. normalized()
		)
		p += n * (SOL - a)
		_renvoie(n)
	if p.y > DEVANT:  # elle ne sort pas du champ
		p.y = DEVANT
		_renvoie(Vector2(0, -1))
	var c := p - Vector2(chat.position.x, chat.position.z)
	if c.length() < 0.11 and _pos.y < 0.2 and chat.allure.saut <= 0.0 and chat.etage == Lieux.SOL:
		p += c.normalized() * (0.11 - c.length())
		_renvoie(c.normalized())
	_pos = Vector3(p.x, _pos.y, p.y)


func _renvoie(n: Vector2) -> void:
	var v := Vector2(_vit.x, _vit.z)
	if v.dot(n) < 0.0:
		v = v.bounce(n) * 0.6
		_vit = Vector3(v.x, _vit.y, v.y)


## La souris file vers le doigt en zigzag, puis s'arrête en frémissant.
func _bouge_souris(d: float) -> void:
	var vers := (_but - _pos) * Vector3(1, 0, 1)
	var loin := vers.length()
	var file := minf(loin * 4.0, 0.95) if loin > 0.03 else 0.0
	if file > 0.0:
		var cap := atan2(vers.x, vers.z) + sin(_t * 9.0) * 0.55 * smoothstep(0.1, 0.4, loin)
		_objet.rotation.y = lerp_angle(_objet.rotation.y, cap, 1.0 - exp(-d * 12.0))
		var avant := Vector3(sin(_objet.rotation.y), 0, cos(_objet.rotation.y))
		_vit = avant * file
		_pos += _vit * d
		_pos = _pos if Lieux.libre(_pos) else chat.lieux.accessible(_pos)
	else:
		_vit = Vector3.ZERO
	_pos.y = 0.0
	_objet.position = _pos + Vector3(0, absf(sin(_t * 26.0)) * 0.002 * file, 0)
	_amuse(d, file)
	if _interet > 0.0:
		chat.plumeau = _pos + Vector3(0, 0.03, 0)


# ---------------------------------------------------------------- les repas


func _sert(nom: String) -> void:
	niveau = 1.0
	_pos = POSTE
	_t_appel = 0.6
	if not REPAS[nom].has("soif"):
		partie.ajoute(nom, -1)


## Il vient quand il a faim ou soif ; le bol se vide à mesure, et lui se remplit.
func _nourrit(delta: float) -> void:
	var r: Dictionary = REPAS[sorti]
	var veut := partie.soif < 0.92 if r.has("soif") else partie.ventre < 0.90
	veut = veut or sorti == "friandise"
	_t_appel -= delta
	if niveau <= 0.0:
		return
	if not chat.va_au_bol() and _t_appel < 0.0 and chat.allure.saut <= 0.0:
		_t_appel = 14.0
		chat.va_manger(_pos, CAP_REPAS, sorti, r.dure if veut else 0.0)
	if not chat.mange():
		return
	var part: float = minf(delta / r.dure, niveau)
	niveau -= part
	partie.ventre = minf(partie.ventre + part * r.get("ventre", 0.0), 1.0)
	partie.soif = minf(partie.soif + part * r.get("soif", 0.0), 1.0)
	_montre_niveau()
	if niveau <= 0.0 or (r.has("soif") and partie.soif >= 1.0):
		chat.a_fini()
		if niveau <= 0.02:
			niveau = 0.0
			_montre_niveau()
		partie.repas += 1
		chat.affection = minf(chat.affection + (1.5 if sorti == "friandise" else 0.8), 100.0)
		vide.emit(sorti)


func _montre_niveau() -> void:
	match sorti:
		"eau":
			_dedans.position.y = -0.016 * (1.0 - niveau)
			var l := lerpf(0.90, 1.0, niveau)
			_dedans.scale = Vector3(l, 1, l)
		"patee":
			_dedans.scale = Vector3(1, maxf(niveau, 0.02), 1)
			_dedans.position.y = 0.022 * (1.0 - _dedans.scale.y) - 0.010 * (1.0 - niveau)
		"friandise":
			_dedans.scale = Vector3.ONE * maxf(niveau, 0.001)
		_:
			for i in _dedans.get_child_count():
				(_dedans.get_child(i) as Node3D).visible = i < niveau * _dedans.get_child_count()
