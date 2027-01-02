class_name Lumieres
extends Node3D
## La lumière de la maison, à toute heure : le soleil par les fenêtres, la lune, les lampes, l'air
## doré. Ce qui rebondit d'un mur à l'autre se calcule en direct (maison/rayons.gd) ; ici, on passe
## d'un moment à l'autre, et l'on dit à chacun d'où vient la lumière.

const GRILLE := 14  ## les voiles d'air, en petits carreaux : ce qui varie doucement s'y calcule
const VOILES := 9
## Chaque moment : vers où va le soleil (ou la lune), sa couleur, le ciel vu par les vitres,
## les lampes, l'éclat du jardin, la terrasse à l'ombre et au soleil, l'air où l'on voit les rayons.
const MOMENTS := {
	"matin":
	{
		vers = Vector3(1.0, -0.62, -0.25),
		couleur = Vector3(1.42, 0.93, 0.58),
		ciel = Vector3(5.2, 5.1, 5.6),
		lampes = 0.0,
		jardin = 1.62,
		ombre = Vector3(0.95, 0.92, 1.02),
		plein = Vector3(1.40, 1.30, 1.20),
		air = 0.042,
	},
	"jour":
	{
		vers = Vector3(0.30, -0.95, 0.95),
		couleur = Vector3(1.54, 1.38, 1.08),
		ciel = Vector3(7.2, 7.5, 7.8),
		lampes = 0.0,
		jardin = 1.85,
		ombre = Vector3(0.78, 0.86, 1.02),
		plein = Vector3(1.85, 1.78, 1.62),
		air = 0.022,
	},
	"or":
	{
		vers = Vector3(0.52, -0.60, 1.0),
		couleur = Vector3(1.56, 1.00, 0.50),
		ciel = Vector3(5.2, 5.6, 6.2),
		lampes = 0.0,
		jardin = 1.5,
		ombre = Vector3(0.62, 0.66, 0.92),
		plein = Vector3(1.55, 1.42, 1.18),
		air = 0.040,
	},
	"soir":
	{
		vers = Vector3(0.52, -0.60, 1.0),
		couleur = Vector3.ZERO,
		ciel = Vector3(2.4, 1.75, 2.9),
		lampes = 0.92,
		jardin = 0.95,
		ombre = Vector3(0.62, 0.55, 0.78),
		plein = Vector3(0.62, 0.55, 0.78),
		air = 0.0,
	},
	"nuit":
	{
		vers = Vector3(0.52, -0.60, 1.0),
		couleur = Vector3(0.055, 0.085, 0.150),
		ciel = Vector3(0.33, 0.52, 1.0),
		lampes = 1.0,
		jardin = 0.55,
		ombre = Vector3(0.20, 0.24, 0.40),
		plein = Vector3(0.46, 0.58, 0.86),
		air = 0.16,
	},
	"noire":  # la nuit, et quelqu'un a éteint
	{
		vers = Vector3(0.52, -0.60, 1.0),
		couleur = Vector3(0.078, 0.118, 0.200),
		ciel = Vector3(0.42, 0.66, 1.25),
		lampes = 0.0,
		jardin = 0.66,
		ombre = Vector3(0.24, 0.29, 0.48),
		plein = Vector3(0.55, 0.70, 1.02),
		air = 0.20,
	},
}
const CIEL := Vector3(2.5, 2.85, 3.3)  ## ce qu'envoie le ciel par une vitre, en fin d'après-midi
const CIELS := {  ## et aux autres moments
	"matin": Vector3(0.98, 0.86, 0.86),
	"jour": Vector3(1.42, 1.34, 1.22),
	"or": Vector3(1.0, 1.0, 1.0),
	"soir": Vector3(0.36, 0.25, 0.40),
	"nuit": Vector3(0.050, 0.075, 0.135),
	"noire": Vector3(0.074, 0.108, 0.185),
}
const REBOND := 2.86  ## ce que vaut le soleil pour les rayons
const LAMPE := 5.16  ## ce qu'une lampe envoie sur un chat à un mètre, pour une ampoule de 1
const TOUTES := 4  ## les vitres où le soleil peut entrer à la fois
const AILLEURS := Vector3(0, -99, 0)  ## la place d'un chat qui n'est pas là

