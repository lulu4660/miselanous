class_name Lumieres
extends Node3D
## La lumière de la maison, à toute heure : le soleil par les fenêtres, la lune, les lampes, l'air doré.
## Ce qui rebondit d'un mur à l'autre se calcule en direct (maison/rayons.gd) ; ici, on passe d'un moment
## à l'autre, et l'on dit à chacun d'où vient la lumière.

const GRILLE := 14  ## les voiles d'air, en petits carreaux : ce qui varie doucement s'y calcule
const VOILES := 9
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

const NUITS := ["nuit", "noire"]

static var dehors := Callable()  ## en promenade, c'est le quartier qui sait
static var vers := Vector3(0.52, -0.60, 1.0)  ## où va le soleil, en ce moment
static var force := 1.0  ## et ce qu'il vaut : 1 en fin d'après-midi, presque rien la nuit
static var _ouvertes: Array[Dictionary] = []  ## les vitres par où il entre
static var _bornes := Rect2(-2.4, -2.0, 4.8, 4.6)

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
var _salle: Salle
var _lampes: Array[Dictionary] = []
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
	_lucioles = Lueurs.lucioles(16, Vector3(-1.1, 0.75, -3.1), Vector3(2.6, 1.1, 1.5))
	add_child(_lucioles)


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


## La pièce a changé : ses vitres, ses lampes.
func habite(salle: Salle) -> void:
	_salle = salle
	_bornes = salle.bornes
	_lampes = salle.lampes()
	if _lueurs:
		_lueurs.queue_free()
	_lueurs = Lueurs.de(salle)
	add_child(_lueurs)
	_vus = false


## Le soleil tourne avec la maison : il cherche d'abord sa vitre habituelle (la gauche le matin, le fond ensuite),
## et sinon la première où il peut entrer.
func _par_ou(d: Vector3) -> Vector3:
	var murs := {}
	for v in _salle.vitres():
		murs[v.m] = true
	for quart: int in [0, 1, 3, 2]:
		var q := d.rotated(Vector3.UP, quart * PI / 2.0)
		for k: int in murs:
			if q.dot(Salle.VERS[k]) > 0.45:
				return q
	return d


## Règle tout : le soleil, le ciel des vitres, les lampes. Rend ce que les rayons doivent savoir.
func eclaire(m: Dictionary) -> Dictionary:
	maintenant = m
	var s := soleil_de(m)
	var couleur: Vector3 = s[1]
	force = clampf(couleur.dot(Vector3(0.3, 0.59, 0.11)) / 0.783, 0.0, 1.3)
	var la := _par_ou(s[0])
	if la != vers or not _vus:
		vers = la
		_ouvre_les_vitres()
		_tourne_rayons()
	_soleil.visible = couleur.length() > 0.004 and not _ouvertes.is_empty()
	if _soleil.visible:
		var fort := maxf(couleur.x, maxf(couleur.y, couleur.z))
		var c := couleur / fort
		_soleil.light_color = Color(c.x, c.y, c.z).linear_to_srgb()
		_soleil.light_energy = 9.0 / PI * fort
		_soleil.look_at_from_position(-vers, Vector3.ZERO)
	_air.set_shader_parameter("force", entre(m, "air"))
	_montre_rayons()
	_env.tonemap_exposure = 1.25 * MOMENTS[m.de].get("pose", 1.0)
	var allumees: float = entre(m, "lampes")
	var ciel: Vector3 = CIELS[m.de].lerp(CIELS[m.vers], m.k)
	_env.ambient_light_energy = clampf(ciel.y * 0.5 + allumees * 0.25, 0.05, 0.7)
	_env.background_energy_multiplier = clampf(ciel.y + allumees * 0.25, 0.10, 1.0)
	_lueurs.force = allumees
	for l in _salle.meubles:
		l.allume(allumees)
	_lucioles.force = (1.0 if m.de in NUITS else 0.0) * (1.0 - m.k)
	if m.vers in NUITS:
		_lucioles.force += m.k
	_dit_aux_ombreurs(m, couleur, allumees)
	return _pour_les_rayons(ciel, couleur, allumees)


