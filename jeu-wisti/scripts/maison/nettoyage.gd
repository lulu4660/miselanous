class_name Nettoyage
extends Node3D
## On nettoie la litière : la pelle suit le doigt, laboure le sable, ramasse les mottes, le sable
## retombe entre ses fentes, et tout finit dans le seau. Puis on reverse de la litière propre.
## Tout se compte dans le repère du bac : l'entrée devant, vers nous.

signal change  ## le panneau du bas se met à jour

enum { VIENT, RAMASSE, VERSE, FINI }

const LAME := 0.110  ## du talon de la pelle à son bout (m)
const SOUS_LE_DOIGT := 0.035  ## le doigt tient le manche : la pelle reste visible devant lui
const DANS := -0.24  ## penchée, le bout dans le sable (rad)
const CHERCHE := 4.0  ## s ; à fouiller pour rien, avant qu'une motte cachée ne remonte
const PORTEE := 4  ## elle n'en porte pas plus
const PLACES := [
	Vector3(-0.021, 0.014, -0.050),
	Vector3(0.023, 0.014, -0.056),
	Vector3(0.000, 0.014, -0.086),
	Vector3(0.002, 0.036, -0.058)
]
const PAR_MOTTE := 4  ## ce que ça rapporte
const PAR_ETOILE := 5
const CARREAUX := Vector2i(6, 8)  ## où l'on a déjà versé
const ASSEZ := 0.88  ## inutile de chercher le dernier coin

var salon: Node3D
var bac: Bac
var phase := VIENT
var total := 0  ## les mottes à ramasser
var jetees := 0
var etoiles := 0
var gagne := 0
var trouve := ""  ## un petit trésor, sous le sable
var attend := ""  ## qui est encore dedans
var gache := 0.0  ## le sable jeté avec, en pelletées
var plein := 0.0  ## ce qui est déjà recouvert de litière propre, de 0 à 1

var _pelle: Meuble
var _seau: Meuble
var _sac: Meuble
var _tas: MeshInstance3D  ## le sable qu'elle porte
var _coule: CPUParticles3D
var _ombre: MeshInstance3D
var _cote := 1.0  ## le seau est à droite (1) ou à gauche (-1)
var _appui := false
var _doigt := Vector2.ZERO
var _index := -1
var _ou := Vector3(0.0, 0.20, 0.30)  ## son talon
var _avant := Vector3.ZERO
var _cap := 0.0
var _penche := 0.12
var _roule := 0.0
var _charge := 0.0  ## de 0 à 1
var _porte: Array[Dictionary] = []  ## {n, vit, chute} : ce qu'elle a ramassé, ou qui tombe
var _tombent: Array[Dictionary] = []
var _t := 0.0
var _t_vide := -1.0
var _t_grain := 0.0
var _t_cherche := 0.0  ## depuis quand la pelle fouille sans rien trouver
var _oeil := Vector3.ZERO
var _vise := Vector3.ZERO
var _k_vue := 0.0
var _carreaux := PackedFloat32Array()
var _tresor_a := -1  ## après combien de mottes on le trouve


func _init(s: Node3D, b: Bac) -> void:
	name = "Nettoyage"
	salon = s
	bac = b
	b.a_jour()
	total = b.combien()
	_carreaux.resize(CARREAUX.x * CARREAUX.y)
	if total >= 2 and randf() < 0.3:
		_tresor_a = randi_range(1, total - 1)


