extends Node3D
## La pièce de Wisti : décor, lumière, caméra et gestes du joueur.

const CHEMIN := "user://wisti.cfg"
## Du téléphone modeste au plus puissant :
## couches de duvet, paquets de mèches, largeur de l'image 3D, anticrénelage, fond flou.
const ETAGES := [
	[0, 1, 600, 2, false],
	[0, 1, 720, 2, false],
	[0, 2, 900, 2, false],
	[0, 2, 1080, 2, true],
	[0, 3, 1080, 2, true],
	[0, 3, 1080, 4, true],
	[0, 3, 1440, 4, true],
]

var chat: Chat
var piece: Piece
var camera: Camera3D
var plumeau: Node3D
var plumeau_actif := false

var _lacet := 0.0
var _tangage := 0.16
var _lacet_voulu := 0.0
var _tangage_voulu := 0.16
var _elan := Vector2.ZERO  ## la vue continue un peu sur sa lancée quand le doigt se lève
var _recul := 1.75
var _recul_voulu := 1.75
var _vise := Vector3(0, 0.24, 0)
var _doigts := {}
var _mode := ""
var _ecran := Vector2.ZERO
var _dernier_point := Vector3.INF
var _but_plumeau := Vector3(0.15, 0.30, 0.35)
var _pos_plumeau := Vector3(0.15, 0.30, 0.35)
var _vit_plumeau := Vector3.ZERO
var _t_vibre := 0.0
var _t_images := 0.0
var _images := 0
var _finesse := 3
var _essais := 0
var _plafond := 6
var _cadence := 60.0  ## images par seconde visées
var _etincelles: CPUParticles3D
var _bouton: Button
var _menu: Menu
var _flou: CameraAttributesPractical


func _ready() -> void:
	_regle_cadence()
	piece = Piece.new()
	add_child(piece)
	chat = Chat.new()
	add_child(chat)
	chat.rotation.y = 0.35
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.05
	camera.far = 14.0
	_flou = CameraAttributesPractical.new()
	_flou.dof_blur_far_enabled = true
	_flou.dof_blur_amount = 0.07
	camera.attributes = _flou
	add_child(camera)
	chat.camera = camera
	chat.content.connect(_sur_content)
	_fait_plumeau()
	_fait_etincelles()
	_interface()
	_menu = Menu.new()
	add_child(_menu)
	_charge()
	_menu.change.connect(_sauve)
	regle_qualite(_finesse)
	_place_camera(1.0)


func _notification(quoi: int) -> void:
	if (
		quoi
		in [
			NOTIFICATION_APPLICATION_PAUSED,
			NOTIFICATION_WM_CLOSE_REQUEST,
			NOTIFICATION_WM_GO_BACK_REQUEST,
		]
	):
		_sauve()
	elif quoi == NOTIFICATION_APPLICATION_RESUMED:
		_essais = 0
		_t_images = 0.0
		_images = 0


func _charge() -> void:
	var f := ConfigFile.new()
	if f.load(CHEMIN) == OK:
		chat.affection = clampf(float(f.get_value("wisti", "affection", 0.0)), 0.0, 100.0)
		_menu.son = bool(f.get_value("reglages", "son", true))
		_menu.vibrations = bool(f.get_value("reglages", "vibrations", true))
		_menu.applique()
		_finesse = clampi(int(f.get_value("reglages", "finesse", 3)), 0, ETAGES.size() - 1)


func _sauve() -> void:
	if chat == null:
		return
	var f := ConfigFile.new()
	f.set_value("wisti", "affection", chat.affection)
	f.set_value("reglages", "son", _menu.son)
	f.set_value("reglages", "vibrations", _menu.vibrations)
	f.set_value("reglages", "finesse", _finesse)
	f.save(CHEMIN)


# ---------------------------------------------------------------- décor