func _dit_aux_ombreurs(m: Dictionary, couleur: Vector3, allumees: float) -> void:
	var toutes := _salle.vitres()
	var source := Vector4(0, 2.4, 0, 0.3)
	if not toutes.is_empty():
		source = _vec4(toutes[0].ou, toutes[0].demi * 0.86)
	var une := _celle_du_milieu()
	if not une.is_empty() and (allumees > 0.0 or toutes.is_empty()):
		var elle := _vec4(une.ou, 0.235 if une.abat > 0.0 else 0.08)
		source = source.lerp(elle, smoothstep(0.0, 1.0, allumees))
	var globales := {
		vers_soleil = -vers.normalized(),
		or_soleil = couleur,
		melange = m.k,
		source = source,
		ciel_vu = entre(m, "ciel"),
		lampe = Vector4.ZERO,
	}
	if not une.is_empty():
		globales.lampe_ou = une.ou
		globales.lampe = _vec4(une.couleur * LAMPE * allumees, 1.0 if allumees > 0.02 else 0.0)
	for i in 2:
		var v: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
		if i < toutes.size():
			v = _salle.nombres(toutes[i])
		globales["vitre_%da" % (i + 1)] = v[0]
		globales["vitre_%db" % (i + 1)] = v[1]
	for g: String in globales:
		RenderingServer.global_shader_parameter_set(g, globales[g])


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


func _pour_les_rayons(ciel: Vector3, couleur: Vector3, allumees: float) -> Dictionary:
	var l := PackedVector4Array()
	for q in _lampes.slice(0, Rayons.LAMPES):
		l.append(_vec4(q.ou, q.rayon))
		l.append(_vec4(q.couleur * allumees, q.abat))
	var n := l.size() / 2 if allumees > 0.0 else 0
	l.resize(Rayons.LAMPES * 2)
	return {
		vers_le_soleil = -vers.normalized(),
		soleil_vaut = couleur * REBOND,
		ciel_haut = CIEL * ciel,
		ciel_bas = CIEL * ciel,
		lampes = l,
		lampes_combien = n,
	}


## Les vitres du côté du soleil, la plus grande d'abord.
func _ouvre_les_vitres() -> void:
	_ouvertes.clear()
	for v in _salle.vitres():
		if vers.dot(Salle.VERS[v.m]) > 0.15 and _ouvertes.size() < TOUTES:
			_ouvertes.append(v)
	for i in TOUTES:
		var v: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
		if i < _ouvertes.size():
			v = _salle.nombres(_ouvertes[i])
		RenderingServer.global_shader_parameter_set("soleil_%da" % (i + 1), v[0])
		RenderingServer.global_shader_parameter_set("soleil_%db" % (i + 1), v[1])


static func _vec4(v: Vector3, w: float) -> Vector4:
	return Vector4(v.x, v.y, v.z, w)


## Ce point est-il dans le rayon de soleil ? 0 à l'ombre, 1 en plein dedans.
static func au_soleil(p: Vector3) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	if force < 0.3:  # la lune ne chauffe pas
		return 0.0
	var mieux := 0.0
	for v in _ouvertes:
		var plan: float = [_bornes.position.y, _bornes.position.x, _bornes.end.x, _bornes.end.y][v.m]
		var face := Salle.en_travers(v.m)
		var q := p - vers * (((p.z if face else p.x) - plan) / (vers.z if face else vers.x))
		var u: float = absf((q.x if face else q.z) - v.u)
		var ici := smoothstep(v.demi + 0.03, v.demi - 0.11, u)
		ici *= smoothstep(v.bas - 0.06, v.bas + 0.06, q.y) * smoothstep(v.haut + 0.06, v.haut - 0.06, q.y)
		mieux = maxf(mieux, ici)
	return mieux


## Où le soleil tombe sur le sol, en ce moment : le milieu de la tache, ou INF.
static func tache() -> Vector3:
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
		_voiles[i].visible = not _ouvertes.is_empty()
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