func _ready() -> void:
	global_transform = bac.global_transform
	_cote = _le_cote_libre()
	_pelle = Meuble.new({i = "pelle_main", c = 0, x = 0.0, z = 0.0})
	add_child(_pelle)
	_tas = bac.tas(0.044, 0.046, 0.020)
	_tas.position = Vector3(0, 0.004, -0.056)
	_tas.visible = false
	_pelle.add_child(_tas)
	_coule = _grains()
	add_child(_coule)
	_ombre = _tache(0.075)
	_seau = Meuble.new({i = "seau_litiere", c = 0, x = 0.0, z = 0.0})
	add_child(_seau)
	_seau.position = _place_du_seau()
	var dessous := _tache(0.135)
	dessous.position = _seau.position + Vector3(0, 0.003, 0)
	_seau.scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_interval(0.5)
	t.tween_property(_seau, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	_oeil = to_local(salon.camera.global_position)
	_vise = to_local(salon.camera.global_position - salon.camera.global_basis.z * 2.0)
	_ou = Vector3(0.05 * _cote, 0.21, 0.28)
	_pose_la_pelle(0.0)
	_les_chats_viennent()


func _place_du_seau() -> Vector3:
	return Vector3(0.335 * _cote, -global_position.y, 0.235)


## De quel côté il reste de la place par terre pour le seau.
func _le_cote_libre() -> float:
	var notes := {}
	for c: float in [1.0, -1.0]:
		_cote = c
		var p := to_global(_place_du_seau())
		notes[c] = Lieux.chez.lit(Lieux.chez.air, Vector2(p.x, p.z)) if _dans_la_piece(p) else -1.0
	return 1.0 if notes[1.0] >= notes[-1.0] - 0.02 else -1.0


static func _dans_la_piece(p: Vector3) -> bool:
	return Lieux.bornes().grow(-0.1).has_point(Vector2(p.x, p.z))


## Une ombre douce sous ce qui n'en fait pas d'autre.
func _tache(rayon: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * rayon * 2.0
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Ui.rond(1.0)
	m.albedo_color = Color(0.16, 0.10, 0.20, 0.42)
	m.render_priority = 1
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


## Le sable qui coule entre les fentes, ou du sac.
func _grains() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 110
	p.lifetime = 0.42
	p.local_coords = false
	p.direction = Vector3.DOWN
	p.spread = 5.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.18
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.040, 0.002, 0.045)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var b := BoxMesh.new()
	b.size = Vector3(0.0034, 0.0046, 0.0034)
	b.material = Formes.matiere(Color("e2d2b3"), 0.0)
	p.mesh = b
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- les chats


## Ils viennent voir ce qu'on fait à LEUR bac.
func _les_chats_viennent() -> void:
	var places := [Vector3(-0.47 * _cote, 0, 0.13), Vector3(-0.25 * _cote, 0, 0.80)]
	for c: Chat in salon.duo.chats:
		if not salon.maison.allees._disponible(c):
			continue
		var ou := to_global(places.pop_front())
		ou = c.lieux.accessible(Vector3(ou.x, 0, ou.z))
		var ici := global_position
		c.oublie()
		if c.etat in Chat.PAR_COUCHE:
			c._plan.append(Envies.pose("couche", 1.0, 0.2))
		c._plan.append({fais = "va", vers = ou, allure = 0.7, cap = Chat._cap(ou, ici)})
		c._plan.append(Envies.pose("assis", 1.2, 240.0))


func _regardent() -> void:
	var quoi := to_global(Vector3(_ou.x, 0.1, _ou.z - 0.05))
	var avant := attend
	var la := Litiere.etage_de(bac)
	attend = ""
	for c: Chat in salon.duo.chats:
		if c.etage == la:
			attend = c.qui
		if c.position.distance_to(global_position) < 1.3 and c.etat not in Chat.DORMEUSES:
			c._regard_libre = quoi
			c._t_regard = 0.6
	if attend != avant:
		change.emit()


## Elle porte quelque chose.
func charge() -> bool:
	return not _porte.is_empty()


## On n'en voit plus aucune.
func bien_cachees() -> bool:
	return bac.liste().all(func(q: Array) -> bool: return q[3] > 0.6)


# ---------------------------------------------------------------- la vue


func filme(camera: Camera3D, delta: float) -> void:
	_k_vue = minf(_k_vue + delta / 1.5, 1.0)
	var k := smoothstep(0.0, 1.0, _k_vue)
	var t := camera.get_viewport().get_visible_rect().size
	var haut := tan(deg_to_rad(camera.fov) * 0.5)
	var loin := maxf(0.43 / (haut * t.x / t.y), 0.52 / haut)
	var vise := Vector3(0.028 * _cote, 0.05, 0.090)
	var d := Vector3(0.0, sin(1.02), cos(1.02))
	if phase == FINI:  # on recule un peu : les voilà tous les deux devant un bac tout propre
		vise = Vector3(-0.05 * _cote, 0.08, 0.12)
		d = Vector3(0.10 * _cote, sin(0.78), cos(0.78))
		loin *= 1.22
	var vite := 1.0 - exp(-delta * (2.2 if phase == FINI else 60.0 * k * k + 0.4))
	_oeil = _oeil.lerp(vise + d.normalized() * loin, vite if _k_vue >= 1.0 else k * k * k)
	_vise = _vise.lerp(vise, vite if _k_vue >= 1.0 else k * k)
	camera.look_at_from_position(to_global(_oeil), to_global(_vise))
	salon.piece.salle.regarde_de(camera.global_position, salon.duo.chats, true, to_global(_vise))


# ---------------------------------------------------------------- le doigt


func geste(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _index < 0 and salon.ui.dans_piece(e.position):
			_index = e.index
			_appui = true
			_doigt = salon.ui.vers_piece(e.position)
		elif not e.pressed and e.index == _index:
			_lache()
	elif e is InputEventScreenDrag and e.index == _index:
		_doigt = salon.ui.vers_piece(e.position)


func _lache() -> void:
	_index = -1
	_appui = false


## Le point du bac (ou d'à côté) que montre le doigt.
func _montre() -> Vector3:
	var c: Camera3D = salon.camera
	var o := to_local(c.project_ray_origin(_doigt))
	var d := global_basis.inverse() * c.project_ray_normal(_doigt)
	var k := (Bac.SABLE + 0.02 - o.y) / minf(d.y, -0.05)
	return o + d * k


# ---------------------------------------------------------------- à chaque image


func _process(delta: float) -> void:
	_t += delta
	_regardent()
	match phase:
		VIENT:
			_pose_la_pelle(delta)
			if _t > 1.3 and attend == "":
				phase = RAMASSE if bac.combien() > 0 else VERSE
				total = maxi(total, bac.combien())
				if phase == VERSE:
					_sort_le_sac()
				change.emit()
		RAMASSE:
			_ramasse(delta)
		VERSE:
			_verse(delta)
	_tombe(delta)


func _ramasse(delta: float) -> void:
	_avant = _ou
	var va := _montre() + Vector3(0, 0, SOUS_LE_DOIGT) if _appui else _ou
	va.x = clampf(va.x, -0.52, 0.52)
	va.z = clampf(va.z, -0.40, 0.62)
	var dans := absf(va.x) < Bac.DEMI.x + 0.030 and va.z < 0.345
	var au_sable := _appui and dans and _t_vide < 0.0
	if au_sable or (_ou.y < 0.135 and absf(_ou.x) < Bac.DEMI.x):  # elle ne traverse pas la paroi
		va.x = clampf(va.x, -Bac.DEMI.x + 0.056, Bac.DEMI.x - 0.056)
		va.z = clampf(va.z, -Bac.DEMI.y + LAME + 0.012, 0.292)
	var haut := Bac.SABLE + 0.004 if au_sable else (0.150 if dans else 0.215)
	if _t_vide >= 0.0:
		var bout := _seau.position + Vector3(0, 0.235 + global_position.y, 0.055)
		va = Vector3(bout.x, 0, bout.z)
		haut = 0.245
	var k := 1.0 - exp(-delta * 20.0)
	_ou.x = lerpf(_ou.x, va.x, k)
	_ou.z = lerpf(_ou.z, va.z, k)
	_ou.y = lerpf(_ou.y, haut, 1.0 - exp(-delta * 13.0))
	var v := Vector2(_ou.x - _avant.x, _ou.z - _avant.z)
	var vite := v.length() / maxf(delta, 0.001)
	if vite > 0.04 and v.y < absf(v.x) * 0.6:  # elle se tourne un peu vers où l'on va
		_cap = lerp_angle(_cap, clampf(atan2(v.x, -v.y), -0.75, 0.75), 1.0 - exp(-delta * 5.0))
	else:
		_cap = lerp_angle(_cap, 0.0, 1.0 - exp(-delta * 1.2))
	var penche := DANS if au_sable else 0.16
	if _t_vide >= 0.0:
		penche = lerpf(0.16, -1.25, smoothstep(0.10, 0.45, _t_vide))
	_penche = lerpf(_penche, penche, 1.0 - exp(-delta * 13.0))
	_roule = lerpf(_roule, clampf(-v.x / maxf(delta, 0.001) * 0.22, -0.3, 0.3), k * 0.5)
	if au_sable and _ou.y < Bac.SABLE + 0.022:
		_laboure(v, vite)
	else:
		_tamise(delta, vite, dans)
	_pose_la_pelle(delta)
	_vide(delta)


func _pose_la_pelle(delta: float) -> void:
	_pelle.position = _ou
	_pelle.rotation = Vector3(_penche, -_cap, _roule)
	_tas.visible = _charge > 0.03
	var large := 0.55 + 0.45 * sqrt(_charge)
	_tas.scale = Vector3(large, 0.15 + 0.85 * _charge, large)
	for i in _porte.size():  # elles roulent un peu, puis se calent
		var n: Meuble = _porte[i].n
		var place: Vector3 = PLACES[i]
		n.position = n.position.lerp(place, 1.0 - exp(-delta * 9.0))
	var sol := bac.hauteur(Vector2(_ou.x, _ou.z - 0.05)) + 0.012
	if not Bac.y_est(Vector2(_ou.x, _ou.z - 0.05), -0.02):
		sol = 0.004 - global_position.y
	_ombre.position = Vector3(_ou.x, sol, _ou.z - 0.05)
	_ombre.visible = _ou.y > Bac.SABLE + 0.02 and phase == RAMASSE


func _bout() -> Vector2:
	return Vector2(_ou.x, _ou.z) + Vector2(sin(_cap), -cos(_cap)) * (LAME - 0.004)


## Elle creuse, elle pousse, et ce qu'elle rencontre monte dessus.
func _laboure(v: Vector2, vite: float) -> void:
	_t_cherche = _t_cherche + get_process_delta_time() if bien_cachees() and vite > 0.03 else 0.0
	if _t_cherche > CHERCHE:
		_t_cherche = 0.0
		_une_remonte()
	if v.length() > 0.0004:
		var pas := 1 if v.length() < 0.028 else 2
		var bout := _bout()
		for i in pas:
			var la := bout - v * (1.0 - (i + 1.0) / pas)
			var pris := bac.laboure(la, _cap, 0.22 * (1.0 - _charge))
			_charge = minf(_charge + pris / 1.3e-4, 1.0)
	var bruits: Bruitages = salon.bruitages
	if bruits:
		bruits.frotte("sable", vite * 1.3)
	if _porte.size() >= PORTEE:
		return
	var bout := _bout()
	var devant := Vector2(sin(_cap), -cos(_cap))
	var cote := Vector2(-devant.y, devant.x)
	for i in range(bac.mottes.size() - 1, -1, -1):
		var n := bac.mottes[i]
		var d := Vector2(n.position.x, n.position.z) - bout
		if absf(d.dot(cote)) > 0.058 or d.dot(devant) > 0.012 or d.dot(devant) < -LAME * 0.95:
			continue
		if n.has_meta("remonte"):
			(n.get_meta("remonte") as Tween).kill()
		var ici := n.global_transform
		_t_cherche = 0.0
		bac.prend(i)
		bac.bosse(Vector2(n.position.x, n.position.z), -0.006, 0.026)
		bac.remove_child(n)
		_pelle.add_child(n)
		n.global_transform = ici
		_porte.append({n = n})
		_touche(16, 0.35)
		Bruitages.joue("motte", 0.8, 1.0)
		change.emit()
		if _porte.size() >= PORTEE:
			break


## On cherche depuis un moment : la plus enfouie remonte, le sable glisse, on la voit.
func _une_remonte() -> void:
	var l := bac.liste()
	var i := -1
	for k in mini(l.size(), bac.mottes.size()):
		if i < 0 or l[k][3] > l[i][3]:
			i = k
	if i < 0:
		return
	l[i][3] = 0.2
	var ou := Vector2(l[i][0], l[i][1])
	bac.bosse(ou, 0.004, 0.034)
	var n := bac.mottes[i]
	var t := n.create_tween()
	t.tween_property(n, "position:y", bac.hauteur(ou) - 0.003, 0.8).set_trans(Tween.TRANS_SINE)
	n.set_meta("remonte", t)


## En l'air, le sable passe entre les fentes ; plus vite si l'on secoue.
func _tamise(delta: float, vite: float, au_dessus: bool) -> void:
	var part := minf(_charge, delta * (0.30 + 2.4 * smoothstep(0.10, 0.9, vite)))
	_coule.emitting = part > 0.0 and _t_vide < 0.0
	if _t_vide >= 0.0 or part <= 0.0:
		return
	_charge -= part
	_coule.emission_box_extents = Vector3(0.040, 0.002, 0.045)
	_coule.position = _ou + Vector3(sin(_cap), 0, -cos(_cap)) * 0.055 + Vector3(0, -0.004, 0)
	_coule.lifetime = 0.24
	salon.bruitages.frotte("tamis", 0.10 + part / maxf(delta, 0.001) * 0.35)
	_t_grain -= delta
	if au_dessus and _t_grain < 0.0:
		_t_grain = 0.07
		var ou := (
			Vector2(_ou.x, _ou.z - 0.055)
			+ Vector2(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03))
		)
		bac.bosse(Bac.dedans(ou, 0.03), 0.0016, 0.026, 0.022)
	elif not au_dessus:
		gache += part


## Au-dessus du seau, elle bascule.
func _vide(delta: float) -> void:
	if _t_vide < 0.0:
		var d := Vector2(_ou.x - _seau.position.x, _ou.z - 0.055 - _seau.position.z)
		if _ou.y > 0.15 and d.length() < 0.105 and (not _porte.is_empty() or _charge > 0.05):
			_t_vide = 0.0
		return
	var avant := _t_vide
	_t_vide += delta
	if avant < 0.26 and _t_vide >= 0.26:
		for q in _porte:
			var n: Meuble = q.n
			var ici := n.global_transform
			_pelle.remove_child(n)
			add_child(n)
			n.global_transform = ici
			q.vit = Vector3(randf_range(-0.05, 0.05), 0.0, -0.10)
			q.t = -0.05 * _tombent.size()
			_tombent.append(q)
		_porte.clear()
		if _charge > 0.02:
			gache += _charge
			_coule.position = _ou + Vector3(0, -0.03, -0.04)
			_coule.emission_box_extents = Vector3(0.028, 0.002, 0.014)
			_coule.emitting = true
			salon.bruitages.frotte("tamis", 1.0)
		_charge = 0.0
	if _t_vide > 0.75:
		_t_vide = -1.0
		_coule.emitting = false


func _tombe(delta: float) -> void:
	for i in range(_tombent.size() - 1, -1, -1):
		var q := _tombent[i]
		q.t += delta
		if q.t < 0.0:
			continue
		var n: Meuble = q.n
		q.vit.y -= 5.5 * delta
		n.position += q.vit * delta
		var vers := _seau.position
		n.position.x = lerpf(n.position.x, vers.x, delta * 9.0)
		n.position.z = lerpf(n.position.z, vers.z, delta * 9.0)
		n.rotate_x(delta * 7.0)
		if n.position.y < _seau.position.y + 0.075:
			_tombent.remove_at(i)
			n.queue_free()
			_dans_le_seau()


func _dans_le_seau() -> void:
	jetees += 1
	Bruitages.joue("seau", 0.9)
	_touche(22, 0.5)
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_seau, "scale", Vector3(1.06, 0.93, 1.06), 0.07)
	t.tween_property(_seau, "scale", Vector3.ONE, 0.16)
	salon.effets.brille(_seau.global_position + Vector3(0, 0.22, 0))
	if jetees == _tresor_a:
		_trouve_un_tresor()
	if jetees >= total and phase == RAMASSE:
		phase = VERSE
		_lache()
		_coule.emitting = false
		create_tween().tween_property(_pelle, "position", Vector3(0.6 * _cote, 0.5, 0.9), 0.5)
		_ombre.visible = false
		_sort_le_sac()
	change.emit()


