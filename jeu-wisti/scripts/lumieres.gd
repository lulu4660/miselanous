class_name Lumieres
extends Node3D
## La lumière du salon, à toute heure : le soleil du matin par la fenêtre, celui du soir par la
## porte, la lune, les lampes, l'air doré. Tout ce qui ne bouge pas est déjà calculé dans Blender
## (atelier/piece) ; ici, on passe d'un moment à l'autre, et on ajoute ce que Wisti change.

const GRILLE := 14  ## les voiles d'air, en petits carreaux : ce qui varie doucement s'y calcule
const VOILES := 9
## La porte et la fenêtre de gauche : le bas d'un bord, l'autre bord, la hauteur, leurs petits bois.
const PORTE := [Vector3(-1.60, 0.03, -1.98), Vector3(-0.16, 0.03, -1.98), 2.09]
const FENETRE := [Vector3(-2.38, 0.78, 1.71), Vector3(-2.38, 0.78, 0.29), 1.34]
const BOIS_PORTE := Vector3(0.62, 1.13, 1.64)
const BOIS_FENETRE := Vector3(1.227, 1.673, 1.673)
## Chaque moment : vers où va le soleil (ou la lune), sa couleur, le ciel vu par les vitres,
## les lampes, l'éclat du jardin, la terrasse à l'ombre et au soleil, l'air où l'on voit les rayons.
const MOMENTS := {
	"matin":
	{
		vers = Vector3(1.0, -0.62, -0.25),
		couleur = Vector3(1.02, 0.70, 0.50),
		ciel = Vector3(6.5, 6.1, 6.5),
		lampes = 0.0,
		jardin = 1.62,
		ombre = Vector3(0.95, 0.92, 1.02),
		plein = Vector3(1.40, 1.30, 1.20),
		air = 0.042,
	},
	"jour":
	{
		vers = Vector3(0.30, -0.95, 0.95),
		couleur = Vector3(1.06, 0.95, 0.78),
		ciel = Vector3(9.3, 9.3, 9.0),
		lampes = 0.0,
		jardin = 1.85,
		ombre = Vector3(0.78, 0.86, 1.02),
		plein = Vector3(1.85, 1.78, 1.62),
		air = 0.016,
	},
	"or":
	{
		vers = Vector3(0.52, -0.60, 1.0),
		couleur = Vector3(1.0, 0.74, 0.42),
		ciel = Vector3(6.6, 7.0, 7.4),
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
		pose = 1.45,  # l'œil s'habitue au noir
	},
}
const VITRE := Vector4(-0.88, 1.00, -2.0, 0.62)  ## la porte vitrée, et sa demi-largeur
const LAMPADAIRE := Vector4(2.05, 1.37, -0.86, 0.235)
const LAMPADAIRE_ICI := Vector3(2.05, 1.37, -0.86)
const LAMPE := Vector3(3.4, 2.05, 1.02)  ## ce que le lampadaire envoie sur Wisti, à un mètre

const NUITS := ["nuit", "noire"]

static var dehors := Callable()  ## en promenade, c'est le quartier qui sait
static var vers := Vector3(0.52, -0.60, 1.0)  ## où va le soleil, en ce moment
static var force := 1.0  ## et ce qu'il vaut : 1 en fin d'après-midi, presque rien la nuit

var maintenant := {}  ## le moment affiché : {de, vers, k}

var _soleil: DirectionalLight3D
var _rayons: Node3D
var _avec_rayons := true  ## ce téléphone peut les dessiner
var _voiles: Array[MeshInstance3D] = []
var _air: ShaderMaterial
var _env: Environment
var _vus := false
var _lueurs: Lueurs
var _lucioles: Lueurs
var _tetes := PackedVector3Array([Piece.AILLEURS, Piece.AILLEURS])
var _corps := PackedVector3Array([Piece.AILLEURS, Piece.AILLEURS])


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
	_fait_rayons()
	_lueurs = Lueurs.salon()
	add_child(_lueurs)
	_lucioles = Lueurs.lucioles(16, Vector3(-1.1, 0.75, -3.1), Vector3(2.6, 1.1, 1.5))
	add_child(_lucioles)


func _ambiance() -> void:
	_env = Environment.new()
	var ciel := PanoramaSkyMaterial.new()
	ciel.panorama = load("res://decor/salon.hdr")
	_env.sky = Sky.new()
	_env.sky.sky_material = ciel
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.25
	_env.tonemap_agx_contrast = 1.35
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 1.05
	_env.glow_bloom = 0.008
	_env.glow_hdr_threshold = 1.05
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.28
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


