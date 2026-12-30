class_name Objets
extends Node3D
## L'objet qu'on a sorti : le plumeau, la balle, la souris, un bol, la boîte à musique ou la brosse.

signal vide(nom: String)  ## le bol est fini
signal bulle_eclatee(par_lui: bool)

const JOUETS := ["plumeau", "balle", "souris", "reflet", "bulles"]
const POSTE := Vector3(0.20, 0, 0.19)  ## où l'on pose les bols, à côté du milieu de la pièce
const CAP_REPAS := 0.95  ## il mange de trois quarts : on voit son museau
const BALLE := 0.026  ## son rayon : une balle souple, qu'il peut porter dans sa gueule
const SOL := BALLE + 0.001
const DEVANT := 0.62  ## plus près, un jouet sortirait de l'image
const PRES_DE_TOI := 1.65  ## la souris qu'on mène au doigt reste à cette distance du mur de devant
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
var dans := ""  ## le jouet : libre, ou tenu par lui (« pattes », « gueule »)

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
var _t_regain := 0.0  ## quand il s'en est lassé : l'envie lui revient plus tard
var _pattes_avant := {}  ## où étaient les pattes de chacun à l'image d'avant
var _t_appel := 0.0
var _reflet: Reflet
var _brins: MultiMesh  ## l'herbe à chat
var _bulles: Bulles
var _colle := 0.0  ## 0 -> 1 : le jouet rejoint sa gueule en douceur


func _init(c: Chat, p: Partie, cam: Camera3D) -> void:
	chat = c
	partie = p
	camera = cam
	for lui: Chat in [c, c.compagnon]:
		if lui:
			lui.jeu.objets = self
			lui.vivant.modification_processed.connect(_suit_sa_gueule.bind(lui))


## On s'occupe de l'autre : le jouet sorti passe à lui. Un bol reste à celui qu'on a servi.
func lie(c: Chat) -> void:
	if c == chat or REPAS.has(sorti) or sorti == "herbe":
		return
	if dans != "":
		lache_prise(Vector3.ZERO)
	if chat.jeu.fait != "":
		chat.jeu.arrete()
	if sorti != "":
		chat.plumeau = Vector3.INF
	chat = c
	_tenu = false
	_interet = maxf(_interet, 12.0)
	_pattes_avant.clear()


func sort(nom: String) -> void:
	range_tout()
	sorti = nom
	_objet = Node3D.new()
	add_child(_objet)
	_tenu = false
	dans = ""
	_vit = Vector3.ZERO
	_interet = 40.0
	_pattes_avant.clear()
	match nom:
		"plumeau":
			Plumeau.fait(_objet)
			_pos = Lieux.autour(Vector3(0.12, 0.9, 0.25))
			_but = Lieux.autour(Vector3(0.12, 0.34, 0.25))
		"balle":
			Formes.balle(_objet)
			_ombre = Formes.ombre(self, 0.10)
			_pos = Lieux.autour(Vector3(0.24, 0.55, 0.17))
			_vit = Vector3(-0.22, 0.2, 0.05)
		"souris":
			Formes.souris(_objet)
			_ombre = Formes.ombre(_objet, 0.11)
			_pos = chat.lieux.accessible(Lieux.autour(Vector3(0.34, 0, 0.27)))
			_but = chat.lieux.accessible(Lieux.autour(Vector3(-0.12, 0, 0.18)))
		"reflet":
			_reflet = Reflet.new()
			_objet.add_child(_reflet)
		"bulles":
			_bulles = Bulles.new()
			_objet.add_child(_bulles)
			_bulles.eclate.connect(
				func(par_lui: bool, _ou: Vector3) -> void: bulle_eclatee.emit(par_lui)
			)
		"croquettes", "patee", "eau":
			var couleur := Color("4a97bd") if nom == "eau" else Color("d8432f")
			_dedans = Formes.bol(_objet, couleur, nom)
			_objet.scale = Vector3.ONE * chat.taille  # un petit bol pour un petit chat
			_sert(nom)
		"friandise":
			_dedans = Node3D.new()
			_objet.add_child(_dedans)
			Formes.poisson(_dedans)
			_sert(nom)
		"herbe":
			_brins = Formes.herbe(_objet).multimesh
			_pos = _le_poste()
			niveau = 1.0
			_t_appel = 0.6
			partie.ajoute(nom, -1)
		"musique":
			_manivelle = Formes.boite_a_musique(_objet)
			_pos = chat.lieux.accessible(Lieux.autour(Vector3(0.22, 0, 0.10)))
			_objet.rotation.y = -0.4
			_joue_la_musique()
	if _reflet == null and _bulles == null:
		_objet.position = _pos


