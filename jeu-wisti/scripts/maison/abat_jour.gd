class_name AbatJour
extends Node
## Le soir, les ombres de tous les meubles sous la lampe la plus forte, sur le sol et les quatre
## murs : leurs vrais triangles, projetés depuis l'ampoule (shaders/ombres/meubles.gdshader). Tant
## que rien ne bouge, l'image reste : elle ne coûte alors plus rien.

const COTE := 1024
const PLACES: Array[Vector4] = [
	Vector4(0, 0, 1, 0.5),
	Vector4(0, 0.5, 0.5, 0.25),
	Vector4(0.5, 0.5, 0.5, 0.25),
	Vector4(0, 0.75, 0.5, 0.25),
	Vector4(0.5, 0.75, 0.5, 0.25)
]

var _plats := SubViewport.new()
var _doux := SubViewport.new()
var _m: Array[ShaderMaterial] = []  ## le sol, puis chaque mur
var _m_doux := ShaderMaterial.new()
var _formes := Node3D.new()
var _suivis: Array[Array] = []  ## chaque forme, et le meuble qu'elle suit


func _init() -> void:
	_doux.size = Vector2i(COTE, COTE)
	_doux.disable_3d = true
	_doux.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_m_doux.shader = load("res://shaders/ombres/meubles_doux.gdshader")
	_m_doux.set_shader_parameter("places", PackedVector4Array(PLACES))
	var r := ColorRect.new()
	r.size = Vector2(COTE, COTE)
	r.material = _m_doux
	_doux.add_child(r)
	add_child(_doux)
	_plats.size = Vector2i(COTE, COTE)
	_plats.own_world_3d = true
	_plats.use_hdr_2d = true
	_plats.positional_shadow_atlas_size = 0
	_plats.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_plats.world_3d = World3D.new()
	_plats.world_3d.environment = Ombres.noir()
	var oeil := Camera3D.new()
	_plats.add_child(oeil)
	_plats.add_child(_formes)
	_doux.add_child(_plats)
	_m_doux.set_shader_parameter("plats", _plats.get_texture())
	for i in PLACES.size():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ombres/meubles.gdshader")
		m.set_shader_parameter("place", PLACES[i])
		if i:
			_m[i - 1].next_pass = m
		_m.append(m)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("ombre_lampe", _doux.get_texture())


## lampe : celle de Salle.lampes(), ou rien. large : la demi-largeur de ce qui éclaire (m).
func regle(salle: Salle, lampe: Dictionary, large: float) -> void:
	for f in _formes.get_children():
		f.queue_free()
	_suivis.clear()
	if lampe.is_empty():
		return
	for q in salle.meubles:
		if q != lampe.meuble and q.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_ajoute(q)
	_cadre(salle, lampe.ou, large)
	_plats.render_target_update_mode = SubViewport.UPDATE_ONCE
	_doux.render_target_update_mode = SubViewport.UPDATE_ONCE


## On promène un meuble : son ombre va avec lui.
func suit() -> void:
	for s in _suivis:
		if is_instance_valid(s[1]):
			s[0].global_transform = s[1].global_transform
	if not _suivis.is_empty():
		_plats.render_target_update_mode = SubViewport.UPDATE_ONCE
		_doux.render_target_update_mode = SubViewport.UPDATE_ONCE


func _ajoute(q: Meuble) -> void:
	for morceau: MeshInstance3D in [q, q.vert]:
		if morceau == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = morceau.mesh
		mi.material_override = _m[0]
		mi.custom_aabb = AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0)
		_formes.add_child(mi)
		mi.global_transform = morceau.global_transform
		_suivis.append([mi, morceau])


func _cadre(salle: Salle, ou: Vector3, large: float) -> void:
	var b := salle.bornes
	var tailles := PackedVector2Array([b.size])
	for i in PLACES.size():
		var n := Vector3.UP if i == 0 else (Salle.VERS[i - 1] as Vector3)
		var coin := Vector3(b.position.x, 0, b.position.y)
		var u := Vector3(1.0 / b.size.x, 0, 0)
		var v := Vector3(0, 0, 1.0 / b.size.y)
		if i:
			v = Vector3(0, 1.0 / salle.haut, 0)
			if Salle.en_travers(i - 1):
				coin.z = salle.plan_du_mur(i - 1)
				tailles.append(Vector2(b.size.x, salle.haut))
			else:
				coin.x = salle.plan_du_mur(i - 1)
				u = Vector3(0, 0, 1.0 / b.size.y)
				tailles.append(Vector2(b.size.y, salle.haut))
		_m[i].set_shader_parameter("ampoule", Vector4(ou.x, ou.y, ou.z, large))
		_m[i].set_shader_parameter("normale", n)
		_m[i].set_shader_parameter("loin", maxf((ou - coin).dot(n), 0.05))
		_m[i].set_shader_parameter("coin", coin)
		_m[i].set_shader_parameter("bord_u", u)
		_m[i].set_shader_parameter("bord_v", v)
	_m_doux.set_shader_parameter("tailles", tailles)
