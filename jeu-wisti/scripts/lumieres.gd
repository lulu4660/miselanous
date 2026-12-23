class_name Lumieres
extends Node3D
## La lumière du soir : la nuit bleue qui entre par la porte, une lampe chaude derrière le fauteuil,
## un peu de brume autour des lampes. Tout ce qui ne bouge pas est déjà calculé dans Blender ;
## ici, seulement ce que Wisti change : ses ombres et la lumière sur son poil.

const NUIT := Vector3(0.85, -1.36, 2.0)  ## sens du rayon bleu
const LAMPE := Vector3(2.05, 1.36, -0.86)
const CHAUD := Color(1.0, 0.52, 0.20)
const CONE := 26.0  ## demi-ouverture du faisceau qui suit Wisti : une ombre fine, sans grande carte
## Lumières posées dans la pièce : place, rayon du halo, force, couleur.
const HALOS: Array[Array] = [
	[Vector3(2.05, 1.37, -0.86), 1.25, 0.60, Color(1.0, 0.50, 0.18)],
	[Vector3(2.24, 0.68, -1.68), 0.62, 0.42, Color(1.0, 0.48, 0.16)],
	[Vector3(-0.52, 0.13, -1.28), 0.50, 0.50, Color(1.0, 0.44, 0.12)],
]

var _nuit: DirectionalLight3D
var _lampe: SpotLight3D
var _rayons: Node3D
var _halos: Node3D
var _brume: ShaderMaterial
var _suit := Vector3.ZERO
var _part := 1.0  ## part de la lampe qui arrive jusqu'à Wisti : le fauteuil fait de l'ombre
var _cartes: Array[Image] = []


func _ready() -> void:
	_ambiance()
	_nuit = DirectionalLight3D.new()
	_nuit.light_color = Color(0.18, 0.44, 1.0).linear_to_srgb()
	_nuit.light_energy = 4.0 / PI
	_nuit.shadow_enabled = true
	_nuit.shadow_blur = 1.8
	_nuit.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_nuit.directional_shadow_max_distance = 4.5
	add_child(_nuit)
	_nuit.look_at_from_position(-NUIT, Vector3.ZERO)
	_lampe = SpotLight3D.new()
	_lampe.light_color = CHAUD.linear_to_srgb()
	_lampe.spot_angle = CONE
	_lampe.spot_range = 12.0
	_lampe.spot_attenuation = 0.0  # la distance est comptée dans suit()
	_lampe.spot_angle_attenuation = 0.025  # plein partout, il ne baisse qu'au bord
	_lampe.shadow_enabled = true
	_lampe.shadow_blur = 2.2
	_lampe.shadow_bias = 0.02
	add_child(_lampe)
	for nom: String in ["tapis", "sol"]:
		_cartes.append((load("res://decor/%s_lumiere.png" % nom) as Texture2D).get_image())
	_fait_halos()
	_fait_rayons()
	suit(Vector3.ZERO, 0, 1.0)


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
	e.tonemap_exposure = 1.15
	e.tonemap_agx_contrast = 1.45
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 1.05
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# les ombres tirent vers le bleu, les clartés vers l'ambre
	var teinte := Gradient.new()
	teinte.offsets = PackedFloat32Array([0.0, 0.22, 0.60, 1.0])
	teinte.colors = PackedColorArray(
		[
			Color(0.0, 0.006, 0.022),
			Color(0.205, 0.218, 0.240),
			Color(0.622, 0.600, 0.575),
			Color(1.0, 0.985, 0.945),
		]
	)
	var bande := GradientTexture1D.new()
	bande.gradient = teinte
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.10
	e.adjustment_color_correction = bande
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


## Le faisceau de la lampe suit Wisti ; sa force est celle qui arrive vraiment là où il est.
func suit(ou: Vector3, etage: int, k: float) -> void:
	var but := ou + Vector3(0, 0.12, 0)
	_suit = _suit.lerp(but, k) if k < 1.0 else but
	_lampe.look_at_from_position(LAMPE, _suit)
	var d := LAMPE - _suit
	var plein := 1.925 / d.length_squared()
	var part := 1.0
	if etage == 0:
		part = clampf(_au_sol(ou) / (plein * d.normalized().y), 0.0, 1.0)
	_part = lerpf(_part, part, k)
	# tout près de la lampe, un vrai œil s'habituerait : la force monte moins vite
	_lampe.light_energy = 0.30 * pow(plein / 0.30, 0.45) * _part
	_brume.set_shader_parameter("chat", _suit)


## Ce que la lampe donne au sol, à cet endroit (calculé dans Blender).
func _au_sol(ou: Vector3) -> float:
	var im := _cartes[0]
	var uv := Vector2(ou.x + 0.90, ou.z + 0.78) / Vector2(1.80, 1.52)
	if not Rect2(0, 0, 1, 1).has_point(uv):
		im = _cartes[1]
		uv = Vector2((ou.x + 2.4) / 4.8, 1.0 - (2.6 - ou.z) / 4.6)
	var t := Vector2(im.get_size())
	var p := Vector2i((uv * t).clamp(Vector2.ZERO, t - Vector2.ONE))
	var a := im.get_pixelv(p).a
	return a * a * 8.0


## Pour les matières du sol : où regarde la lampe, et où commence le bord de son faisceau.
func axe() -> Vector3:
	return -_lampe.global_basis.z


func _fait_halos() -> void:
	_halos = Node3D.new()
	add_child(_halos)
	for h: Array in HALOS:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(h[1]) * 2.0
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/halo.gdshader")
		var c: Color = h[3]
		m.set_shader_parameter("couleur", Vector3(c.r, c.g, c.b) * float(h[2]))
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = h[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halos.add_child(mi)


## Les rayons bleus de la porte dans la brume : des voiles très légers, dans le sens de la lumière.
func _fait_rayons() -> void:
	_rayons = Node3D.new()
	add_child(_rayons)
	_brume = ShaderMaterial.new()
	_brume.shader = load("res://shaders/rayons.gdshader")
	var long := NUIT / absf(NUIT.y) * 2.10  # du haut de la porte jusqu'au sol
	for i in 9:
		var x := -1.60 + 1.44 * (i + 0.5) / 9.0
		var t := []
		t.resize(Mesh.ARRAY_MAX)
		var haut := Vector3(x, 2.12, -1.98)
		var bas := Vector3(x, 0.03, -1.98)
		t[Mesh.ARRAY_VERTEX] = PackedVector3Array([haut, haut + long, bas + long, bas])
		t[Mesh.ARRAY_TEX_UV] = PackedVector2Array(
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		)
		t[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(
			[Vector2(i, 0), Vector2(i, 0), Vector2(i, 0), Vector2(i, 0)]
		)
		t[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var voile := ArrayMesh.new()
		voile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		var mi := MeshInstance3D.new()
		mi.mesh = voile
		mi.material_override = _brume
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rayons.add_child(mi)


## Un téléphone modeste garde la lumière et les ombres, mais pas la brume.
func qualite(niveau: int) -> void:
	_rayons.visible = niveau >= 4
	_halos.visible = niveau >= 2
	_lampe.shadow_enabled = niveau >= 2
