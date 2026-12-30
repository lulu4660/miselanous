class_name Lueurs
extends MultiMeshInstance3D
## Ce qui brille la nuit : le halo des ampoules, de la bougie et des réverbères, et les lucioles.

enum { AMPOULE, FLAMME, LUCIOLE }

const AUTOUR := 9.0  ## les lucioles de la promenade : pas plus loin que ça
const CHAUD := Color(1.0, 0.56, 0.22)
const VERT := Color(0.80, 1.0, 0.30)
const GLOBE := Vector3(2.24, 0.678, -1.72)  ## PROVISOIRE
const GLOBE_LARGE := 0.094
const ABAT_JOUR := Vector3(2.05, 1.37, -0.86)  ## PROVISOIRE
const BOUGIE := Vector3(-0.52, 0.125, -1.28)  ## PROVISOIRE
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


## Les lampes d'une pièce : un halo autour de chaque ampoule, de chaque flamme.
static func de(salle: Salle) -> Lueurs:
	var p := []
	for l in salle.lampes():
		var c := CHAUD * clampf(0.30 + 0.45 * (l.couleur.x as float), 0.3, 0.9)
		if l.abat > 0.5:
			p.append([l.ou, 0.62, CHAUD * 0.30, 0.24, AMPOULE])
		elif l.flamme:
			p.append([l.ou, 0.24, CHAUD * 0.75, 0.05, FLAMME])
		else:
			p.append([l.ou, maxf(l.halo, 0.30), c, 0.05 + l.rayon, AMPOULE])
	for m in salle.meubles:
		for h: Array in m.ce.get("halos", []):
			var genre := FLAMME if h.size() > 5 and h[5] > 0 else AMPOULE
			p.append([m.vers(Vector3(h[0], h[1], h[2])), h[3], CHAUD * (h[4] as float), 0.03, genre])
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