func range_tout() -> void:
	if sorti == "":
		return
	sorti = ""
	dans = ""
	chat.plumeau = Vector3.INF
	for n: Node in [_objet, _ombre, _voix]:
		if is_instance_valid(n):
			n.queue_free()
	_objet = null
	_reflet = null
	_brins = null
	_bulles = null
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


## La balle ou la souris est juste là, sous le doigt : c'est elle qu'on veut, pas le chat derrière.
func sous_le_doigt(o: Vector3, d: Vector3) -> bool:
	if not sorti in ["balle", "souris"] or dans != "":
		return false
	return Geometry3D.get_closest_point_to_segment(_pos, o, o + d * 6.0).distance_to(_pos) < 0.10


## Le doigt se pose ; vrai si c'est pour l'objet.
func prend(o: Vector3, d: Vector3) -> bool:
	match sorti:
		"plumeau", "reflet":
			_tenu = true
		"bulles":  # on souffle à côté de lui ; sur lui, c'est une caresse
			_tenu = chat.touche(o, d).is_empty()
		"balle":
			var pres := Geometry3D.get_closest_point_to_segment(_pos, o, o + d * 6.0)
			_tenu = pres.distance_to(_pos) < 0.10
		"souris":
			var s := Lieux.touche(o, d)
			_tenu = not s.is_empty() and s.etage == Lieux.SOL and chat.touche(o, d).is_empty()
	if _tenu:
		_interet = 40.0
		if dans == "gueule" or (dans != "" and sorti != "plumeau"):
			dans = ""  # tu le lui reprends
		suit(o, d)
	return _tenu


func suit(o: Vector3, d: Vector3) -> void:
	if sorti == "reflet":
		_reflet.vise(o, d)
		return
	if sorti == "souris":
		var s := Lieux.touche(o, d)
		if not s.is_empty() and s.etage == Lieux.SOL:
			var la: Vector3 = s.point  # sans venir se cacher sous la caméra
			_but = chat.lieux.accessible(
				Vector3(la.x, 0, minf(la.z, Lieux.bornes().end.y - PRES_DE_TOI))
			)
		return
	var devant := camera.global_basis.z
	var plan := Plane(devant, chat.global_position + devant * 0.30)
	var p: Variant = plan.intersects_ray(o, d)
	if p == null:
		return
	var bas := 0.15 if sorti == "plumeau" else SOL
	var r := Lieux.bornes()
	var coin := Vector3(r.position.x + 0.7, bas, r.position.y + 0.7)
	_but = (p + Vector3(0, 0.05, 0)).clamp(coin, Vector3(r.end.x - 0.7, 0.85, r.end.y - 1.5))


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


# ---------------------------------------------------------------- entre ses pattes


## Le milieu du jouet, là où il veut l'attraper.
func milieu() -> Vector3:
	match sorti:
		"plumeau":
			return _pos - Vector3(0, 0.07, 0)
		"souris":
			return _pos + Vector3(0, 0.020, 0)
		"reflet":
			return _reflet.ou + _reflet.dessus * 0.012
		"bulles":
			var ici := _bulles.ou()
			if ici.is_finite():
				_pos = ici  # quand elle éclate, il regarde encore là où elle était
	return _pos