const NUITS := ["nuit", "noire"]
const REBONDS := Vector3(1.44, 1.51, 1.70)  ## celui des ombreurs (rayons/lecture.gdshaderinc)
## Au jardin : comme l'œil s'ouvre, et ce que le ciel éclaire (le jour, le soleil en fait plus).
const AU_JARDIN := {
	"matin": Vector2(0.74, 0.40),
	"jour": Vector2(0.64, 0.40),
	"or": Vector2(0.72, 0.40),
	"soir": Vector2(1.10, 0.66),
	"nuit": Vector2(1.26, 0.80),
	"noire": Vector2(1.90, 0.66),
}
const CREPUSCULE := Vector3(0.74, 0.27, 0.17)  ## dehors, le soir, le dernier soleil est encore là
const OMBRES := [4.5, 11.0]  ## jusqu'où l'on voit les ombres : dans la maison, au jardin (m)

static var _oeil: Environment  ## ce que voit la caméra
static var dehors := Callable()  ## en promenade, c'est le quartier qui sait
static var vers := Vector3(0.52, -0.60, 1.0)  ## où va le soleil, en ce moment
static var force := 1.0  ## et ce qu'il vaut : 1 en fin d'après-midi, presque rien la nuit
static var _ouvertes: Array[Dictionary] = []  ## les vitres par où il entre
static var _bornes := Rect2(-2.4, -2.0, 4.8, 4.6)
static var _au_jardin: Salle  ## si l'on est dehors, chez nous
static var _tache := Vector3.INF  ## là, un coin de soleil au jardin

var maintenant := {}  ## le moment affiché : {de, vers, k}

var source := Vector4(0, 2.4, 0, 0.3)  ## la fenêtre ou la lampe la plus forte, et sa demi-largeur

var _rais := Rais.new()
var _soleil: DirectionalLight3D
var _rayons: Node3D
var _avec_rayons := true  ## ce téléphone peut les dessiner
var _voiles: Array[MeshInstance3D] = []
var _air: ShaderMaterial
var _pose := 1.06
var _eblouit := 1.0  ## les yeux s'habituent : trop clair en sortant, trop sombre en rentrant
var _env: Environment
var _vus := false
var _vus_le_soir := false
var _maitre := -1  ## celle qui fait de vraies ombres : son rang dans _lampes
var _ombree := {}
var _abat_jour := AbatJour.new()
var _lueurs: Lueurs
var _lucioles: Lueurs
var _ciel_vu := Vector3.ZERO  ## ce qu'on a dit aux ombreurs, avant toute fête
var _jour := Vector3.ZERO
var _salle: Salle
var _lampes: Array[Dictionary] = []
var _tetes := PackedVector3Array([AILLEURS, AILLEURS])
var _corps := PackedVector3Array([AILLEURS, AILLEURS])


func _ready() -> void:
	_ambiance()
	_soleil = DirectionalLight3D.new()
	_soleil.shadow_enabled = true
	_soleil.shadow_bias = 0.03  # l'ombre part de la patte, pas à côté
	_soleil.shadow_normal_bias = 1.0
	_soleil.shadow_blur = 1.0
	_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_soleil.directional_shadow_max_distance = 4.5
	add_child(_soleil)
	add_child(_rais)
	add_child(_abat_jour)
	_fait_rayons()
	_place_les_lucioles()


func _ambiance() -> void:
	_env = Environment.new()
	var ciel := PanoramaSkyMaterial.new()
	ciel.panorama = load("res://decor/salon.hdr")
	_env.sky = Sky.new()
	_env.sky.sky_material = ciel
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.93, 0.87, 0.76)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(1.0, 0.92, 0.84)
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_oeil = _env
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = _pose
	_env.tonemap_agx_contrast = 1.5
	_env.glow_enabled = true
	_env.glow_intensity = 0.62
	_env.glow_strength = 1.05
	_env.glow_bloom = 0.008
	_env.glow_hdr_threshold = 1.02
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.20
	_env.adjustment_color_correction = _pellicule()
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


## Ce que vaut une chose en ce moment, entre deux moments de la journée.
static func entre(m: Dictionary, quoi: String) -> Variant:
	return lerp(MOMENTS[m.de][quoi], MOMENTS[m.vers][quoi], m.k)


