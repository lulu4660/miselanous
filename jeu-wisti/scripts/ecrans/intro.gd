class_name Intro
extends CanvasLayer
## La première chose qu'on voit : deux chatons trottent sur le chemin, passent la chatière, et nous
## regardent par la fenêtre. La toute première fois, cette maison est le refuge ; après, c'est chez
## toi. Pendant ce temps, tout le jeu se prépare derrière le dessin, sans que rien ne saute.
## Ni Wisti ni Bibou ici : on ne les découvre qu'au refuge. Le paysage est peint par
## atelier/ecrans/intro.py, les chatons, l'enseigne et le papillon par atelier/ecrans/chatons.py.

const L := 1080.0  ## la largeur du dessin ; les hauteurs se comptent depuis le chemin
const SOL := 500.0  ## du chemin au bas de l'écran
const FEUILLE := 1620.0  ## la largeur d'une couche qui tourne
const VITE := 330.0  ## leur pas : aucune patte ne glisse
const PAS := Vector2(440, 330)
const IMAGES := 16  ## pour un trot entier
const GROS := 1.05
const CADENCE := VITE / (2.0 * 61.5 * GROS) * IMAGES  ## 61.5 : FOULEE (chatons.py)
const EUX: Array[String] = ["roux", "tricolore"]
const ENSEIGNE := Rect2(945, -1092, 470, 147)  ## sous la gouttière, au-dessus de la fenêtre
const PORTE := 508.0  ## où est la chatière dans la façade, et la fenêtre
const FENETRE := Rect2(960, 500, 440, 490)
const FACADE := 1390.0  ## du haut de la façade au chemin
const LONG := 0.6  ## le temps du chemin, avant que la maison arrive
## Les couleurs de chaque moment : le ciel en trois, la teinte des choses, l'air au loin, l'astre.
const MOMENTS := {
	"matin":
	{
		ciel = ["8fb6de", "f3cfc4", "ffe6bf"],
		teinte = Vector3(1.0, 0.93, 0.87),
		brume = "f6dccf",
		halo = "fff0cf",
		astre = Vector2(0.80, 0.42),
		lampes = 0.1,
		etoiles = 0.0
	},
	"jour":
	{
		ciel = ["5a9fe0", "a3d2f2", "e6f3ee"],
		teinte = Vector3.ONE,
		brume = "cfe4ee",
		halo = "fffbe6",
		astre = Vector2(0.76, 0.17),
		lampes = 0.0,
		etoiles = 0.0
	},
	"or":
	{
		ciel = ["6f9fd0", "f7cf9c", "ffdc94"],
		teinte = Vector3(1.0, 0.86, 0.68),
		brume = "fbd3a0",
		halo = "fff2c4",
		astre = Vector2(0.22, 0.38),
		lampes = 0.25,
		etoiles = 0.0
	},
	"soir":
	{
		ciel = ["3d4a86", "c07c98", "f6b183"],
		teinte = Vector3(0.74, 0.62, 0.74),
		brume = "b98799",
		halo = "ffd0a0",
		astre = Vector2(0.18, 0.50),
		lampes = 0.9,
		etoiles = 0.25
	},
	"nuit":
	{
		ciel = ["0f1737", "26376a", "4c6797"],
		teinte = Vector3(0.36, 0.45, 0.70),
		brume = "31497a",
		halo = "8fa6d6",
		astre = Vector2(0.76, 0.15),
		lampes = 1.0,
		etoiles = 1.0
	},
}

static var ici: Intro  ## tant qu'elle est là

var salon: Node3D
var pret := false  ## le jeu est prêt, derrière

var _feuille := Control.new()  ## tout le dessin : on s'approche de la fenêtre en l'agrandissant
var _taille := Vector2(L, 2410)
var _ciel := ColorRect.new()
var _nuit: ColorRect
var _couches: Array[Dictionary] = []
var _maison := Control.new()
var _dedans: TextureRect
var _battant: TextureRect
var _passage := Control.new()  ## ce qui est au-delà de la chatière ne se voit plus
var _eux: Array[Dictionary] = []
var _tetes: Array[TextureRect] = []
var _lueurs: Array[TextureRect] = []
var _mots: Label
var _suite := ""  ## ce qu'on lit une fois la maison là
var _papillon: TextureRect
var _premiere := false  ## personne n'a encore joué : c'est au refuge qu'ils vont
var _pas: Array[TextureRect] = []
var _vue := 0.0  ## de combien on a avancé
var _file := VITE
var _t := 0.0
var _facade := INF  ## où est la maison, sur le chemin
var _claque := 0.0  ## la chatière se balance
var _claque_v := 0.0
var _etape := "chemin"
var _t_etape := 0.0
var _presse := false  ## on a touché : on ne traîne pas
var _avance := 0.0  ## où en est le chargement
var _son: AudioStreamPlayer
var _comment := SubViewport.UPDATE_WHEN_VISIBLE  ## comment la pièce se dessine, une fois visible


