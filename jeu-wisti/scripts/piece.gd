class_name Piece
extends Node3D
## Le salon : lumière calculée dans Blender (atelier/piece), soleil en direct pour l'ombre de Wisti.

const SOLEIL := Vector3(0.85, -1.36, 2.0)
const COUCHES_TAPIS: Array[int] = [3, 4, 5, 6, 8, 9, 12]

var _au_sol: Array[ShaderMaterial] = []
var _poils_tapis: Array[ShaderMaterial] = []


func _ready() -> void:
	_lumiere()
	_decor()
	_sol()
	_tapis()
	_jardin()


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
		m.set_shader_parameter("brins", load("res://textures/brins.png"))
		_au_sol.append(m)
		_poils_tapis.append(m)
	_plan(Vector2(1.8, 1.52), Vector3(0, 0.002, -0.02), _poils_tapis[0], Vector2i(40, 34))
	qualite(COUCHES_TAPIS.size() - 1)


## Moins de couches de tapis quand le téléphone peine.
func qualite(niveau: int) -> void:
	var n: int = COUCHES_TAPIS[clampi(niveau, 0, COUCHES_TAPIS.size() - 1)]
	# avec peu de couches, la plus haute reste assez fournie : trop rare, elle ferait des points blancs
	var haut := minf(1.0, 0.35 + 0.12 * (n - 1))
	for i in n:
		_poils_tapis[i].set_shader_parameter("couche", haut * i / (n - 1.0))
		_poils_tapis[i].next_pass = _poils_tapis[i + 1] if i < n - 1 else null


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