## Ce qu'il y a de ces moments-là dans l'heure qu'il est, de 0 à 1.
static func part(m: Dictionary, moments: Array) -> float:
	return lerpf(float(m.de in moments), float(m.vers in moments), m.k)


## Le ciel est couvert : 0, le grand beau temps ; 1, plus un coin de bleu.
static func couvert(m: Dictionary) -> float:
	return m.get("temps", Vector4.ZERO).x


## Une couleur sous les nuages : elle perd son or et son bleu.
static func grise(c: Vector3, g: float) -> Vector3:
	var l := c.dot(Vector3(0.3, 0.59, 0.11))
	return c.lerp(Vector3(0.95, 1.0, 1.10) * l * 0.82, g * 0.88)


## Le soleil ne glisse pas d'une fenêtre à l'autre : un nuage passe, et il est ailleurs.
static func soleil_de(m: Dictionary) -> Array:
	var ici: String = m.de if m.k < 0.5 else m.vers
	var fort := 1.0
	if m.de != m.vers:
		fort = smoothstep(0.5, 0.06, m.k) if m.k < 0.5 else smoothstep(0.5, 0.94, m.k)
	fort *= 1.0 - couvert(m)
	return [MOMENTS[ici].vers, MOMENTS[ici].couleur * fort]


## La pièce a changé : ses vitres, ses lampes.
func habite(salle: Salle) -> void:
	_salle = salle
	_bornes = salle.bornes
	_lampes = salle.lampes()
	var dedans := _au_jardin == null
	_au_jardin = salle if salle.a_ciel_ouvert() else null
	_soleil.directional_shadow_max_distance = OMBRES[int(_au_jardin != null)]
	if dedans != (_au_jardin == null):
		_s_habitue(1.55 if dedans else 0.66)
		_place_les_lucioles()
	if _lueurs:
		_lueurs.queue_free()
	_lueurs = Lueurs.de(salle)
	add_child(_lueurs)
	_vus = false
	_vus_le_soir = false


## On promène un meuble.
func bouge() -> void:
	_abat_jour.suit()


## Derrière les vitres, ou tout autour de nous.
func _place_les_lucioles() -> void:
	if _lucioles:
		_lucioles.queue_free()
	if _au_jardin:
		var t := _bornes.size
		var c := _bornes.get_center()
		_lucioles = Lueurs.lucioles(46, Vector3(c.x, 0.8, c.y - 0.6), Vector3(t.x, 1.3, t.y))
	else:
		_lucioles = Lueurs.lucioles(16, Vector3(-1.1, 0.75, -3.1), Vector3(2.6, 1.1, 1.5))
	add_child(_lucioles)


## Le soleil tourne avec la maison : il cherche d'abord sa vitre habituelle (la gauche le matin, le
## fond ensuite), et sinon la première où il peut entrer. Par une fenêtre à appui, il tombe plus
## droit : sa tache reste au milieu de la pièce, là où l'on regarde.
func _par_ou(d: Vector3) -> Vector3:
	var murs := {}
	for v in _salle.vitres():
		murs[v.m] = minf(murs.get(v.m, INF), v.bas)
	for quart: int in [0, 1, 3, 2]:
		var q := d.rotated(Vector3.UP, quart * PI / 2.0)
		for k: int in murs:
			if q.dot(Salle.VERS[k]) > 0.45:
				var droit := 0.62 if murs[k] > 0.4 else 1.0
				return Vector3(q.x * droit, q.y, q.z * droit)
	return d