## Vrai pour le jeu lui-même ; un essai, lui, installe le salon où il veut.
static func vrai(s: Node) -> bool:
	return is_instance_valid(ici) or s.get_tree().current_scene == s


func _init() -> void:
	layer = 100
	ici = self


func _ready() -> void:
	_taille = get_viewport().get_visible_rect().size
	_dessine()
	_charge()


func _exit_tree() -> void:
	ici = null


# ---------------------------------------------------------------- le chargement


## Tout se lit sur d'autres cœurs ; puis la maison s'installe morceau par morceau.
func _charge() -> void:
	const SCENE := "res://salon.tscn"
	for i in 3:
		await get_tree().process_frame
	ResourceLoader.load_threaded_request(SCENE)
	var fini := 0
	while fini < Reserve.FICHIERS.size() + 1:
		await get_tree().process_frame
		fini = 0
		for f: String in Reserve.FICHIERS + [SCENE]:
			fini += int(ResourceLoader.load_threaded_get_status(f) != 1)
		_avance = 0.45 * fini / (Reserve.FICHIERS.size() + 1)
	salon = ResourceLoader.load_threaded_get(SCENE).instantiate()
	salon.process_mode = Node.PROCESS_MODE_DISABLED
	salon.installe.connect(_s_eclaire, CONNECT_ONE_SHOT)
	get_tree().root.add_child(salon)
	get_tree().current_scene = salon
	_avance = maxf(_avance, 0.5)


## Un pas de plus dans l'installation : le dessin a le temps de bouger entre deux.
func souffle() -> void:
	_avance = minf(_avance + 0.05, 0.8)
	await get_tree().process_frame


## La lumière de la pièce se calcule, et les premières images, toujours lentes, se dessinent.
func _s_eclaire() -> void:
	salon.process_mode = Node.PROCESS_MODE_INHERIT
	var vue: SubViewport = salon.ui.vue
	_comment = vue.render_target_update_mode
	for i in 240:
		if i == 8:  # vue une première fois, la pièce se repose : tout le téléphone est au dessin
			vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
		await get_tree().process_frame
		_avance = maxf(_avance, 0.8 + 0.2 * salon.piece.rayons.faites / float(Rayons.PASSES))
		if i > 10 and not salon.piece.rayons.marche:
			break
	vue.render_target_update_mode = _comment
	for i in 4:
		await get_tree().process_frame
	vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	pret = true
	_avance = 1.0


# ---------------------------------------------------------------- le dessin


