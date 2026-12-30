class_name Empreintes
extends MultiMeshInstance3D
## Leurs petites pattes : mouillées, elles marquent le parquet quand ils rentrent de la pluie ; au
## jardin, on suit leurs pas dans la neige.

const COMBIEN := 64
const PAS := 30  ## après tant de pas, elles sont sèches

var _mouille := {}  ## qui : combien de pas encore
var _k := 0
var _t := 0.0
var _reste := 0.0
var _neige := false
var _m := ShaderMaterial.new()


func _init() -> void:
	name = "Empreintes"
	_m.shader = load("res://shaders/temps/traces.gdshader")
	var q := PlaneMesh.new()
	q.size = Vector2(0.034, 0.034)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = COMBIEN
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 5, 24))
	efface()


## Il rentre de la pluie ou de la neige.
func trempe(c: Chat) -> void:
	_mouille[c.qui] = PAS


## On change de lieu, ou il neige : les traces d'avant n'y sont plus.
func efface() -> void:
	for i in COMBIEN:
		multimesh.set_instance_custom_data(i, Color(-1000.0, 0, 0, 0))
	visible = false


func neige(oui: bool) -> void:
	_neige = oui


## Une patte se pose là. cap : vers où il marche.
func pas(c: Chat, ou: Vector3, cap: float) -> void:
	var reste := int(_mouille.get(c.qui, 0))
	var dans_la_neige := _neige and Lieux.au_jardin() and ou.y < 0.02
	if (reste <= 0 and not dans_la_neige) or (Lieux.au_jardin() and not dans_la_neige):
		return
	if not dans_la_neige:
		_mouille[c.qui] = reste - 1
	var fort := 0.85 if dans_la_neige else 0.75 * smoothstep(0.0, 0.7, float(reste) / PAS)
	var b := Basis(Vector3.UP, cap + PI + randf_range(-0.12, 0.12))
	multimesh.set_instance_transform(_k, Transform3D(b, Vector3(ou.x, ou.y + 0.004, ou.z)))
	multimesh.set_instance_custom_data(_k, Color(_t, fort, 1.0 if dans_la_neige else 0.0, 0))
	_k = (_k + 1) % COMBIEN
	_reste = 95.0 if dans_la_neige else 30.0
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_reste -= delta
	_m.set_shader_parameter("maintenant", _t)
	if _reste <= 0.0:
		visible = false