func _trouve_un_tresor() -> void:
	trouve = Catalogue.TRESORS.keys().pick_random()
	var p: Partie = salon.partie
	p.tresors[trouve] = int(p.tresors.get(trouve, 0)) + 1
	Bruits.joue("gagne")
	var qui: String = Duo.NOMS[(salon.duo.chats.pick_random() as Chat).qui]
	salon.ui.bulle(
		"Tiens, %s caché là-dessous !\n%s l'avait bien enterré." % [Chronique.un(trouve), qui],
		"objet_" + trouve,
		3.6
	)


# ---------------------------------------------------------------- la litière propre


func _sort_le_sac() -> void:
	_sac = Meuble.new({i = "sac_litiere", c = 0, x = 0.0, z = 0.0})
	add_child(_sac)
	_ou = Vector3(0.12 * _cote, 0.75, 0.75)
	_pose_le_sac(0.0, false)


func _pose_le_sac(delta: float, verse: bool) -> void:
	_penche = lerpf(_penche, 1.0 if verse else 0.0, 1.0 - exp(-delta * 9.0))
	# son ouverture est là où va le doigt ; il est tenu au-dessus, vers nous
	var tour := Basis(Vector3.UP, 0.62 * _cote) * Basis(Vector3.RIGHT, -lerpf(0.55, 1.95, _penche))
	tour = tour.scaled_local(Vector3.ONE * 0.62)
	var bouche := Vector3(_ou.x, 0.215, _ou.z)
	_sac.transform = Transform3D(tour, bouche - tour * Vector3(0, 0.385, 0.0))