func _dessine() -> void:
	_feuille.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feuille.mouse_filter = Control.MOUSE_FILTER_STOP
	_feuille.gui_input.connect(_touche)
	add_child(_feuille)
	var m := _heure()
	_ciel.material = _matiere("intro_ciel", {taille = _taille})
	for nom: String in ["haut", "milieu", "bas", "halo", "astre", "etoiles"]:
		_ciel.material.set_shader_parameter(nom, m[nom])
	_ciel.size = _taille
	_ciel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feuille.add_child(_ciel)
	var sol := _taille.y - SOL
	_astre(m)
	var nue := _image("nuages", Vector2(0, sol - 1470), m, 0.10 + 0.55 * m.etoiles)
	nue.modulate.a = 0.92 - 0.55 * m.etoiles
	_couches.append({quoi = nue, vite = 0.05, large = 1024.0, seul = true})
	_couche("lointain", 900.0, 0.12, 0.0, 0.42, m)
	_couche("milieu", 960.0, 0.35, 0.0, 0.10, m)
	_couche("pres", 650.0, 1.0, 0.0, 0.0, m)
	_maison.visible = false
	_maison.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feuille.add_child(_maison)
	_facade_et_fenetre(m)
	_passage.clip_contents = true
	_passage.size = _taille
	_passage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feuille.add_child(_passage)
	_marcheurs(m)
	_papillon = _image("papillon", Vector2(300, sol - 700.0), m, 0.0)
	var ailes := AtlasTexture.new()
	ailes.atlas = _papillon.texture
	ailes.region = Rect2(0, 0, 120, 120)
	_papillon.texture = ailes
	_papillon.size = Vector2(120, 120)
	_papillon.pivot_offset = Vector2(60, 60)
	_papillon.visible = m.etoiles < 0.5  # la nuit, il dort
	_couche("cache", 118.0, 1.0, 0.004, 0.0, m)
	_couches[-1].seul = true
	_couche("devant", 20.0, 1.5, 0.006, 0.0, m)
	_brille(m)
	_mots = Ui.texte(_feuille, "", Rect2(0, _taille.y - 210, _taille.x, 80), 50, Color("fff6df"))
	_mots.text = "Tout au bout du chemin…" if _premiere else "On rentre à la maison…"
	_suite = "…il y a un refuge pour les chats." if _premiere else ""
	_mots.add_theme_color_override("font_outline_color", Color("23392f"))
	_mots.add_theme_constant_override("outline_size", 20)
	_mots.modulate.a = 0.0
	for i in 7:
		var ou := Rect2(_taille.x * 0.5 + (i - 3) * 62.0 - 21.0, _taille.y - 118.0, 42, 42)
		_pas.append(Ui.image(_feuille, "empreinte", ou))
		_pas[i].modulate = Color(1, 1, 1, 0)
		_pas[i].pivot_offset = Vector2(21, 21)
		_pas[i].rotation = PI * 0.5 + (0.16 if i % 2 else -0.16)
		_pas[i].position.y += 12.0 if i % 2 else -4.0
	_nuit = ColorRect.new()
	_nuit.material = _matiere("rideau", {taille = _taille, ouvert = 1.0})
	_nuit.size = _taille
	_nuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_nuit)
	var nuit := ColorRect.new()  # du noir de l'ouverture au dessin
	nuit.color = Color(0.086, 0.078, 0.102)
	nuit.size = _taille
	nuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nuit)
	var t := create_tween()
	t.tween_property(nuit, "color:a", 0.0, 0.5)
	t.tween_callback(nuit.queue_free)
	t.parallel().tween_property(_mots, "modulate:a", 1.0, 0.5).set_delay(0.3)
	_ambiance()


## Les couleurs de l'heure qu'il est ; au refuge, c'est toujours une belle fin d'après-midi.
func _heure() -> Dictionary:
	var f := ConfigFile.new()
	_premiere = Partie.lit(Partie.CHEMIN) == null and Partie.lit(Partie.SECOURS) == null
	if _premiere:
		Heure.choix = "or"
	elif f.load(Partie.CHEMIN) == OK:
		Heure.choix = f.get_value("reglages", "heure", "")
	var q := Heure.moment()
	var a: Dictionary = MOMENTS[q.de]
	var b: Dictionary = MOMENTS[q.vers]
	var k: float = q.k
	var m := {}
	for i in 3:
		m[["haut", "milieu", "bas"][i]] = Color(a.ciel[i]).lerp(Color(b.ciel[i]), k)
	for nom: String in ["brume", "halo"]:
		m[nom] = Color(a[nom]).lerp(Color(b[nom]), k)
	for nom: String in ["teinte", "lampes", "etoiles"]:
		m[nom] = lerp(a[nom], b[nom], k)
	m.astre = a.astre if k < 0.5 else b.astre
	return m


static func _matiere(nom: String, reglages: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % nom)
	for q: String in reglages:
		m.set_shader_parameter(q, reglages[q])
	return m


func _image(
	nom: String, ou: Vector2, m: Dictionary, loin := 0.0, dans: Control = null
) -> TextureRect:
	var i := TextureRect.new()
	i.texture = load("res://textures/intro/%s.png" % nom)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.material = _matiere("intro", {teinte = m.teinte, brume = m.brume, loin = loin})
	(dans if dans else _feuille).add_child(i)
	i.position = ou
	return i


## Une couche qui défile. haut : du sol à son bord d'en haut ; vite : combien elle suit nos pas.
func _couche(
	nom: String, haut: float, vite: float, vent: float, loin: float, m: Dictionary
) -> void:
	var i := _image(nom, Vector2(0, _taille.y - SOL - haut), m, loin)
	i.material.set_shader_parameter("vent", vent)
	var seul := i.texture.get_width() < FEUILLE
	if not seul:
		i.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		i.stretch_mode = TextureRect.STRETCH_TILE
		i.size.x = FEUILLE * ceilf(_taille.x / FEUILLE)
	_couches.append({quoi = i, vite = vite, large = FEUILLE, seul = seul})


