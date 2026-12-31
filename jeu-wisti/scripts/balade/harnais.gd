class_name Harnais
extends MeshInstance3D
## Le harnais de promenade, taillé sur son corps (atelier/quartier/harnais.py), ou son nœud de fête
## (noeud.py). Il suit la peau.

var _chat: Chat
var _os: String
var _attache: Vector3  ## l'anneau, au repos
var _liens: Array[Vector2i] = []  ## os de la peau et du squelette qui le portent
var _poids := PackedFloat32Array()
var _formes := PackedVector3Array()  ## ce que chaque forme de la peau le déplace


func _init(chat: Chat, quoi := "harnais") -> void:
	_chat = chat
	mesh = load("res://decor/quartier/%s%s.res" % [quoi, "_bibou" if chat.qui == "bibou" else ""])
	var peau := chat._maille
	skin = peau.skin
	skeleton = NodePath("..")
	var m := ShaderMaterial.new()
	if quoi == "harnais":
		m.shader = load("res://shaders/dehors/harnais.gdshader")
		m.set_shader_parameter("murs", Robe.plie(load("res://decor/quartier/autour.hdr")))
	else:
		m.shader = load("res://shaders/surprises/noeud.gdshader")
	material_override = m
	extra_cull_margin = 0.3
	_os = mesh.get_meta("os")
	_attache = mesh.get_meta("attache")
	_accroche()


## Le lui met, ou le lui enlève.
func porte(oui: bool) -> void:
	visible = oui
	_chat._souples.erase(self)
	if oui:
		_chat._souples.append(self)
		for k in mesh.get_blend_shape_count():
			set_blend_shape_value(k, _chat._maille.get_blend_shape_value(k))


## L'anneau où s'accroche la laisse, dans le monde.
func anneau() -> Vector3:
	var s := _chat.squelette
	var p := _attache
	for k in _formes.size():
		p += _formes[k] * get_blend_shape_value(k)
	var ou := Vector3.ZERO
	for i in _liens.size():
		var l := _liens[i]
		ou += (s.get_bone_global_pose(l.y) * (skin.get_bind_pose(l.x) * p)) * _poids[i]
	return s.global_transform * ou


## L'anneau bouge avec le cuir qui le porte : les mêmes os, les mêmes poids, les mêmes formes.
func _accroche() -> void:
	var a := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var k := 0
	for i in pts.size():
		if pts[i].distance_squared_to(_attache) < pts[k].distance_squared_to(_attache):
			k = i
	var par: int = a[Mesh.ARRAY_BONES].size() / pts.size()
	for i in par:
		var w: float = a[Mesh.ARRAY_WEIGHTS][k * par + i]
		if w > 0.001:
			var b: int = a[Mesh.ARRAY_BONES][k * par + i]
			var os := _chat.squelette.find_bone(skin.get_bind_name(b))
			_liens.append(Vector2i(b, os if os >= 0 else skin.get_bind_bone(b)))
			_poids.append(w)
	for f: Array in (mesh as ArrayMesh).surface_get_blend_shape_arrays(0):
		_formes.append(f[Mesh.ARRAY_VERTEX][k] - pts[k])