func _fait_plumeau() -> void:
	plumeau = Node3D.new()
	add_child(plumeau)
	plumeau.visible = false
	var couleurs := [Color(0.90, 0.32, 0.20), Color(0.95, 0.66, 0.18), Color(0.22, 0.52, 0.60)]
	for i in 9:
		var p := QuadMesh.new()
		p.size = Vector2(0.026, 0.13)
		p.center_offset = Vector3(0, -0.065, 0)
		var m := StandardMaterial3D.new()
		m.albedo_color = couleurs[i % 3]
		m.albedo_texture = _plume()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		m.emission_enabled = true
		m.emission = couleurs[i % 3] * 0.45
		var mi := MeshInstance3D.new()
		mi.mesh = p
		mi.material_override = m
		mi.rotation = Vector3(randf_range(-0.6, 0.6), i * TAU / 9.0, randf_range(0.15, 0.6))
		plumeau.add_child(mi)
	var fil := CylinderMesh.new()
	fil.top_radius = 0.0012
	fil.bottom_radius = 0.0012
	fil.height = 1.4
	var f := MeshInstance3D.new()
	f.mesh = fil
	f.position.y = 0.70
	var ficelle := StandardMaterial3D.new()
	ficelle.albedo_color = Color(0.9, 0.86, 0.78)
	f.material_override = ficelle
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plumeau.add_child(f)


func _plume() -> ImageTexture:
	var im := Image.create(32, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 32:
			var v := y / 127.0
			var u := absf(x / 31.0 * 2.0 - 1.0)
			var large := pow(sin(PI * pow(v, 0.75)), 0.7) * 0.95
			var barbe := 0.10 * sin((v * 60.0 + u * 7.0) * 2.0)
			var ok := u < large + barbe or u < 0.07
			var g := 0.7 + 0.3 * sin((v * 70.0 + u * 9.0) * 2.0)
			im.set_pixel(x, y, Color(g, g, g, 1.0 if ok else 0.0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _fait_etincelles() -> void:
	_etincelles = CPUParticles3D.new()
	_etincelles.emitting = false
	_etincelles.one_shot = true
	_etincelles.amount = 6
	_etincelles.lifetime = 1.4
	_etincelles.explosiveness = 0.7
	_etincelles.direction = Vector3.UP
	_etincelles.spread = 55.0
	_etincelles.initial_velocity_min = 0.05
	_etincelles.initial_velocity_max = 0.13
	_etincelles.gravity = Vector3(0, 0.03, 0)
	_etincelles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_etincelles.emission_sphere_radius = 0.04
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var im := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			im.set_pixel(x, y, Color(1.0, 0.90, 0.66, pow(maxf(0.0, 1.0 - r), 1.6)))
	im.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(im)
	q.material = m
	_etincelles.mesh = q
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 0.9))
	fondu.set_color(1, Color(1, 1, 1, 0))
	_etincelles.color_ramp = fondu
	add_child(_etincelles)


func _interface() -> void:
	var c := CanvasLayer.new()
	add_child(c)
	_bouton = Button.new()
	_bouton.text = "Plumeau"
	_bouton.toggle_mode = true
	_bouton.focus_mode = Control.FOCUS_NONE
	_bouton.add_theme_font_size_override("font_size", 44)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.99, 0.95, 0.88, 0.94)
	s.set_corner_radius_all(64)
	s.content_margin_left = 60
	s.content_margin_right = 60
	s.content_margin_top = 30
	s.content_margin_bottom = 32
	var a := s.duplicate()
	a.bg_color = Color(0.90, 0.40, 0.24)
	for etat in ["normal", "hover"]:
		_bouton.add_theme_stylebox_override(etat, s)
	for etat in ["pressed", "hover_pressed"]:
		_bouton.add_theme_stylebox_override(etat, a)
	for etat in ["font_color", "font_hover_color"]:
		_bouton.add_theme_color_override(etat, Color(0.24, 0.16, 0.12))
	for etat in ["font_pressed_color", "font_hover_pressed_color"]:
		_bouton.add_theme_color_override(etat, Color(1, 0.97, 0.92))
	_bouton.toggled.connect(sort_plumeau)
	c.add_child(_bouton)
	_bouton.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE
	)
	_bouton.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bouton.offset_top -= 110
	_bouton.offset_bottom -= 110