## Règle tout : le soleil, le ciel des vitres, les lampes. Rend ce que les rayons doivent savoir.
func eclaire(m: Dictionary) -> Dictionary:
	maintenant = m
	var s := soleil_de(m)
	var couleur: Vector3 = s[1]
	if _au_jardin:
		couleur += CREPUSCULE * part(m, ["soir"]) * (1.0 - couvert(m))
	force = clampf(couleur.dot(Vector3(0.3, 0.59, 0.11)) / 0.783, 0.0, 1.3)
	var la: Vector3 = s[0] if _au_jardin else _par_ou(s[0])
	if la != vers or not _vus:
		vers = la
		_ouvre_les_vitres()
		_tourne_rayons()
	_soleil.visible = couleur.length() > 0.004 and (_au_jardin != null or not _ouvertes.is_empty())
	if _soleil.visible:
		var fort := maxf(couleur.x, maxf(couleur.y, couleur.z))
		var c := couleur / fort
		_soleil.light_color = Color(c.x, c.y, c.z).linear_to_srgb()
		_soleil.light_energy = 9.0 / PI * fort
		_soleil.look_at_from_position(-vers, Vector3.ZERO)
	_air.set_shader_parameter("bord", 0.40 if _au_jardin else 0.08)
	var air: float = entre(m, "air") * 1.7
	if _au_jardin:
		air = lerpf(
			entre(m, "air") * 2.8 + 0.20 * part(m, ["soir"]), entre(m, "air"), part(m, NUITS)
		)
	_air.set_shader_parameter("force", air * (1.0 - couvert(m)))
	_montre_rayons()
	_pose = 1.06 * lerpf(1.0, 1.45, part(m, ["noire"]))  # l'œil s'habitue au noir
	var ouvre: Vector2 = AU_JARDIN[m.de].lerp(AU_JARDIN[m.vers], m.k)
	ouvre.y = lerpf(ouvre.y, 0.80, couvert(m))  # plus de soleil : le ciel gris éclaire tout
	if _au_jardin:
		_pose = ouvre.x * _sous_les_nuages(m)
	_previent_les_chats(_pose)
	_env.tonemap_exposure = _pose * _eblouit
	var allumees: float = entre(m, "lampes")
	var ciel := grise(CIELS[m.de].lerp(CIELS[m.vers], m.k), couvert(m))
	_env.ambient_light_energy = clampf(ciel.y * 0.5 + allumees * 0.25, 0.05, 0.7)
	_env.background_energy_multiplier = clampf(ciel.y + allumees * 0.25, 0.10, 1.0)
	_lueurs.force = allumees
	for l in _salle.meubles:
		l.allume(allumees)
	_lucioles.force = (1.0 if m.de in NUITS else 0.0) * (1.0 - m.k)
	if m.vers in NUITS:
		_lucioles.force += m.k
	_dit_aux_ombreurs(m, couleur, allumees)
	RenderingServer.global_shader_parameter_set("plein_air", 1.0 if _au_jardin else 0.0)
	if not _au_jardin:
		return _pour_les_rayons(CIEL * ciel, couleur, allumees)
	_tache = _au_plus_chaud()
	return _pour_les_rayons(_sous_le_ciel(m, allumees) * ouvre.y / REBONDS, couleur, allumees)


## Dehors, sous les nuages, l'œil s'ouvre davantage ; et l'herbe mouillée est plus sombre.
static func _sous_les_nuages(m: Dictionary) -> float:
	var eau: Vector4 = m.get("temps", Vector4.ZERO)
	return (
		1.0
		+ (0.22 * couvert(m) + 0.24 * eau.y * (1.0 - eau.w) + 0.60 * eau.w) * (1.0 - part(m, NUITS))
	)


## En promenade, d'où qu'on parte : le soleil ne brûle pas les dalles, la nuit reste lisible.
static func regarde_dehors(m: Dictionary) -> void:
	if _oeil:
		_oeil.tonemap_exposure = lerpf(
			0.84 * _sous_les_nuages(m), 1.16 + 0.34 * couvert(m), part(m, NUITS)
		)
		_previent_les_chats(_oeil.tonemap_exposure)


## L'œil qui s'ouvre dans le noir ne délave pas la robe d'un chat noir.
static func _previent_les_chats(ouvert: float) -> void:
	RenderingServer.global_shader_parameter_set("robe_au_noir", minf(1.0, 1.06 / ouvert))


## Dehors, le même ciel qu'en promenade. Rend ce qu'il envoie.
func _sous_le_ciel(m: Dictionary, allumees: float) -> Vector3:
	var h := HeureDehors.new(m)
	if m.de in NUITS or m.vers in NUITS:  # lampes éteintes ou non, c'est la même nuit
		h.moment = m.merged({de = _nuit(m.de), vers = _nuit(m.vers)}, true)
	_au_jardin.jardin.dit(h, allumees)
	for g: String in ["jour_dehors", "or_dehors", "air_dehors"]:
		RenderingServer.global_shader_parameter_set(
			g, h.vaut(g.get_slice("_", 0).replace("or", "soleil"))
		)
	RenderingServer.global_shader_parameter_set("reverberes", 0.0)
	_jour = h.vaut("jour")
	return _jour


