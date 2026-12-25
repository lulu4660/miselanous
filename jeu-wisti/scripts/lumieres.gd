class_name Lumieres
extends Node3D
## La lumière de fin d'après-midi : le soleil bas qui entre par la porte, l'air doré, les couleurs.
## Tout ce qui ne bouge pas est déjà calculé dans Blender ; ici, seulement ce que Wisti change.

const GRILLE := 14  ## les voiles d'air, en petits carreaux : ce qui varie doucement s'y calcule
const SOLEIL := Vector3(0.52, -0.60, 1.0)  ## comme dans Blender et dans les shaders

static var dehors := Callable()  ## en promenade, c'est le quartier qui sait

var _soleil: DirectionalLight3D
var _rayons: Node3D
var _air: ShaderMaterial


func _ready() -> void:
	_ambiance()
	_soleil = DirectionalLight3D.new()
	_soleil.light_color = Color(1.0, 0.74, 0.42).linear_to_srgb()
	_soleil.light_energy = 9.0 / PI
	_soleil.shadow_enabled = true
	_soleil.shadow_bias = 0.03  # l'ombre part de la patte, pas à côté
	_soleil.shadow_normal_bias = 1.0
	_soleil.shadow_blur = 1.0
	_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_soleil.directional_shadow_max_distance = 4.5
	add_child(_soleil)
	_soleil.look_at_from_position(-SOLEIL, Vector3.ZERO)
	_fait_rayons()


func _ambiance() -> void:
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
	e.tonemap_exposure = 1.25
	e.tonemap_agx_contrast = 1.35
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 1.05
	e.glow_bloom = 0.008
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.28
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


## Ce point est-il dans le rayon de soleil ? 0 à l'ombre, 1 en plein dedans.
static func au_soleil(p: Vector3) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	var vitre := p - SOLEIL * ((p.z + 2.0) / SOLEIL.z)
	var x := smoothstep(-1.66, -1.52, vitre.x) * smoothstep(-0.10, -0.24, vitre.x)
	return x * smoothstep(2.20, 2.08, vitre.y) * smoothstep(-0.02, 0.10, vitre.y)


## L'air doré s'ouvre autour de Wisti.
func suit(ou: Vector3, tete: Vector3) -> void:
	_air.set_shader_parameter("tete", tete)
	_air.set_shader_parameter("chat", ou + Vector3(0, 0.12, 0))


## Les rayons de la porte dans l'air : des voiles très légers, dans le sens du soleil.
func _fait_rayons() -> void:
	_rayons = Node3D.new()
	add_child(_rayons)
	_air = ShaderMaterial.new()
	_air.shader = load("res://shaders/rayons.gdshader")
	var long := SOLEIL / absf(SOLEIL.y) * 2.10  # du haut de la porte jusqu'au sol
	for i in 9:
		var x := -1.60 + 1.44 * (i + 0.5) / 9.0
		var haut := Vector3(x, 2.12, -1.98)
		var bas := Vector3(x, 0.03, -1.98)
		var t := []
		t.resize(Mesh.ARRAY_MAX)
		var p := PackedVector3Array()
		var uv := PackedVector2Array()
		var faces := PackedInt32Array()
		for l in GRILLE + 1:
			for c in GRILLE + 1:
				var ou := Vector2(c, l) / GRILLE
				uv.append(ou)
				p.append(bas.lerp(haut, ou.y) + long * ou.x)
				if c < GRILLE and l < GRILLE:
					var k := l * (GRILLE + 1) + c
					var g := k + GRILLE + 1
					faces.append_array([g, g + 1, k + 1, g, k + 1, k])
		t[Mesh.ARRAY_VERTEX] = p
		t[Mesh.ARRAY_TEX_UV] = uv
		t[Mesh.ARRAY_INDEX] = faces
		var voile := ArrayMesh.new()
		voile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		var mi := MeshInstance3D.new()
		mi.mesh = voile
		mi.material_override = _air
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rayons.add_child(mi)


## Un téléphone modeste garde la lumière et les ombres, mais pas l'air doré.
func qualite(niveau: int) -> void:
	_rayons.visible = niveau >= 3
