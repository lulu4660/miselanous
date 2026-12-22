extends Node3D
## La pièce de Wisti : décor, lumière, caméra et gestes du joueur.

const CHEMIN := "user://wisti.cfg"

var chat: Chat
var camera: Camera3D
var plumeau: Node3D
var plumeau_actif := false

var _lacet := 0.0
var _tangage := 0.16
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
var _couches := 14
var _plafond := 18
var _etincelles: CPUParticles3D
var _bouton: Button
var _menu: Menu


func _ready() -> void:
	_lumiere()
	_decor()
	chat = Chat.new()
	add_child(chat)
	chat.rotation.y = 0.35
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.05
	camera.far = 12.0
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
	chat.qualite(_couches)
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


func _charge() -> void:
	var f := ConfigFile.new()
	if f.load(CHEMIN) == OK:
		chat.affection = clampf(float(f.get_value("wisti", "affection", 0.0)), 0.0, 100.0)
		_menu.son = bool(f.get_value("reglages", "son", true))
		_menu.vibrations = bool(f.get_value("reglages", "vibrations", true))
		_menu.applique()


func _sauve() -> void:
	if chat == null:
		return
	var f := ConfigFile.new()
	f.set_value("wisti", "affection", chat.affection)
	f.set_value("reglages", "son", _menu.son)
	f.set_value("reglages", "vibrations", _menu.vibrations)
	f.save(CHEMIN)


# ---------------------------------------------------------------- décor


func _lumiere() -> void:
	var e := Environment.new()
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.62, 0.66, 0.72)
	ciel.sky_horizon_color = Color(0.95, 0.80, 0.66)
	ciel.ground_bottom_color = Color(0.30, 0.20, 0.14)
	ciel.ground_horizon_color = Color(0.72, 0.52, 0.38)
	ciel.sun_angle_max = 0.0
	e.sky = Sky.new()
	e.sky.sky_material = ciel
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.30, 0.19, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.tonemap_white = 4.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	# soleil par la fenêtre, à gauche
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color(1.0, 0.91, 0.80)
	soleil.light_energy = 2.3
	soleil.shadow_enabled = true
	soleil.shadow_blur = 1.6
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soleil.directional_shadow_max_distance = 5.0
	add_child(soleil)
	soleil.look_at_from_position(Vector3(-2.2, 1.9, 1.7), Vector3.ZERO)
	# ciel doux par la fenêtre, puis lampe chaude derrière qui dessine le contour
	var fenetre := OmniLight3D.new()
	fenetre.position = Vector3(-0.9, 1.0, 1.3)
	fenetre.light_color = Color(0.86, 0.92, 1.0)
	fenetre.light_energy = 0.9
	fenetre.omni_range = 4.0
	add_child(fenetre)
	var lampe := OmniLight3D.new()
	lampe.position = Vector3(1.0, 0.85, -0.75)
	lampe.light_color = Color(1.0, 0.84, 0.68)
	lampe.light_energy = 1.1
	lampe.omni_range = 3.5
	add_child(lampe)


func _boite(taille: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = taille
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.position = pos
	mi.material_override = m
	add_child(mi)
	return mi


func _matiere(couleur: Color, rugueux := 0.9, texture := "", echelle := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = rugueux
	if texture != "":
		m.albedo_texture = load("res://textures/%s.png" % texture)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * echelle
	return m


func _decor() -> void:
	var sol := _matiere(Color(1, 1, 1), 0.45, "parquet", 0.9)
	_boite(Vector3(7, 0.1, 7), Vector3(0, -0.05, 0), sol)
	var mur := _matiere(Color(0.80, 0.50, 0.36), 0.95, "platre", 0.6)
	_boite(Vector3(7, 3.4, 0.1), Vector3(0, 1.7, -1.35), mur)
	var blanc := _matiere(Color(0.93, 0.89, 0.82), 0.6)
	_boite(Vector3(7, 0.13, 0.025), Vector3(0, 0.065, -1.29), blanc)
	_boite(Vector3(7, 0.02, 0.035), Vector3(0, 0.135, -1.285), blanc)
	# montants de fenêtre hors champ : ils découpent le soleil au sol
	for x in [-0.62, 0.0, 0.62]:
		var o := _boite(Vector3(0.05, 2.6, 0.05), Vector3(-1.75 + x * 0.6, 1.6, 1.35 + x), blanc)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# tapis
	var plan := PlaneMesh.new()
	plan.size = Vector2(1.8, 1.52)
	plan.subdivide_width = 40
	plan.subdivide_depth = 34
	var tapis := MeshInstance3D.new()
	tapis.mesh = plan
	tapis.position = Vector3(0, 0.002, -0.02)
	tapis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var precedent: ShaderMaterial = null
	for i in 9:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/tapis.gdshader")
		m.set_shader_parameter("brins", load("res://textures/brins.png"))
		m.set_shader_parameter("couche", i / 8.0)
		if precedent:
			precedent.next_pass = m
		else:
			tapis.material_override = m
		precedent = m
	add_child(tapis)
	_coussin()


func _coussin() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	for face in [1.0, -1.0]:
		var base := 0 if face > 0 else (n + 1) * (n + 1)
		for j in n + 1:
			for i in n + 1:
				var u := i / float(n) * 2.0 - 1.0
				var v := j / float(n) * 2.0 - 1.0
				var gonfle := pow(maxf(0.0, (1 - u * u) * (1 - v * v)), 0.42) * 0.085
				var creux := 1.0 - 0.07 * (1.0 - u * u) * absf(v) - 0.0
				var creux2 := 1.0 - 0.07 * (1.0 - v * v) * absf(u)
				gonfle += 0.004 * sin(u * 9.0 + v * 4.0) * (1 - u * u) * (1 - v * v)
				st.set_uv(Vector2(u, v) * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(Vector3(u * 0.23 * creux2, v * 0.23 * creux, face * gonfle))
		for j in n:
			for i in n:
				var a := base + j * (n + 1) + i
				var q := [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]
				if face < 0:
					q.reverse()
				for k in q:
					st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/coussin.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = Vector3(-0.52, 0.225, -1.10)
	mi.rotation = Vector3(-0.30, 0.22, 0.05)
	add_child(mi)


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
	f.material_override = _matiere(Color(0.9, 0.86, 0.78))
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
			_lacet = clampf(_lacet - e.relative.x * 0.0032, -1.25, 1.25)
			_tangage = clampf(_tangage + e.relative.y * 0.0022, 0.03, 0.85)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_recul_voulu = maxf(0.75, _recul_voulu * 0.93)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_recul_voulu = minf(2.4, _recul_voulu * 1.07)


func _debut(p: Vector2) -> void:
	_ecran = p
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


func _sur_content(p: Vector3) -> void:
	if not _etincelles.emitting:
		_etincelles.position = p + camera.global_basis.z * 0.05
		_etincelles.restart()


## Allège l'image si le téléphone peine : d'abord la finesse, puis le nombre de couches de poils.
func _adapte(delta: float) -> void:
	_t_images += delta
	_images += 1
	if _t_images < 2.0:
		return
	var ips := _images / _t_images
	_t_images = 0.0
	_images = 0
	var vue := get_viewport()
	if ips < 42.0:
		_plafond = maxi(8, _couches - 1)
		if vue.scaling_3d_scale > 0.75:
			vue.scaling_3d_scale -= 0.125
		elif _couches > 8:
			_couches = maxi(8, _couches - 3)
			chat.qualite(_couches)
	elif ips > 56.0 and _couches < _plafond:
		_couches += 1
		chat.qualite(_couches)