## Un feu d'artifice : ce qui se voit du ciel, dans leurs yeux et dans l'herbe, en prend la couleur.
func luit(c: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("ciel_vu", _ciel_vu + c * 6.0)
	if _au_jardin:
		RenderingServer.global_shader_parameter_set("jour_dehors", _jour + c * 0.55)


static func _nuit(etat: String) -> String:
	return "nuit" if etat == "noire" else etat


## On passe de la maison au jardin, ou l'inverse : la lumière surprend, puis tout redevient normal.
func _s_habitue(de: float) -> void:
	if not is_inside_tree() or force < 0.25:
		return
	var regle := func(v: float) -> void:
		_eblouit = v
		_env.tonemap_exposure = _pose * v
	regle.call(de)
	var t := create_tween()
	t.tween_method(regle, de, 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _dit_aux_ombreurs(m: Dictionary, couleur: Vector3, allumees: float) -> void:
	var toutes := _salle.vitres()
	source = Vector4(0, 2.4, 0, 0.3)
	if not toutes.is_empty():
		source = _vec4(toutes[0].ou, toutes[0].demi * 0.86)
	elif _au_jardin:
		source = _vec4(_salle.milieu() - vers.normalized() * 9.0, 1.7)
	var une := _celle_du_milieu()
	if not une.is_empty() and (allumees > 0.0 or toutes.is_empty()):
		var elle := _vec4(une.ou, _large(une))
		source = source.lerp(elle, smoothstep(0.0, 1.0, allumees))
	var globales := {
		vers_soleil = -vers.normalized(),
		or_soleil = couleur,
		melange = m.k,
		source = source,
		ciel_vu = grise(entre(m, "ciel"), couvert(m)),
		temps = m.get("temps", Vector4.ZERO),
		lampe = Vector4.ZERO,
	}
	_maitre = _lampes.find(une) if allumees > 0.0 and _au_jardin == null else -1
	if _maitre >= Rayons.LAMPES:
		_maitre = -1
	globales.lampe_prise = Vector4.ZERO
	if _maitre >= 0:
		globales.lampe_prise = _vec4(une.couleur * allumees, smoothstep(0.0, 0.6, allumees))
		globales.lampe_la = _vec4(une.ou, une.abat)
	var ombree: Dictionary = une if _maitre >= 0 else {}
	if not _vus_le_soir or ombree != _ombree:
		_vus_le_soir = true
		_ombree = ombree
		_abat_jour.regle(_salle, ombree, _large(une))
	if not une.is_empty():
		globales.lampe_ou = une.ou
		globales.lampe = _vec4(une.couleur * LAMPE * allumees, 1.0 if allumees > 0.02 else 0.0)
	for i in 2:
		var v: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
		if i < toutes.size():
			v = _salle.nombres(toutes[i])
		globales["vitre_%da" % (i + 1)] = v[0]
		globales["vitre_%db" % (i + 1)] = v[1]
	_ciel_vu = globales.ciel_vu
	for g: String in globales:
		RenderingServer.global_shader_parameter_set(g, globales[g])
	_dit_les_sources(toutes, globales.ciel_vu, une, allumees)


## Ce qui brille dans leur poil : deux vitres ; puis, quand on allume, la lampe prend la place de la
## seconde. L'une s'efface avant que l'autre arrive : rien ne saute.
func _dit_les_sources(
	toutes: Array[Dictionary], ciel: Vector3, une: Dictionary, allumees: float
) -> void:
	var jour := 1.0 - smoothstep(0.02, 0.3, allumees)
	var deux := [Sources.rien(), Sources.rien()]
	if _au_jardin:
		deux = Sources.dehors(ciel, jour)
	else:
		# la nuit, une vitre sombre ne compte presque plus à côté d'une lampe
		var nuit := lerpf(1.0, clampf(remap(ciel.y, 0.7, 1.5, 0.2, 1.0), 0.2, 1.0), 1.0 - jour)
		for i in mini(toutes.size(), 2):
			deux[i] = Sources.vitre(_salle.nombres(toutes[i]), ciel * (jour if i else nuit))
	if not une.is_empty() and allumees > 0.3:
		var force := smoothstep(0.3, 1.0, allumees)
		deux[1] = Sources.ampoule(une.ou, 0.1, une.couleur * LAMPE * force)
	for i in 2:
		Sources.dit(i + 1, deux[i])


## La lampe qui compte le plus pour les chats : forte, et pas trop loin du milieu de la pièce.
func _celle_du_milieu() -> Dictionary:
	var mieux := {}
	var plus := 0.0
	for l in _lampes:
		var loin := (l.ou as Vector3).distance_to(_salle.milieu())
		var vaut: float = l.couleur.x / (1.0 + loin * 0.35)
		if vaut > plus:
			plus = vaut
			mieux = l
	return mieux


static func _large(lampe: Dictionary) -> float:
	return 0.235 if lampe.get("abat", 0.0) > 0.0 else 0.08


func _pour_les_rayons(du_ciel: Vector3, couleur: Vector3, allumees: float) -> Dictionary:
	var l := PackedVector4Array()
	for q in _lampes.slice(0, Rayons.LAMPES):
		l.append(_vec4(q.ou, q.rayon))
		l.append(_vec4(q.couleur * allumees, q.abat))
	var n := l.size() / 2 if allumees > 0.0 else 0
	l.resize(Rayons.LAMPES * 2)
	return {
		vers_le_soleil = -vers.normalized(),
		soleil_vaut = couleur * REBOND,
		ciel_haut = du_ciel,
		ciel_bas = du_ciel,
		lampes = l,
		lampe_maitre = _maitre,
		lampes_combien = n,
	}


## Les vitres du côté du soleil, la plus grande d'abord.
func _ouvre_les_vitres() -> void:
	_ouvertes.clear()
	for v in _salle.vitres():
		if vers.dot(Salle.VERS[v.m]) > 0.15 and _ouvertes.size() < TOUTES:
			_ouvertes.append(v)
	_rais.vers = vers
	_rais.regle(_salle, _ouvertes)


static func _vec4(v: Vector3, w: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, w)


## Ce point est-il dans le rayon de soleil ? 0 à l'ombre, 1 en plein dedans.
static func au_soleil(p: Vector3) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	if force < 0.3:  # la lune ne chauffe pas
		return 0.0
	if _au_jardin:
		return 1.0 if _voit_le_soleil(p + Vector3(0, 0.06, 0)) else 0.0
	var mieux := 0.0
	for v in _ouvertes:
		var plan: float = [_bornes.position.y, _bornes.position.x, _bornes.end.x, _bornes.end.y][
			v.m
		]
		var face := Salle.en_travers(v.m)
		var q := p - vers * (((p.z if face else p.x) - plan) / (vers.z if face else vers.x))
		var u: float = absf((q.x if face else q.z) - v.u)
		var ici := smoothstep(v.demi + 0.03, v.demi - 0.11, u)
		ici *= (
			smoothstep(v.bas - 0.06, v.bas + 0.06, q.y)
			* smoothstep(v.haut + 0.06, v.haut - 0.06, q.y)
		)
		mieux = maxf(mieux, ici)
	return mieux


## Au jardin : ni clôture, ni feuillage, ni meuble entre ce point et le soleil.
static func _voit_le_soleil(p: Vector3) -> bool:
	var d := -vers.normalized()
	var h := Jardin.hauteurs(_au_jardin)
	for k in 4:
		var n: Vector3 = Salle.VERS[k]
		var va := -d.dot(n)
		if va > 0.001:
			var t := (p - _au_jardin.sur_le_mur(k, 0.0, 0.0)).dot(n) / va
			if p.y + d.y * t < h[k]:
				return false
	for m in _au_jardin.meubles:
		for b in m.boites():
			if not b[3].get("vide", false):
				var q: Vector3 = (p - b[0]).rotated(Vector3.UP, -b[2])
				if AABB(-b[1], b[1] * 2.0).intersects_ray(q, d.rotated(Vector3.UP, -b[2])) != null:
					return false
	return true


## Le coin de pelouse au soleil le plus près du milieu.
func _au_plus_chaud() -> Vector3:
	var c := _salle.milieu()
	for i in 40:
		var r := 0.42 * sqrt(i as float)
		var p := Vector3(c.x + r * cos(i * 2.39996), 0.0, c.z + r * sin(i * 2.39996))
		if (
			_bornes.grow(-0.5).has_point(Vector2(p.x, p.z))
			and _voit_le_soleil(p + Vector3(0, 0.1, 0))
		):
			return p
	return Vector3.INF


## Où le soleil tombe sur le sol, en ce moment : le milieu de la tache, ou INF.
static func tache() -> Vector3:
	if _au_jardin:
		return _tache if force >= 0.3 else Vector3.INF
	if _ouvertes.is_empty() or force < 0.3:
		return Vector3.INF
	var v := _ouvertes[0]
	var haut: float = (v.bas + v.haut) * 0.5
	var p: Vector3 = v.ou + vers * (haut / absf(vers.y))
	return Vector3(p.x, 0, p.z)


## L'air doré s'ouvre autour de chacun d'eux.
func suit(lequel: int, ou: Vector3, tete: Vector3) -> void:
	_tetes[lequel] = tete
	_corps[lequel] = ou + Vector3(0, 0.12, 0)
	_air.set_shader_parameter("tete", _tetes)
	_air.set_shader_parameter("chat", _corps)


## Les rayons dans l'air : des voiles très légers, dans le sens du soleil.
func _fait_rayons() -> void:
	_rayons = Node3D.new()
	add_child(_rayons)
	_air = ShaderMaterial.new()
	_air.shader = load("res://shaders/rayons.gdshader")
	for i in VOILES:
		var mi := MeshInstance3D.new()
		mi.material_override = _air
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rayons.add_child(mi)
		_voiles.append(mi)


## Ils partent des vitres par où le soleil entre.
func _tourne_rayons() -> void:
	_vus = true
	for i in VOILES:
		_voiles[i].visible = _au_jardin != null or not _ouvertes.is_empty()
		if _au_jardin:  # du haut des arbres jusqu'à l'herbe, en rangs à travers le jardin
			var k := (i + 0.5) / VOILES
			var b := _bornes
			_voiles[i].mesh = _voile(
				Vector3(
					lerpf(b.position.x - 1.5, b.end.x - 0.8, k),
					0.6,
					b.position.y + 0.5 + 0.9 * fposmod(i * 0.618, 1.0)
				),
				2.4
			)
			continue
		if _ouvertes.is_empty():
			continue
		var n := mini(_ouvertes.size(), 3)
		var v := _ouvertes[i % n]
		var rang := float(i / n)
		var combien := ceilf(float(VOILES - i % n) / n)
		var u: float = v.u + ((rang + 0.5) / combien * 2.0 - 1.0) * v.demi
		var bas := _salle.sur_le_mur(v.m, u, v.bas, 0.02)
		_voiles[i].mesh = _voile(bas, v.haut - v.bas)


func _voile(bas: Vector3, haute: float) -> ArrayMesh:
	var long: Vector3 = vers / absf(vers.y) * (bas.y + haute)  # du haut de la vitre jusqu'au sol
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	for l in GRILLE + 1:
		for c in GRILLE + 1:
			var ou := Vector2(c, l) / GRILLE
			uv.append(ou)
			p.append(bas + Vector3(0, haute * ou.y, 0) + long * ou.x)
			if c < GRILLE and l < GRILLE:
				var k := l * (GRILLE + 1) + c
				var g := k + GRILLE + 1
				faces.append_array([g, g + 1, k + 1, g, k + 1, k])
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_INDEX] = faces
	var voile := ArrayMesh.new()
	voile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return voile


## Un téléphone modeste garde la lumière et les ombres, mais pas l'air doré.
func qualite(niveau: int) -> void:
	_avec_rayons = niveau >= 3
	_montre_rayons()


## Sans soleil, ou quand l'air est clair, ces neuf voiles ne montrent rien : on ne les dessine pas.
func _montre_rayons() -> void:
	var clair: float = 1.0 if maintenant.is_empty() else entre(maintenant, "air")
	_rayons.visible = _avec_rayons and _soleil.visible and clair > 0.0005


## Le soleil ou la lune entre-t-il dans la pièce ?
func brille() -> bool:
	return _soleil.visible


## Les tons d'un film : des ombres à peine bleutées, des clairs à peine dorés.
static func _pellicule() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 0.78, 1.0])
	g.colors = PackedColorArray(
		[
			Color(0.0, 0.0, 0.004),
			Color(0.170, 0.169, 0.198),
			Color(0.512, 0.498, 0.494),
			Color(0.806, 0.782, 0.742),
			Color(1.0, 0.990, 0.950),
		]
	)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
