class_name Harnais
extends MeshInstance3D
## Le harnais de promenade, taillé sur son corps (atelier/quartier/harnais.py). Il suit la peau.

var _chat: Chat
var _os: String
var _ecart: Vector3


func _init(chat: Chat) -> void:
	_chat = chat
	mesh = load("res://decor/quartier/harnais.res")
	var peau := chat._maille
	skin = peau.skin
	skeleton = NodePath("..")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dehors/harnais.gdshader")
	m.set_shader_parameter("murs", load("res://decor/quartier/autour.hdr"))
	material_override = m
	extra_cull_margin = 0.3
	_os = mesh.get_meta("os")
	var repos := chat.squelette.get_bone_global_rest(chat.squelette.find_bone(_os))
	_ecart = mesh.get_meta("attache") - repos.origin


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
	return _chat._pres(_os, _ecart)
