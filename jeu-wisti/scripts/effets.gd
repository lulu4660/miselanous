class_name Effets
extends Node3D
## Ce qui brille, vole ou s'ouvre un instant : les étincelles quand il est content, la poussière
## quand il tombe, et l'anneau posé au sol.

const POUSSIERE := Color(1.0, 0.94, 0.82)

var marque: MeshInstance3D  ## l'anneau : là où tu l'appelles, là où il se poserait

var _etincelles: CPUParticles3D
var _nuages: Array[CPUParticles3D] = []
var _suivant := 0


func _init() -> void:
	_etincelles = _grains(6, 1.4, 0.018, Color(1.0, 0.90, 0.66), 1.6)
	_etincelles.spread = 55.0
	_etincelles.explosiveness = 0.7
	_etincelles.initial_velocity_min = 0.05
	_etincelles.initial_velocity_max = 0.13
	_etincelles.gravity = Vector3(0, 0.03, 0)
	_etincelles.emission_sphere_radius = 0.04
	for i in 2:
		var n := _grains(9, 0.75, 0.085, POUSSIERE, 2.4)
		n.spread = 84.0
		n.explosiveness = 0.95
		n.flatness = 0.55
		n.gravity = Vector3(0, -0.05, 0)
		n.damping_min = 0.9
		n.damping_max = 1.6
		n.emission_sphere_radius = 0.05
		var gonfle := Curve.new()
		gonfle.add_point(Vector2(0, 0.35))
		gonfle.add_point(Vector2(1, 1.0))
		n.scale_amount_curve = gonfle
		_nuages.append(n)
	_fait_marque()


func _fait_marque() -> void:
	var anneau := TorusMesh.new()
	anneau.inner_radius = 0.075
	anneau.outer_radius = 0.085
	anneau.rings = 40
	anneau.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.96, 0.86, 0.85)
	marque = MeshInstance3D.new()
	marque.mesh = anneau
	marque.material_override = m
	marque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marque.visible = false
	add_child(marque)


## Des grains de lumière tout doux. fond : plus c'est grand, plus le bord est flou.
func _grains(
	combien: int, vie: float, taille: float, couleur: Color, fond: float
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = combien
	p.lifetime = vie
	p.direction = Vector3.UP
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var q := QuadMesh.new()
	q.size = Vector2(taille, taille)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var im := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			im.set_pixel(x, y, Color(couleur, pow(maxf(0.0, 1.0 - r), fond)))
	im.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(im)
	q.material = m
	p.mesh = q
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 0.9))
	fondu.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fondu
	add_child(p)
	return p


## Il est content.
func brille(p: Vector3) -> void:
	if not _etincelles.emitting:
		_etincelles.position = p
		_etincelles.restart()


## Il vient de tomber là : la poussière se soulève, comme dans un rayon de soleil.
func poussiere(p: Vector3, force: float) -> void:
	var n := _nuages[_suivant]
	_suivant = 1 - _suivant
	n.position = p + Vector3(0, 0.015, 0)
	n.color = Color(1, 1, 1, lerpf(0.12, 0.42, force))
	n.initial_velocity_min = lerpf(0.12, 0.35, force)
	n.initial_velocity_max = lerpf(0.30, 0.85, force)
	n.restart()


## L'anneau s'ouvre là où tu l'as appelé.
func appelle(p: Vector3) -> void:
	marque.position = p + Vector3(0, 0.012, 0)
	marque.visible = true
	marque.scale = Vector3.ONE * 0.4
	marque.transparency = 0.0
	var t := create_tween()
	t.set_parallel().tween_property(marque, "scale", Vector3.ONE, 0.55).set_ease(Tween.EASE_OUT)
	t.tween_property(marque, "transparency", 1.0, 0.55)
	t.chain().tween_callback(marque.hide)


## On le porte : l'anneau dit où il se poserait (haut : de combien il est au-dessus).
func dessous(p: Vector3, haut: float, bat: float, montre: bool) -> void:
	marque.visible = montre and haut > 0.08
	marque.position = p + Vector3(0, 0.014, 0)
	marque.scale = Vector3.ONE * (1.25 + 0.08 * bat)
	marque.transparency = lerpf(0.9, 0.25, smoothstep(0.08, 0.25, haut))