func rayon() -> float:
	if sorti == "bulles":
		return _bulles.rayon()
	return {balle = BALLE, souris = 0.019}.get(sorti, 0.008)


## Posé par terre, de combien le bas du jouet dépasse son rayon : les plumes traînent.
func dessous() -> float:
	return 0.026 if sorti == "plumeau" else 0.001


## Il met le milieu du jouet là.
func va_en(p: Vector3) -> void:
	var ecart := _pos - milieu()
	p.y = maxf(p.y, rayon() + dessous())
	_vit = (p + ecart - _pos) / maxf(get_process_delta_time(), 0.004)
	_pos = p + ecart


func saisit(comment: String) -> void:
	if insaisissable():
		if _bulles:
			_bulles.attrape()
		return
	if dans == "":
		Bruitages.joue("tape", 0.45, 0.9)
		if sorti == "souris":
			Bruitages.joue("couic", 0.35, 0.9)
	dans = comment
	_colle = 0.0
	if sorti != "plumeau":
		_tenu = false


func lache_prise(elan: Vector3) -> void:
	dans = ""
	_t_coup = 0.25
	_vit = elan
	if sorti == "souris":
		_but = chat.lieux.accessible(_pos + Vector3(elan.x, 0, elan.z) * 0.5)


## Ses pattes passent dessus sans le bousculer : il bondit, ou il vient de le lâcher.
func ne_le_touche_pas() -> void:
	_t_coup = maxf(_t_coup, 0.12)


## Il croit l'avoir, et il n'a rien : la lumière lui passe sur la patte, la bulle éclate.
func insaisissable() -> bool:
	return sorti in ["reflet", "bulles"]


## Un coup de patte.
func pousse(elan: Vector3) -> void:
	if insaisissable():
		_interet = maxf(_interet, 8.0)
		if _bulles:
			_bulles.attrape()
		else:
			Bruitages.joue("tape", 0.4, 1.0)
		return
	_t_coup = 0.25
	_interet = maxf(_interet, 8.0)
	if _tenu and sorti == "balle":
		elan *= 0.3
	_vit = elan if sorti != "plumeau" else _vit + elan * 1.6
	if sorti == "souris":
		_but = chat.lieux.accessible(_pos + Vector3(elan.x, 0, elan.z) * 0.6)
	Bruitages.joue("tape", 0.5, 1.0, _pos, chat)
	if sorti == "souris":
		Bruitages.joue("couic", 0.45, 1.0, _pos, chat)


## Quand tu tires sur ce qu'il tient : la distance entre ton doigt et ses pattes.
func ecart_au_doigt() -> float:
	return _but.distance_to(_pos) if _tenu else 0.0


## Sa tête est à sa place pour cette image : le jouet qu'il porte y reste collé.
func _suit_sa_gueule(lui: Chat) -> void:
	if lui != chat or dans != "gueule" or not is_instance_valid(_objet):
		return
	_colle = move_toward(_colle, 1.0, get_process_delta_time() * 6.0)
	va_en(milieu().lerp(chat.jeu.bouche_de_lui(), smoothstep(0.0, 1.0, _colle)))
	_objet.position = _pos
	_pose_l_ombre()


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
		"reflet":
			_reflet.maj(d, _tenu)
			var hier := _pos
			_pos = _reflet.ou
			_amuse(d, hier.distance_to(_pos) / d)
		"bulles":
			_souffle_des_bulles(d)
		"musique":
			_manivelle.rotation.x += delta * 2.2
		"croquettes", "patee", "eau", "friandise":
			_nourrit(delta)
		"herbe":
			_se_roule_dedans(delta)