func _verse(delta: float) -> void:
	_avant = _ou
	var va := Vector3(0.24 * _cote, 0, 0.42)
	if _appui:
		va = _montre()
		var p := Bac.dedans(Vector2(va.x, va.z), 0.035)
		va = Vector3(p.x, 0, p.y)
	_ou = _ou.lerp(va, 1.0 - exp(-delta * 13.0))
	var verse := _appui and _ou.distance_to(va) < 0.10
	_pose_le_sac(delta, verse)
	_coule.emitting = verse and _penche > 0.5
	if not _coule.emitting:
		return
	_coule.lifetime = 0.20
	_coule.emission_box_extents = Vector3(0.016, 0.004, 0.010)
	_coule.position = Vector3(_ou.x, 0.225, _ou.z)
	salon.bruitages.frotte("verse", 1.0)
	_t_grain -= delta
	if _t_grain > 0.0:
		return
	_t_grain = 0.034
	var ou := Vector2(_ou.x, _ou.z)
	var ou2 := Bac.dedans(ou + Vector2(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03)), 0.02)
	bac.bosse(ou2, 0.0042, 0.036, 0.011)
	_recouvre(ou)


## Chaque carreau du bac se remplit quand on verse au-dessus.
func _recouvre(ou: Vector2) -> void:
	var fait := 0.0
	for j in CARREAUX.y:
		for i in CARREAUX.x:
			var la := (Vector2(i + 0.5, j + 0.5) / Vector2(CARREAUX) * 2.0 - Vector2.ONE) * Bac.DEMI
			var k := j * CARREAUX.x + i
			var d := la.distance_to(ou)
			_carreaux[k] = minf(_carreaux[k] + 0.14 * exp(-d * d / 0.0056), 1.0)
			fait += minf(_carreaux[k] / 0.6, 1.0)
	plein = minf(fait / _carreaux.size() / ASSEZ, 1.0)
	bac.blanchit(_carreaux, CARREAUX)
	change.emit()
	if plein >= 1.0:
		_fini()