func _astre(m: Dictionary) -> void:
	if m.etoiles > 0.5:
		var lune := Ui.image(
			_feuille, "lune", Rect2(m.astre * _taille - Vector2(130, 130), Vector2(260, 260))
		)
		lune.modulate = Color(1.0, 0.97, 0.88)
		return
	var g := Ui.image(
		_feuille, "lune", Rect2(m.astre * _taille - Vector2(95, 95), Vector2(190, 190))
	)
	g.texture = Ui.rond(95.0)
	g.modulate = Color(1.0, 0.97, 0.84, 0.95)


func _facade_et_fenetre(m: Dictionary) -> void:
	var haut := -FACADE
	_dedans = _image("dedans", Vector2(940, haut + 480), m, 0.0, _maison)
	_dedans.material.set_shader_parameter("lueur", 0.35 + 0.65 * m.lampes)
	var vitre := Control.new()  # on ne voit d'eux que ce que la fenêtre montre
	vitre.clip_contents = true
	vitre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitre.position = FENETRE.position + Vector2(0, haut)
	vitre.size = FENETRE.size
	_maison.add_child(vitre)
	for qui in EUX:
		var t := TextureRect.new()
		t.texture = load("res://textures/intro/assis_%s.png" % qui)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = t.texture.get_size() * 0.82
		t.position = Vector2(194.0 if qui == EUX[1] else 0.0, FENETRE.size.y + 20.0)
		t.material = _matiere("intro", {teinte = m.teinte.lerp(Vector3.ONE, 0.6 * m.lampes)})
		vitre.add_child(t)
		_tetes.append(t)
	_image("maison", Vector2(0, haut), m, 0.0, _maison)
	if _premiere:
		var pancarte := _image("enseigne", ENSEIGNE.position, m, 0.0, _maison)
		pancarte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pancarte.size = ENSEIGNE.size
	_battant = _image("battant", Vector2(PORTE - 98.0, -245.0), m, 0.0, _maison)
	_battant.pivot_offset = Vector2(98.0, 14.0)
	if m.lampes > 0.2:  # la lanterne et la fenêtre éclairent le mur
		for l: Array in [[Vector2(828, -737), 520.0, 0.55], [Vector2(1180, -535), 900.0, 0.50]]:
			var g := TextureRect.new()
			g.texture = _halo()
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.size = Vector2.ONE * l[1]
			g.position = l[0] - g.size * 0.5
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.modulate = Color(1.0, 0.72, 0.38, l[2] * m.lampes)
			g.material = CanvasItemMaterial.new()
			g.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_maison.add_child(g)
			_lueurs.append(g)


## Le jour, du pollen dans la lumière ; la nuit, des lucioles.
func _brille(m: Dictionary) -> void:
	var p := CPUParticles2D.new()
	p.texture = _halo()
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.position = Vector2(_taille.x * 0.5, _taille.y - SOL - 120.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(_taille.x * 0.6, 420.0)
	p.direction = Vector2(-1, -0.4)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 46.0
	p.angular_velocity_max = 0.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.05 + 0.16 * lerpf(0.55, 1.0, m.etoiles)
	var g := Gradient.new()
	var c := Color(1.0, 0.97, 0.80).lerp(Color(1.0, 0.86, 0.36), m.etoiles)
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray(
		[Color(c, 0.0), Color(c, 0.9), Color(c, 0.35), Color(c, 0.9), Color(c, 0.0)]
	)
	p.color_ramp = g
	p.material = CanvasItemMaterial.new()
	p.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_feuille.add_child(p)


static func _halo() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	g.colors = PackedColorArray(
		[Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)]
	)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _marcheurs(m: Dictionary) -> void:
	for q: Array in [[EUX[0], 160.0, 0.45], [EUX[1], 580.0, 0.0]]:
		var a := AtlasTexture.new()
		a.atlas = load("res://textures/intro/marche_%s.png" % q[0])
		var ombre := TextureRect.new()
		ombre.texture = _halo()
		ombre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ombre.size = Vector2(430, 46)
		ombre.modulate = Color(0.12, 0.10, 0.20, 0.62)
		ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_passage.add_child(ombre)
		var i := TextureRect.new()
		i.texture = a
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.size = PAS * GROS
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		i.pivot_offset = PAS * GROS * Vector2(0.62, 0.9)
		var clair: Vector3 = m.teinte.lerp(Vector3.ONE, 0.18)
		i.material = _matiere("intro", {teinte = clair, brume = m.brume, loin = 0.05 * m.etoiles})
		_passage.add_child(i)
		_eux.append({quoi = i, ombre = ombre, x = q[1], phase = q[2], dedans = false})