func _bouge_plumeau(d: float) -> void:
	if dans == "":
		_vit += ((_but - _pos) * 70.0 - _vit * 9.0) * d
		_pos += _vit * d
		if _pos.y < 0.10:
			_pos.y = 0.10
			_vit.y = maxf(_vit.y, 0.0)
	_objet.position = _pos
	# la ficelle part vers ta main, tout en haut : elle se tend quand il tient les plumes
	var haut := (_but + Vector3(0, 0.9, 0) - _pos).normalized()
	var incline := Vector3(-_vit.x, 0, -_vit.z) * (0.10 if dans == "" else 0.0)
	var droit := Basis(Quaternion(Vector3.UP, (haut + incline).normalized()))
	_objet.basis = droit * Basis(Vector3.UP, _t * 0.8 if dans == "" else 0.0)
	_amuse(d, _vit.length())


func _souffle_des_bulles(d: float) -> void:
	if _tenu:
		var vers := (Vector3(0, 0.25, 0) + chat.position - _but) * Vector3(1, 0.4, 1)
		_bulles.souffle(_but, vers.normalized(), d)
	_bulles.maj(d, chat)
	_amuse(d, 1.0)
	if not _bulles.ou().is_finite():
		chat.plumeau = Vector3.INF
		var loin := _bulles.a_regarder(chat.visage())
		if loin.is_finite():  # trop haute : il la suit des yeux
			chat._regard_libre = loin
			chat._t_regard = 0.5
			chat._curieux = loin
			chat._t_curieux = 0.3


## Il joue tant que ça l'amuse ; un jouet immobile finit par l'ennuyer. Plus tard, l'envie revient.
func _amuse(d: float, file: float) -> void:
	if not _tenu:
		_interet = maxf(_interet - d * (0.35 if file > 0.15 else 1.0), 0.0)
	if _interet > 0.0:
		_t_regain = randf_range(25.0, 50.0)
	else:
		_t_regain -= d
		if _t_regain < 0.0 and chat.energie > 0.35 and chat.etage == Lieux.SOL:
			_interet = randf_range(14.0, 24.0)
	chat.plumeau = milieu() if _interet > 0.0 or dans != "" else Vector3.INF


func _bouge_balle(d: float) -> void:
	if dans != "":
		pass
	elif _tenu:
		_vit += ((_but - _pos) * 160.0 - _vit * 20.0) * d
		_pos += _vit * d
	else:
		_vit.y -= 9.0 * d
		_pos += _vit * d
		if _pos.y < SOL:
			_pos.y = SOL
			if _vit.y < -0.4:
				_rebondit(-_vit.y / 2.6, 1.0)
			_vit.y = -_vit.y * 0.58 if _vit.y < -0.35 else 0.0
			var frein := 0.9 + 0.35 / maxf(Vector2(_vit.x, _vit.z).length(), 0.15)
			_vit.x *= exp(-d * frein)
			_vit.z *= exp(-d * frein)
		_contre_eux(d)
		_cogne()
	_pos.y = maxf(_pos.y, SOL)
	_objet.position = _pos
	var v := Vector3(_vit.x, 0, _vit.z)
	if v.length() > 0.01 and not _tenu and dans == "":
		_objet.global_rotate(Vector3.UP.cross(v).normalized(), v.length() * d / BALLE)
	_pose_l_ombre()
	_amuse(d, _vit.length())


func _pose_l_ombre() -> void:
	if not is_instance_valid(_ombre) or sorti != "balle":
		return
	_ombre.position = Vector3(_pos.x, 0.010, _pos.z)
	_ombre.scale = Vector3.ONE * (1.0 + _pos.y * 2.5)
	(_ombre.material_override as ShaderMaterial).set_shader_parameter(
		"force", 1.0 - smoothstep(0.03, 0.6, _pos.y) * 0.8
	)


## Leurs pattes, quand ils courent, la poussent vraiment ; leur corps l'arrête.
func _contre_eux(d: float) -> void:
	var eux: Array = chat.duo.chats if chat.duo else [chat]
	for c: Chat in eux:
		if c.visible and c.etage == Lieux.SOL and not c.porter.actif:
			if c.position.distance_squared_to(_pos) < 0.5:
				_contre_lui(c, d)
				continue
		_pattes_avant.erase(c)


