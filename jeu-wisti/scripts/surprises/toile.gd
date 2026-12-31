class_name Toile
extends MeshInstance3D
## La toile d'un portrait dont les yeux suivent les chats ; s'il n'y en a pas, c'est toi qu'il
## regarde. De temps en temps, il fait un clin d'œil.

const IMAGE := "res://prive/roi.png"
const LARGE := Vector2(0.0115, 0.0042)  ## jusqu'où vont ses yeux (dans l'image)

var m := ShaderMaterial.new()
var _regard := Vector2.ZERO
var _t := 0.0
var _clin := 25.0


static func existe() -> bool:
	return ResourceLoader.exists(IMAGE)


## ou : [large, haute, sa profondeur dans le cadre].
func _init(ou: Array) -> void:
	mesh = _maille(Vector2(ou[0], ou[1]))
	position.z = ou[2]
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	m.shader = load("res://shaders/maison/meuble_regard.gdshader")
	m.set_shader_parameter("image", load(IMAGE))
	m.set_shader_parameter("yeux", load("res://prive/roi_yeux.png"))
	material_override = m


static func _maille(t: Vector2) -> Mesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var p := PackedVector3Array()
	for q in uv:
		p.append(Vector3((q.x - 0.5) * t.x, (0.5 - q.y) * t.y, 0))
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array(
		[Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	)
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv
	var c := Color(0.0627, 0.97, 0.0)
	a[Mesh.ARRAY_COLOR] = PackedColorArray([c, c, c, c])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r


func _process(delta: float) -> void:
	_t -= delta
	_clin -= delta
	var vers := _regard
	if _t < 0.0 or _regard != Vector2.ZERO:
		vers = _vers_qui()
	var avant := _regard
	# un œil ne glisse pas : il saute d'un endroit à l'autre
	if _t < 0.0 and vers.distance_to(_regard) > 0.10:
		_regard = _regard.lerp(vers, 1.0 - exp(-delta * 26.0))
		if vers.distance_to(_regard) < 0.03:
			_t = randf_range(0.25, 0.6)
	if _regard != avant:
		m.set_shader_parameter("regard", _regard * LARGE)
	if _clin < 0.28:
		m.set_shader_parameter("clin", 1.0 if _clin > 0.0 else 0.0)
		if _clin <= 0.0:
			_clin = randf_range(35.0, 90.0)


## Le chat le plus près, sinon toi : de -1 à 1, à droite et en bas.
func _vers_qui() -> Vector2:
	var mieux := INF
	var ou := Vector3.ZERO
	for c: Node in get_tree().get_nodes_in_group("chats"):
		var d: float = (c as Node3D).global_position.distance_to(global_position)
		if (c as Node3D).visible and d < mieux:
			mieux = d
			ou = (c as Node3D).global_position + Vector3(0, 0.2, 0)
	if mieux == INF:
		ou = get_viewport().get_camera_3d().global_position
	var p := to_local(ou)
	var z := maxf(p.z, 0.15)
	return Vector2(clampf(atan2(p.x, z) / 0.95, -1, 1), clampf(atan2(-p.y, z) / 0.8, -1, 1))
