class_name Rais
extends Node
## Le soleil tel qu'il sort des fenêtres : une petite image, vue par le soleil lui-même
## (shaders/ombres/rais.gdshader). Le sol, les murs, les meubles et les chats la relisent.

const COTE := 512
const TOUTES := 4  ## jamais plus de vitres au soleil
const MARGE := 0.06  ## du noir tout autour (m)

var vers := Vector3.DOWN  ## où vont les rayons

var _vue := SubViewport.new()
var _m := ShaderMaterial.new()
var _tour := 0


func _init() -> void:
	_vue.size = Vector2i(COTE, COTE)
	_vue.disable_3d = true
	_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	_m.shader = load("res://shaders/ombres/rais.gdshader")
	_m.set_shader_parameter("feuillage", load("res://decor/feuillage.png"))
	_m.set_shader_parameter("ombrage", load("res://maison/ombrage.webp"))
	var r := ColorRect.new()
	r.size = Vector2(COTE, COTE)
	r.material = _m
	_vue.add_child(r)
	add_child(_vue)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("rais_ici", _vue.get_texture())


## Les feuilles bougent doucement : une image sur deux suffit.
func _process(_delta: float) -> void:
	_tour = 1 - _tour
	if _tour == 0:
		_vue.render_target_update_mode = SubViewport.UPDATE_ONCE


## ouvertes : les vitres par où il entre. L'image est cadrée au plus juste autour d'elles.
func regle(salle: Salle, ouvertes: Array[Dictionary]) -> void:
	var dehors := salle.a_ciel_ouvert()
	set_process(dehors or not ouvertes.is_empty())
	var d := -vers.normalized()
	var a := (Vector3.UP.cross(d) if absf(d.y) < 0.99 else Vector3.RIGHT).normalized()
	var b := d.cross(a)
	var points: Array[Vector2] = []
	var l := PackedVector4Array()
	for v in ouvertes.slice(0, TOUTES):
		l.append_array(salle.nombres(v))
		for coin: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			var p := salle.sur_le_mur(v.m, v.u + v.demi * coin.x, lerpf(v.bas, v.haut, coin.y))
			points.append(Vector2(p.dot(a), p.dot(b)))
	if dehors:  # tout le jardin, jusqu'en haut des arbres
		var t := salle.bornes.grow(2.0)
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var q := t.position + t.size * c
			for y: float in [0.0, 2.6]:
				points.append(Vector2(Vector3(q.x, y, q.y).dot(a), Vector3(q.x, y, q.y).dot(b)))
	var cadre := Rect2(points[0] if points else Vector2.ZERO, Vector2.ZERO)
	for q in points:
		cadre = cadre.expand(q)
	cadre = cadre.grow(MARGE)
	_m.set_shader_parameter("combien", -1 if dehors else l.size() / 2)
	_m.set_shader_parameter(
		"cadre", Vector4(cadre.position.x, cadre.position.y, cadre.size.x, cadre.size.y)
	)
	l.resize(TOUTES * 2)
	_m.set_shader_parameter("vitres", l)
	_m.set_shader_parameter("vers_lui", d)
	_m.set_shader_parameter("coin", a * cadre.position.x + b * cadre.position.y)
	_m.set_shader_parameter("bord_u", a * cadre.size.x)
	_m.set_shader_parameter("bord_v", b * cadre.size.y)
	var u := a / cadre.size.x
	var w := b / cadre.size.y
	RenderingServer.global_shader_parameter_set(
		"rais_a", Vector4(u.x, u.y, u.z, -cadre.position.x / cadre.size.x)
	)
	RenderingServer.global_shader_parameter_set(
		"rais_b", Vector4(w.x, w.y, w.z, -cadre.position.y / cadre.size.y)
	)
	_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