func _contre_lui(c: Chat, d: float) -> void:
	var ici := PackedVector3Array()
	for o: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		ici.append(c._pres(o, Toucher.PATTE))
	var avant: PackedVector3Array = _pattes_avant.get(c, ici)
	if _t_coup <= 0.0:
		for i in 4:
			var n := _pos - ici[i]
			var l := n.length()
			if l > BALLE + 0.016 or l < 0.001:
				continue
			n = (n * Vector3(1, 0.3, 1)).normalized()
			_pos += n * (BALLE + 0.016 - l)
			var elan := ((ici[i] - avant[i]) / d - _vit).dot(n)
			if elan > 0.0:
				_vit += n * minf(elan * 1.4, 2.2)
				_interet = maxf(_interet, 8.0)
				if elan > 0.35:
					Bruitages.joue("tape", smoothstep(0.2, 1.8, elan) * 0.5, 1.1, _pos, c)
	_pattes_avant[c] = ici
	if c.allure.saut > 0.0 or c.etat == "ventre":
		return
	for b: Vector4 in c._corps:  # son tronc et sa tête : des boules qui le suivent partout
		var e := _pos - Vector3(b.x, b.y, b.z)
		var trop := BALLE + b.w * 0.9 - e.length()
		if trop <= 0.0:
			continue
		var plat := Vector2(e.x, e.z)
		var devant := Vector2(c.global_basis.z.x, c.global_basis.z.z)
		var n := plat.normalized() if plat.length() > 0.004 else devant
		_pos += Vector3(n.x, 0, n.y) * trop
		_renvoie(n)


## Sur le tapis ou sur le parquet, ce n'est pas le même bruit.
func _rebondit(force: float, hauteur: float) -> void:
	var mou := Relief.sur_un_tapis(_pos)
	var fort := clampf(force, 0.1, 0.9)
	Bruitages.joue("rebond_tapis" if mou else "rebond_bois", fort, hauteur, _pos)


## Elle rebondit contre les meubles et les murs.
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
	_pos = Vector3(p.x, _pos.y, p.y)


func _renvoie(n: Vector2) -> void:
	var v := Vector2(_vit.x, _vit.z)
	if v.dot(n) < 0.0:
		if v.dot(n) < -0.35:  # contre un meuble
			Bruitages.joue("rebond_bois", smoothstep(0.2, 2.0, -v.dot(n)) * 0.6, 1.1, _pos)
		v = v.bounce(n) * 0.6
		_vit = Vector3(v.x, _vit.y, v.y)


## La souris file vers le doigt en zigzag, puis s'arrête en frémissant.
func _bouge_souris(d: float) -> void:
	if dans != "":
		_objet.position = _pos
		_amuse(d, _vit.length())
		return
	if _pos.y > 0.0:  # elle retombe sur ses roulettes
		_vit.y -= 9.0 * d
		_pos.y = maxf(_pos.y + _vit.y * d, 0.0)
	var vers := (_but - _pos) * Vector3(1, 0, 1)
	var loin := vers.length()
	var file := minf(loin * 4.0, 0.95) if loin > 0.03 else 0.0
	if file > 0.0:
		var cap := atan2(vers.x, vers.z) + sin(_t * 9.0) * 0.55 * smoothstep(0.1, 0.4, loin)
		_objet.rotation.y = lerp_angle(_objet.rotation.y, cap, 1.0 - exp(-d * 12.0))
		var avant := Vector3(sin(_objet.rotation.y), 0, cos(_objet.rotation.y))
		_vit = avant * file + Vector3(0, _vit.y, 0)
		_pos += avant * file * d
		if not Lieux.libre(_pos):
			_pos = chat.lieux.accessible(_pos) + Vector3(0, _pos.y, 0)
	else:
		_vit = Vector3(0, _vit.y, 0)
	_objet.position = _pos + Vector3(0, absf(sin(_t * 26.0)) * 0.002 * file, 0)
	_amuse(d, file)