## Ce que vaut une chose en ce moment, entre deux moments de la journée.
static func entre(m: Dictionary, quoi: String) -> Variant:
	return lerp(MOMENTS[m.de][quoi], MOMENTS[m.vers][quoi], m.k)


## Le soleil ne glisse pas d'une fenêtre à l'autre : un nuage passe, et il est ailleurs.
static func soleil_de(m: Dictionary) -> Array:
	var ici: String = m.de if m.k < 0.5 else m.vers
	var fort := 1.0
	if m.de != m.vers:
		fort = smoothstep(0.5, 0.06, m.k) if m.k < 0.5 else smoothstep(0.5, 0.94, m.k)
	return [MOMENTS[ici].vers, MOMENTS[ici].couleur * fort]


## Règle tout ce qui vient d'ailleurs que des images : le soleil, le ciel des vitres, les lampes.
func eclaire(m: Dictionary, autour: Dictionary) -> void:
	maintenant = m
	var s := soleil_de(m)
	var couleur: Vector3 = s[1]
	force = clampf(couleur.dot(Vector3(0.3, 0.59, 0.11)) / 0.783, 0.0, 1.3)
	if s[0] != vers or not _vus:
		vers = s[0]
		_tourne_rayons()
	_soleil.visible = couleur.length() > 0.004
	if _soleil.visible:
		var fort := maxf(couleur.x, maxf(couleur.y, couleur.z))
		var c := couleur / fort
		_soleil.light_color = Color(c.x, c.y, c.z).linear_to_srgb()
		_soleil.light_energy = 9.0 / PI * fort
		_soleil.look_at_from_position(-vers, Vector3.ZERO)
	_air.set_shader_parameter("force", entre(m, "air"))
	_montre_rayons()
	(_env.sky.sky_material as PanoramaSkyMaterial).panorama = autour.tour
	_env.tonemap_exposure = 1.25 * MOMENTS[m.de].get("pose", 1.0)
	var lampes: float = entre(m, "lampes")
	_lueurs.force = lampes
	_lucioles.force = (1.0 if m.de in NUITS else 0.0) * (1.0 - m.k)
	if m.vers in NUITS:
		_lucioles.force += m.k
	var globales := {
		vers_soleil = -vers.normalized(),
		or_soleil = couleur,
		melange = m.k,
		lampe_ou = LAMPADAIRE_ICI,
		source = VITRE.lerp(LAMPADAIRE, smoothstep(0.0, 1.0, lampes)),
		ciel_vu = entre(m, "ciel"),
		lampe = _vec4(LAMPE * lampes, 1.0 if lampes > 0.02 else 0.0),
		sondes_r = autour.sondes[0],
		sondes_v = autour.sondes[1],
		sondes_b = autour.sondes[2],
	}
	for g: String in globales:
		RenderingServer.global_shader_parameter_set(g, globales[g])


static func _vec4(v: Vector3, w: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, w)


## Ce point est-il dans le rayon de soleil ? 0 à l'ombre, 1 en plein dedans.
static func au_soleil(p: Vector3) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	if force < 0.3:  # la lune ne chauffe pas
		return 0.0
	if vers.x > 0.8:  # le matin, par la fenêtre de gauche
		var f := p - vers * ((p.x + 2.4) / vers.x)
		var z := smoothstep(0.20, 0.34, f.z) * smoothstep(1.80, 1.66, f.z)
		return z * smoothstep(0.72, 0.84, f.y) * smoothstep(2.18, 2.06, f.y)
	var vitre := p - vers * ((p.z + 2.0) / vers.z)
	var x := smoothstep(-1.66, -1.52, vitre.x) * smoothstep(-0.10, -0.24, vitre.x)
	return x * smoothstep(2.20, 2.08, vitre.y) * smoothstep(-0.02, 0.10, vitre.y)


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


## Ils partent de la vitre par où le soleil entre : la porte, ou la fenêtre de gauche le matin.
func _tourne_rayons() -> void:
	_vus = true
	var par: Array = FENETRE if vers.x > 0.8 else PORTE
	var haute: float = par[2]
	_air.set_shader_parameter("trou", Vector2(par[0].y, haute))
	_air.set_shader_parameter("bois", BOIS_FENETRE if vers.x > 0.8 else BOIS_PORTE)
	var long: Vector3 = vers / absf(vers.y) * (par[0].y + haute)  # du haut de la vitre jusqu'au sol
	for i in VOILES:
		var bas: Vector3 = par[0].lerp(par[1], (i + 0.5) / VOILES)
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
		_voiles[i].mesh = voile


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