func _fini() -> void:
	plein = 1.0
	phase = FINI
	_t = 0.0
	_coule.emitting = false
	_lache()
	etoiles = 3 if gache < 0.55 + 0.10 * total else (2 if gache < 1.3 + 0.25 * total else 1)
	gagne = PAR_MOTTE * jetees + PAR_ETOILE * etoiles
	salon.partie.pieces += gagne
	bac.nivelle()
	var t := create_tween()
	t.tween_property(_sac, "position", _sac.position + Vector3(0.3 * _cote, 0.6, 0.7), 0.6)
	t.tween_callback(_sac.queue_free)
	t.tween_callback(func() -> void: salon.effets.brille(to_global(Vector3(-0.06, 0.12, 0.05))))
	t.tween_interval(0.25)
	t.tween_callback(func() -> void: salon.effets.brille(to_global(Vector3(0.09, 0.12, -0.10))))
	Bruits.joue("gagne")
	_touche(40, 0.6)
	salon.sauve()
	change.emit()


# ---------------------------------------------------------------- la fin


func _touche(dure: int, force: float) -> void:
	if salon.partie.vibrations:
		Input.vibrate_handheld(dure, force)


## On s'en va : ce qu'elle portait encore retourne au bac.
func range_tout() -> void:
	for q in _porte + _tombent:
		var n: Meuble = q.n
		var ou := Bac.dedans(Vector2(_ou.x, _ou.z - 0.05), 0.05)
		var genre := Bac.CROTTE if n.o.i == "crotte" else Bac.PIPI
		bac.repose(Bac.une_place(bac.liste(), ou), genre)
	_porte.clear()
	_tombent.clear()