func _ambiance() -> void:
	var f := ConfigFile.new()
	if f.load(Partie.CHEMIN) == OK and not f.get_value("reglages", "son", true):
		return
	_son = AudioStreamPlayer.new()
	_son.stream = load("res://sons/%s.wav" % ("nuit" if Heure.nuit() > 0.5 else "dehors"))
	_son.volume_db = -34.0
	add_child(_son)
	_son.play()
	create_tween().tween_property(_son, "volume_db", -15.0, 1.2)


# ---------------------------------------------------------------- l'histoire


func _touche(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_presse = true


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # une image lente ne fait pas sauter le dessin
	_t += delta
	_t_etape += delta
	match _etape:
		"chemin":
			if _t > (LONG + 1.0 if _premiere else LONG):
				_facade = _vue + _taille.x + 40.0
				_maison.visible = true
				_va("arrive")
				_dit_la_suite()
		"arrive":
			# la chatière s'arrête à droite de l'écran ; on freine en douceur
			var reste := _facade + PORTE - _taille.x * 0.69 - _vue
			_file = minf(VITE, reste * 2.6)
			if reste < 4.0:
				_file = 0.0
			if _eux.all(func(c: Dictionary) -> bool: return c.dedans):
				_va("fenetre")
		"fenetre":
			var but := _facade + FENETRE.get_center().x - _taille.x * 0.5
			_vue = lerpf(_vue, but, 1.0 - exp(-delta * 3.2))
			_file = 0.0
			for i in _tetes.size():
				var k := smoothstep(0.25 + 0.35 * i, 0.85 + 0.35 * i, _t_etape)
				k = k + 0.06 * sin(k * PI)
				var haut := FENETRE.size.y - 330.0 + 14.0 * i
				_tetes[i].position.y = (
					lerpf(FENETRE.size.y + 20.0, haut, k) + 3.0 * sin(_t * 1.7 + i)
				)
			if pret and _t_etape > (0.9 if _presse else 2.0):
				_va("fin")
				_s_ouvre()
	if _presse and pret and _etape in ["chemin", "arrive"]:
		_va("fin")
		_s_ouvre()
	_vue += _file * delta
	_place(delta)


func _va(etape: String) -> void:
	_etape = etape
	_t_etape = 0.0


func _place(delta: float) -> void:
	for c in _couches:
		var i: TextureRect = c.quoi
		if c.seul and c.vite < 1.0:  # les nuages, qui dérivent aussi tout seuls
			i.position.x = fposmod(1130.0 - _vue * c.vite - _t * 7.0, _taille.x + 1100.0) - 1060.0
		elif c.seul:
			i.position.x = _facade + PORTE - 150.0 - _vue if _facade < INF else -9999.0
		else:
			i.material.set_shader_parameter("glisse", fposmod(_vue * c.vite / c.large, 1.0))
	var sol := _taille.y - SOL
	var trou := _facade + PORTE - _vue  # la chatière, à l'écran
	_maison.position = Vector2(_facade - _vue if _facade < INF else 9999.0, sol)
	_passage.size.x = trou + 34.0 if _facade < INF else _taille.x
	for c in _eux:
		_marche(c, delta, sol, trou)
	_volete(delta, sol)
	_balance(delta)
	for i in _lueurs.size():
		_lueurs[i].modulate.a *= 1.0 + 0.012 * sin(_t * (7.0 + 3.0 * i))
	for i in _pas.size():
		var voulu := 1.0 if _avance >= (i + 1) / float(_pas.size()) - 0.01 else 0.28
		_pas[i].modulate.a = move_toward(_pas[i].modulate.a, voulu * _mots.modulate.a, delta * 3.0)


## Il marche au pas du chemin ; à la chatière, il baisse la tête, pousse, et le voilà dedans.
func _marche(c: Dictionary, delta: float, sol: float, trou: float) -> void:
	if c.dedans:
		return
	c.x += (VITE - _file) * delta
	c.phase += delta * CADENCE / IMAGES
	var k := int(c.phase * IMAGES) % IMAGES
	c.quoi.texture.region = Rect2(Vector2(k % 4, k / 4) * PAS, PAS)
	var entre := smoothstep(trou - 330.0, trou - 40.0, c.x) if _facade < INF else 0.0
	c.quoi.position = Vector2(c.x - 240.0, sol - 268.0 + 6.0 * entre)
	c.quoi.scale = Vector2(1.0 - 0.06 * entre, 1.0 - 0.25 * entre)
	c.ombre.position = Vector2(c.x - 215.0, sol + 22.0)
	if _facade == INF:
		return
	if c.x > trou - 150.0 and not c.get("pousse", false):  # son nez touche le battant
		c.pousse = true
		_claque_v += 11.0
		_clac(1.0)
	if c.x > trou + 270.0:
		c.dedans = true
		c.quoi.visible = false
		c.ombre.visible = false


## Le papillon les précède, puis se pose au-dessus de la fenêtre et bat des ailes doucement.
func _volete(delta: float, sol: float) -> void:
	var but := Vector2(_eux[1].x + 150.0 + 70.0 * sin(_t * 1.3), sol - 560.0 + 60.0 * sin(_t * 2.1))
	var pose := _facade < INF and _file < 160.0
	if pose:
		but = _maison.position + Vector2(ENSEIGNE.end.x - 96.0, ENSEIGNE.position.y - 36.0)
		if not _premiere:
			but = _maison.position + Vector2(FENETRE.end.x - 60.0, FENETRE.end.y - FACADE - 46.0)
	var reste := but - _papillon.position
	_papillon.position += reste * (1.0 - exp(-delta * 2.6))
	var la := pose and reste.length() < 14.0
	if not la:
		_papillon.position.y += 5.0 * sin(_t * 17.0)
	var bat := fposmod(_t, 1.5) < 0.22 if la else fposmod(_t * 8.5, 1.0) < 0.5
	_papillon.texture.region.position.x = 120.0 if bat else 0.0
	_papillon.rotation = clampf(reste.x * 0.0012, -0.35, 0.35) if not la else 0.12


func _dit_la_suite() -> void:
	if _suite == "":
		return
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_property(_mots, "self_modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void: _mots.text = _suite)
	t.tween_property(_mots, "self_modulate:a", 1.0, 0.35)


func _balance(delta: float) -> void:
	var dehors := 0.0
	for c in _eux:
		if c.get("pousse", false) and not c.dedans:
			dehors = 0.95
	_claque_v += (dehors - _claque) * 160.0 * delta - _claque_v * 5.0 * delta
	_claque += _claque_v * delta
	_battant.scale.y = cos(clampf(_claque, -1.2, 1.2))
	var ombre := 1.0 - 0.45 * absf(sin(_claque))
	_battant.modulate = Color(ombre, ombre, ombre)


func _clac(force: float) -> void:
	if _son == null:
		return
	var v := AudioStreamPlayer.new()
	v.stream = load("res://sons/v_carton%d.wav" % (randi() % 3))
	v.volume_db = -14.0 + linear_to_db(force)
	v.pitch_scale = randf_range(1.35, 1.5)
	add_child(v)
	v.play()
	v.finished.connect(v.queue_free)


## On s'approche de la fenêtre ; elle se referme en tête de chat, et se rouvre à l'intérieur.
func _s_ouvre() -> void:
	var ou := Vector2(0.5, 0.52)
	if _facade < INF and _maison.visible:
		ou = (_maison.position + FENETRE.get_center() + Vector2(0, 60.0 - FACADE)) / _taille
		ou = ou.clamp(Vector2(0.15, 0.2), Vector2(0.85, 0.8))
	_nuit.material.set_shader_parameter("centre", ou)
	_feuille.pivot_offset = ou * _taille
	var t := create_tween()
	(
		t
		. tween_property(_feuille, "scale", Vector2.ONE * 1.5, 0.75)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	t.parallel().tween_method(_ouvert, 1.0, 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_IN
	)
	if _son:
		t.parallel().tween_property(_son, "volume_db", -40.0, 0.75)
	await t.finished
	salon.ui.vue.render_target_update_mode = _comment
	salon.ui.leve_le_rideau()
	queue_free()


func _ouvert(k: float) -> void:
	_nuit.material.set_shader_parameter("ouvert", k)
