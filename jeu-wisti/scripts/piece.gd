class_name Piece
extends Node3D
## Le salon : lumière calculée dans Blender (atelier/piece), soleil en direct pour l'ombre de Wisti.

const SOLEIL := Vector3(0.85, -1.36, 2.0)
## Selon la finesse : couches du fond du tapis, part des touffes de laine, grains de poussière.
const COUCHES_TAPIS: Array[int] = [3, 4, 4, 4, 4, 5, 6]
const TOUFFES: Array[float] = [0.0, 0.0, 0.55, 0.8, 1.0, 1.0, 1.0]
const POUSSIERE: Array[int] = [0, 0, 25, 40, 60, 60, 60]
const BRINS: Texture2D = preload("res://textures/brins.png")
const PAS_TOUFFE := 0.0125  ## une touffe tous les 12,5 mm

var _au_sol: Array[ShaderMaterial] = []
var _poils_tapis: Array[ShaderMaterial] = []
var _touffes: MultiMeshInstance3D
var _poussiere: CPUParticles3D


func _ready() -> void:
	_lumiere()
	_decor()
	_sol()
	_tapis()
	_fait_touffes()
	_fait_poussiere()
	_jardin()
	qualite(COUCHES_TAPIS.size() - 1)


## Boules (centre monde, rayon) qui assombrissent le sol autour du chat.
func assombrit(boules: PackedVector4Array) -> void:
	for m in _au_sol:
		m.set_shader_parameter("boules", boules)


func _lumiere() -> void:
	var e := Environment.new()
	var ciel := PanoramaSkyMaterial.new()
	ciel.panorama = load("res://decor/salon.hdr")
	e.sky = Sky.new()
	e.sky.sky_material = ciel
	e.sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.tonemap_agx_contrast = 1.35
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color(1.0, 0.84, 0.64).linear_to_srgb()
	soleil.light_energy = 16.0 / PI
	soleil.shadow_enabled = true
	soleil.shadow_blur = 1.8
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soleil.directional_shadow_max_distance = 4.5
	add_child(soleil)
	soleil.look_at_from_position(-SOLEIL, Vector3.ZERO)


func _matiere(ombreur: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % ombreur)
	for nom: String in textures:
		m.set_shader_parameter(nom, load("res://decor/%s" % textures[nom]))
	return m


func _pieces(chemin: String) -> Array[Node]:
	var n: Node = load(chemin).instantiate()
	add_child(n)
	return n.find_children("*", "MeshInstance3D", true, false)


func _decor() -> void:
	var m := {
		"Murs": _matiere("decor", {"image": "platre.jpg"}),
		"Meubles": _matiere("decor", {"image": "meubles.png"}),
		"Feuilles": _matiere("feuilles", {"image": "meubles.png"}),
	}
	m["Murs"].set_shader_parameter("echelle", 0.5)
	for mi: MeshInstance3D in _pieces("res://decor/decor.glb"):
		mi.material_override = m[String(mi.name)]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# version légère, invisible : elle découpe le soleil
	for mi: MeshInstance3D in _pieces("res://decor/ombres.glb"):
		var noir := StandardMaterial3D.new()
		noir.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = noir
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _plan(taille: Vector2, pos: Vector3, m: Material, mailles := Vector2i.ZERO) -> MeshInstance3D:
	var plan := PlaneMesh.new()
	plan.size = taille
	plan.subdivide_width = mailles.x
	plan.subdivide_depth = mailles.y
	var mi := MeshInstance3D.new()
	mi.mesh = plan
	mi.position = pos
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _sol() -> void:
	var m := _matiere(
		"sol",
		{
			"couleur": "parquet.jpg",
			"relief": "parquet_relief.jpg",
			"brillant": "parquet_brillant.jpg",
			"lumiere": "sol_lumiere.png",
		}
	)
	_au_sol.append(m)
	_plan(Vector2(4.8, 4.6), Vector3(0, 0, 0.3), m)


func _tapis() -> void:
	for i in COUCHES_TAPIS[-1]:
		var m := _matiere("tapis", {"lumiere": "tapis_lumiere.png"})
		m.set_shader_parameter("brins", BRINS)
		_au_sol.append(m)
		_poils_tapis.append(m)
	_plan(Vector2(1.8, 1.52), Vector3(0, 0.002, -0.02), _poils_tapis[0], Vector2i(40, 34))