func sort_plumeau(actif: bool) -> void:
	plumeau_actif = actif
	plumeau.visible = actif
	_bouton.set_pressed_no_signal(actif)
	_but_plumeau = Vector3(0.12, 0.34, 0.40)
	_pos_plumeau = Vector3(0.12, 0.9, 0.40)
	if not actif:
		chat.plumeau = Vector3.INF


# ---------------------------------------------------------------- gestes


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_doigts[e.index] = e.position
			if _doigts.size() == 1:
				_debut(e.position)
			else:
				_mode = "zoom"
		else:
			_doigts.erase(e.index)
			if _doigts.is_empty():
				_mode = ""
				_dernier_point = Vector3.INF
	elif e is InputEventScreenDrag:
		if _mode == "zoom" and _doigts.size() >= 2:
			var k: Array = _doigts.keys()
			var avant: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_doigts[e.index] = e.position
			var apres: float = _doigts[k[0]].distance_to(_doigts[k[1]])
			_recul_voulu = clampf(_recul_voulu * avant / maxf(apres, 1.0), 0.75, 2.4)
			return
		_doigts[e.index] = e.position
		_ecran = e.position
		if _mode == "tourne":
			var geste := Vector2(-e.relative.x * 0.0032, e.relative.y * 0.0022)
			_tourne_vue(geste)
			_elan = _elan.lerp(geste * 60.0, 0.35)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_recul_voulu = maxf(0.75, _recul_voulu * 0.93)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_recul_voulu = minf(2.4, _recul_voulu * 1.07)


func _tourne_vue(geste: Vector2) -> void:
	_lacet_voulu = clampf(_lacet_voulu + geste.x, -1.25, 1.25)
	_tangage_voulu = clampf(_tangage_voulu + geste.y, 0.03, 0.85)


func _debut(p: Vector2) -> void:
	_ecran = p
	_elan = Vector2.ZERO
	_dernier_point = Vector3.INF
	if plumeau_actif:
		_mode = "plumeau"
	elif chat.touche(camera.project_ray_origin(p), camera.project_ray_normal(p)):
		_mode = "caresse"
	else:
		_mode = "tourne"


func _process(delta: float) -> void:
	_geste(delta)
	_bouge_plumeau(delta)
	if _mode != "tourne":
		_tourne_vue(_elan * delta)
	_elan *= exp(-delta * 4.5)
	var suit := 1.0 - exp(-delta * 18.0)
	_lacet = lerpf(_lacet, _lacet_voulu, suit)
	_tangage = lerpf(_tangage, _tangage_voulu, suit)
	_place_camera(1.0 - exp(-delta * 3.0))
	_adapte(delta)


func _geste(delta: float) -> void:
	if _mode != "caresse":
		chat.relache(delta)
	if _mode == "caresse":
		var o := camera.project_ray_origin(_ecran)
		var d := camera.project_ray_normal(_ecran)
		var t := chat.touche(o, d)
		if t.is_empty():
			_dernier_point = Vector3.INF
			chat.relache(delta)
			return
		var m: Vector3 = Vector3.ZERO if _dernier_point == Vector3.INF else t.point - _dernier_point
		_dernier_point = t.point
		chat.caresse(t.zone, t.point, m, delta)
		_t_vibre -= delta
		if chat.plaisir > 0.18 and _t_vibre < 0.0:
			_t_vibre = 0.12
			if _menu.vibrations:
				Input.vibrate_handheld(26, 0.10 + 0.22 * chat.plaisir)
	elif _mode == "plumeau":
		var plan := Plane(
			camera.global_basis.z, chat.global_position + camera.global_basis.z * 0.30
		)
		var p: Variant = plan.intersects_ray(
			camera.project_ray_origin(_ecran), camera.project_ray_normal(_ecran)
		)
		if p != null:
			_but_plumeau = p + Vector3(0, 0.05, 0)
			_but_plumeau = _but_plumeau.clamp(Vector3(-0.75, 0.15, -0.6), Vector3(0.75, 0.85, 0.75))


