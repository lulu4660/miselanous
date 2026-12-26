class_name Lueurs
extends MultiMeshInstance3D
## Ce qui brille la nuit : le halo des ampoules, de la bougie et des réverbères, et les lucioles.

enum { AMPOULE, FLAMME, LUCIOLE }

const AUTOUR := 9.0  ## les lucioles de la promenade : pas plus loin que ça
const CHAUD := Color(1.0, 0.56, 0.22)
const VERT := Color(0.80, 1.0, 0.30)
## Les ampoules du salon (decor/meubles.glb) : la guirlande de la porte, celle du buffet.
const PORTE := -1.86
const GUIRLANDE: Array[Vector2] = [
	Vector2(-1.899, 2.224),
	Vector2(-1.738, 2.134),
	Vector2(-1.576, 2.060),
	Vector2(-1.415, 2.002),
	Vector2(-1.253, 1.960),
	Vector2(-1.092, 1.935),
	Vector2(-0.930, 1.925),
	Vector2(-0.768, 1.932),
	Vector2(-0.607, 1.954),
	Vector2(-0.445, 1.993),
	Vector2(-0.284, 2.048),
	Vector2(-0.122, 2.119),
	Vector2(0.039, 2.206),
]
const MUR := -1.97
const AU_MUR: Array[Vector2] = [
	Vector2(0.205, 1.330),
	Vector2(0.315, 1.191),
	Vector2(0.425, 1.094),
	Vector2(0.535, 1.038),
	Vector2(0.645, 1.023),
	Vector2(0.755, 1.049),
	Vector2(0.865, 1.116),
	Vector2(0.975, 1.225),
]
const ABAT_JOUR := Vector3(2.05, 1.37, -0.86)
const GLOBE := Vector3(2.24, 0.678, -1.72)
const GLOBE_LARGE := 0.10
const BOUGIE := Vector3(-0.52, 0.125, -1.28)

var force := 1.0:
	set(f):
		force = f
		visible = f > 0.01
		_m.set_shader_parameter("force", f)

var _m := ShaderMaterial.new()


## points : [où, rayon, couleur, combien il avance vers l'œil, sorte]
func _init(points: Array) -> void:
	_m.shader = load("res://shaders/lueur.gdshader")
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_offset = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = points.size()
	for i in points.size():
		var p: Array = points[i]
		var t := Basis.from_scale(Vector3.ONE * p[1])
		mm.set_instance_transform(i, Transform3D(t, p[0]))
		mm.set_instance_color(i, p[2])
		mm.set_instance_custom_data(i, Color(fmod(i * 0.6180, 1.0), p[3], p[4]))
	multimesh = mm
	extra_cull_margin = 1.0


## Le salon : ses lampes.
static func salon() -> Lueurs:
	var p := []
	for a in GUIRLANDE:
		p.append([Vector3(a.x, a.y, PORTE), 0.13, CHAUD * 0.85, 0.03, AMPOULE])
	for a in AU_MUR:
		p.append([Vector3(a.x, a.y, MUR), 0.12, CHAUD * 0.80, 0.03, AMPOULE])
	p.append([ABAT_JOUR, 0.62, CHAUD * 0.30, 0.24, AMPOULE])
	p.append([GLOBE, 0.34, CHAUD * 0.45, 0.10, AMPOULE])
	p.append([BOUGIE, 0.24, CHAUD * 0.75, 0.05, FLAMME])
	return Lueurs.new(p)


## Des lucioles : au jardin derrière la porte (en couleur de nuit), ou autour de nous en promenade.
static func lucioles(combien: int, centre: Vector3, large: Vector3) -> Lueurs:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 11
	var p := []
	for i in combien:
		var d := Vector3(hasard.randf() - 0.5, hasard.randf() - 0.5, hasard.randf() - 0.5)
		p.append([centre + d * large, hasard.randf_range(0.035, 0.055), VERT * 1.3, 0.0, LUCIOLE])
	return Lueurs.new(p)


## En promenade, elles nous suivent.
func suivent(ou: Vector3, large: Vector3) -> void:
	_m.set_shader_parameter("autour", ou)
	_m.set_shader_parameter("etendue", large)
	custom_aabb = AABB(ou - large, large * 2.0)


static func reverberes() -> Lueurs:
	var p := []
	for r in HeureDehors.REVERBERES:
		p.append([r, 0.95, CHAUD * 0.62, 0.20, AMPOULE])
	return Lueurs.new(p)