## Des milliers de touffes de laine, mélangées : en montrer moins éclaircit partout pareil.
func _fait_touffes() -> void:
	var carte := ArrayMesh.new()
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in 3:
		for cote: float in [-0.5, 0.5]:
			p.append(Vector3(cote * 0.02, j * 0.013, 0))
			uv.append(Vector2(cote, j / 2.0))
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_NORMAL] = PackedVector3Array(
		[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	)
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4])
	carte.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 8
	var places: Array[Vector2] = []
	for i in int(1.72 / PAS_TOUFFE):
		for j in int(1.44 / PAS_TOUFFE):
			var ou := Vector2(i + hasard.randf() * 0.9, j + hasard.randf() * 0.9) * PAS_TOUFFE
			places.append(ou - Vector2(0.86, 0.72))
	for i in range(places.size() - 1, 0, -1):
		var k := hasard.randi_range(0, i)
		var garde := places[i]
		places[i] = places[k]
		places[k] = garde
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = carte
	mm.instance_count = places.size()
	mm.custom_aabb = AABB(Vector3(-0.9, 0, -0.8), Vector3(1.8, 0.05, 1.6))
	for i in places.size():
		mm.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, Vector3(places[i].x, 0.002, places[i].y - 0.02))
		)
		mm.set_instance_custom_data(
			i, Color(hasard.randf(), hasard.randf(), hasard.randf(), hasard.randf())
		)
	var m := _matiere("touffes", {"lumiere": "tapis_lumiere.png"})
	m.set_shader_parameter("brins", BRINS)
	m.set_shader_parameter("laine", load("res://textures/laine.png"))
	_au_sol.append(m)
	_touffes = MultiMeshInstance3D.new()
	_touffes.multimesh = mm
	_touffes.material_override = m
	_touffes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_touffes)


## Les grains de poussière qui flottent dans le soleil de la fenêtre.
func _fait_poussiere() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.0042, 0.0042)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/poussiere.gdshader")
	q.material = m
	_poussiere = CPUParticles3D.new()
	_poussiere.mesh = q
	_poussiere.lifetime = 14.0
	_poussiere.preprocess = 14.0
	_poussiere.position = Vector3(-0.3, 0.75, -0.1)
	_poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_poussiere.emission_box_extents = Vector3(1.5, 0.7, 1.2)
	_poussiere.gravity = Vector3(0, -0.0008, 0)
	_poussiere.direction = Vector3(1, 0.2, 0.4)
	_poussiere.spread = 180.0
	_poussiere.initial_velocity_min = 0.004
	_poussiere.initial_velocity_max = 0.022
	_poussiere.scale_amount_min = 0.35
	_poussiere.scale_amount_max = 1.0
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poussiere)


## Moins de couches de tapis quand le téléphone peine.
func qualite(niveau: int) -> void:
	var n: int = COUCHES_TAPIS[clampi(niveau, 0, COUCHES_TAPIS.size() - 1)]
	# avec peu de couches, la plus haute reste assez fournie : trop rare, elle ferait des points blancs
	var haut := minf(1.0, 0.35 + 0.12 * (n - 1))
	for i in n:
		_poils_tapis[i].set_shader_parameter("couche", haut * i / (n - 1.0))
		_poils_tapis[i].next_pass = _poils_tapis[i + 1] if i < n - 1 else null
	var part := TOUFFES[clampi(niveau, 0, TOUFFES.size() - 1)]
	_touffes.visible = part > 0.0
	_touffes.multimesh.visible_instance_count = int(part * _touffes.multimesh.instance_count)
	# moins de touffes : elles sont plus larges, le tapis reste fourni
	_au_sol[-1].set_shader_parameter("large", 0.021 / sqrt(maxf(part, 0.4)))
	for m in _poils_tapis:  # sous les touffes, le fond reste bas et sombre
		m.set_shader_parameter("dessous", 1.0 if part > 0.0 else 0.0)
	var grains := POUSSIERE[clampi(niveau, 0, POUSSIERE.size() - 1)]
	_poussiere.visible = grains > 0
	if grains > 0 and _poussiere.amount != grains:
		_poussiere.amount = grains


func _jardin() -> void:
	for i in 2:
		var m := _matiere("jardin", {"image": "jardin.png"})
		m.set_shader_parameter("moitie", float(i))
		var q := QuadMesh.new()
		q.size = Vector2(6.4, 4.2)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(-1.2, 1.5, -4.6) if i == 0 else Vector3(-4.6, 1.5, 1.8)
		mi.rotation.y = 0.0 if i == 0 else PI / 2.0
		add_child(mi)