func _bouge_plumeau(delta: float) -> void:
	if not plumeau_actif:
		return
	var d := minf(delta, 0.033)
	_vit_plumeau += ((_but_plumeau - _pos_plumeau) * 70.0 - _vit_plumeau * 9.0) * d
	_pos_plumeau += _vit_plumeau * d
	plumeau.position = _pos_plumeau
	plumeau.rotation = Vector3(
		_vit_plumeau.z * 0.35, plumeau.rotation.y + d * 0.8, -_vit_plumeau.x * 0.35
	)
	chat.plumeau = _pos_plumeau - Vector3(0, 0.07, 0)


func _place_camera(k: float) -> void:
	var haut := 0.255
	if chat.etat in ["couche", "ventre"]:
		haut = 0.15
	var corps := chat.position * Vector3(0.75, 0, 0.6) + Vector3(0, haut, 0.02)
	# de près, on cadre son visage
	var pres := 1.0 - smoothstep(0.85, 1.6, _recul)
	_vise = _vise.lerp(corps.lerp(chat.visage(), pres * 0.85), k * 0.6)
	_recul = lerpf(_recul, _recul_voulu, k)
	var dir := Vector3(sin(_lacet) * cos(_tangage), sin(_tangage), cos(_lacet) * cos(_tangage))
	camera.look_at_from_position(_vise + dir * _recul, _vise)
	met_au_point()


## Netteté sur Wisti, fond flou, et ombre douce sous lui.
func met_au_point() -> void:
	var d := camera.global_position.distance_to(chat.visage())
	_flou.dof_blur_far_distance = d + 0.28
	_flou.dof_blur_far_transition = 0.5 + d * 0.9
	piece.assombrit(chat.boules())


func _sur_content(p: Vector3) -> void:
	if not _etincelles.emitting:
		_etincelles.position = p + camera.global_basis.z * 0.05
		_etincelles.restart()


## Allège l'image dès que le téléphone peine, et garde le réglage trouvé pour la fois suivante.
## Une image par battement de l'écran, ou une sur deux s'il est très rapide : c'est la régularité
## qui rend le mouvement fluide.
func _regle_cadence() -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz < 50.0:
		hz = 60.0
		Engine.max_fps = 60
	elif hz > 100.0:
		hz *= 0.5
		Engine.max_fps = roundi(hz)
	else:
		Engine.max_fps = 0  # l'écran donne déjà le rythme ; un second limiteur ferait des à-coups
	_cadence = hz


func _adapte(delta: float) -> void:
	_t_images += delta
	_images += 1
	# au début on juge vite ; ensuite, sans se presser
	if _t_images < (1.0 if _essais < 8 else 3.0):
		return
	var ips := _images / _t_images
	_t_images = 0.0
	_images = 0
	_essais += 1
	if _essais == 1:
		return  # la première seconde sert à charger, elle ne compte pas
	# sur un écran rapide on vise plus haut, mais jamais au prix d'une image grossière
	var assez := _cadence * 0.84 if _finesse > 3 else minf(50.0, _cadence * 0.84)
	if ips < assez and _finesse > 0:
		_plafond = _finesse - 1
		regle_qualite(_finesse - (2 if ips < 30.0 and _finesse > 1 else 1))
	elif ips > _cadence * 0.96 and _finesse < _plafond:
		regle_qualite(_finesse + 1)


## De 0 (téléphone modeste) à 6 (tout) : voir ETAGES.
func regle_qualite(niveau: int) -> void:
	_finesse = clampi(niveau, 0, ETAGES.size() - 1)
	var e: Array = ETAGES[_finesse]
	chat.pelage(e[0], e[1])
	piece.qualite(_finesse)
	_flou.dof_blur_far_enabled = e[4]
	var vue := get_viewport()
	vue.msaa_3d = Viewport.MSAA_4X if e[3] == 4 else Viewport.MSAA_2X
	# les écrans très fins n'ont pas besoin de tous leurs points pour la 3D
	vue.scaling_3d_scale = clampf(float(e[2]) / maxf(1.0, get_window().size.x), 0.4, 1.0)