# ---------------------------------------------------------------- les repas


## Là où l'on pose son bol, et où il a la place de venir manger.
func _le_poste() -> Vector3:
	return chat.lieux.accessible(Lieux.autour(POSTE))


func _sert(nom: String) -> void:
	niveau = 1.0
	_pos = _le_poste()
	_t_appel = 0.6
	Attention.bruit(_pos, 0.6, "gamelle")
	if not REPAS[nom].has("soif"):
		partie.ajoute(nom, -1)


## Il vient quand il a faim ou soif ; le bol se vide à mesure, et lui se remplit.
func _nourrit(delta: float) -> void:
	var r: Dictionary = REPAS[sorti]
	var lui: Dictionary = partie.besoins[chat.qui]
	var veut: bool = lui.soif < 0.92 if r.has("soif") else lui.ventre < 0.90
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
	lui.ventre = minf(lui.ventre + part * r.get("ventre", 0.0), 1.0)
	lui.soif = minf(lui.soif + part * r.get("soif", 0.0), 1.0)
	_montre_niveau()
	if niveau <= 0.0 or (r.has("soif") and lui.soif >= 1.0):
		chat.a_fini()
		if niveau <= 0.02:
			niveau = 0.0
			_montre_niveau()
		partie.repas += 1
		chat.affection = minf(chat.affection + (1.5 if sorti == "friandise" else 0.8), 100.0)
		vide.emit(sorti)


## Il la sent de loin. Quand il se roule dessus, les brins s'éparpillent.
func _se_roule_dedans(delta: float) -> void:
	_t_appel -= delta
	var y_va := chat._plan.any(func(e: Dictionary) -> bool: return e.has("ratages"))
	if _t_appel < 0.0 and not y_va and niveau > 0.98 and chat.allure.saut <= 0.0:
		_t_appel = 6.0
		if chat._attendu or chat.cascade.actif() or chat.porter.actif:
			return
		chat.oublie()
		if chat.etage != Lieux.SOL:
			chat._descend()
		if chat.etat in Chat.PAR_COUCHE:
			chat._plan.append(Envies.pose("couche", 1.1, 0.2))
		chat._plan.append_array(Envies.herbe(chat, _pos, CAP_REPAS))
		return
	var dessus := chat.position.distance_to(_pos) < 0.5 and chat.etat in ["ventre", "renifle"]
	if dessus and niveau > 0.0:
		niveau = maxf(niveau - delta * (0.12 if chat.etat == "ventre" else 0.02), 0.0)
		_eparpille(delta)
		if chat.etat == "ventre" and chat.allure.progres >= 1.0:  # il se tortille de bonheur
			chat.allure.cap += cos(_t * 3.1) * 0.55 * delta
			chat.allure.prise.pedale = 0.35 + 0.35 * sin(_t * 1.3)
	else:
		chat.allure.prise.pedale = 0.0
	if niveau < 0.98 and not y_va:
		niveau = 0.0
		vide.emit(sorti)


func _eparpille(delta: float) -> void:
	for i in 10:
		var k := randi() % _brins.instance_count
		var t := _brins.get_instance_transform(k)
		var plat := Vector3(t.origin.x, 0, t.origin.z)
		var va := plat.normalized() * randf_range(0.2, 0.9) + Vector3(randf(), 0, randf()) * 0.4
		if plat.length() < 0.34:
			t.origin += va * delta * 1.6
			t.origin.y = maxf(t.origin.y - delta * 0.05, 0.003)
			t.basis = Basis(Vector3.UP, randf_range(-1.0, 1.0) * delta * 9.0) * t.basis
			_brins.set_instance_transform(k, t)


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
