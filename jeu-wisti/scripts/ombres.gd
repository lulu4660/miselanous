class_name Ombres
extends Node
## Les ombres des chats sur ce qu'ils ont sous les pattes, projetées en direct à partir de leur vrai
## corps, dans l'axe de la fenêtre ou de la lampe : nettes au contact, douces plus loin. Deux
## petites images par battement (shaders/ombres), relues par le sol et les meubles. Le soleil a
## son ombre à part : celle du moteur, où passent aussi les meubles (lumieres.gd).

const CASE := 256  ## un carreau de sol, en points
const TAILLE := 1.7  ## et en mètres (aussi dans lumiere_piece.gdshaderinc)
const RANGEES := 3  ## la lumière, le dessus, le reflet
const EPAIS := 1.15  ## avec son poil, son corps est un peu plus gros que ses boules
const VITE := 7.0  ## il saute sur un meuble : son ombre s'éteint en bas et s'allume en haut (1/s)
const PERSONNE := Vector4(0, 0, -99, 0)

var _plats := SubViewport.new()
var _doux := SubViewport.new()
var _oeil := Camera3D.new()
var _m: Array[ShaderMaterial] = []  ## par carreau puis par rangée
var _eux: Array[MeshInstance3D] = [null, null]
var _qui: Array[Chat] = [null, null]
var _plans := PackedFloat32Array([0.0, 0.0])  ## la hauteur de ce qui porte son ombre
var _forces := PackedFloat32Array([0.0, 0.0])
var _m_doux: ShaderMaterial
var _boules := PackedVector4Array()
var _source := Vector4(0, 2.4, 0, 0.3)


func _init() -> void:
	_doux.size = Vector2i(CASE * 2, CASE * 2)
	_doux.disable_3d = true
	_doux.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ombres/doux.gdshader")
	m.set_shader_parameter("taille", TAILLE)
	_boules.resize(10)
	_m_doux = m
	var r := ColorRect.new()
	r.size = Vector2(_doux.size)
	r.material = m
	_doux.add_child(r)
	add_child(_doux)
	# dans l'autre, pour être dessinée la première
	_plats.size = Vector2i(CASE * 2, CASE * RANGEES)
	_plats.own_world_3d = true
	_plats.use_hdr_2d = true
	_plats.msaa_3d = Viewport.MSAA_DISABLED
	_plats.positional_shadow_atlas_size = 0
	_plats.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_plats.world_3d = World3D.new()
	_plats.world_3d.environment = noir()
	_plats.add_child(_oeil)
	_doux.add_child(_plats)
	m.set_shader_parameter("plats", _plats.get_texture())
	for i in 2 * RANGEES:
		var plat := ShaderMaterial.new()
		plat.shader = load("res://shaders/ombres/plat.gdshader")
		var coin := Vector2(i / RANGEES, i % RANGEES) / Vector2(2, RANGEES)
		plat.set_shader_parameter("place", Vector4(coin.x, coin.y, 0.5, 1.0 / RANGEES))
		if i:
			_m[i - 1].next_pass = plat
		_m.append(plat)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("ombres_ici", _doux.get_texture())
	sans_personne()


func _exit_tree() -> void:
	sans_personne()


static func noir() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	return e


## D'où vient la lumière la plus forte : la fenêtre ou la lampe (xyz, et sa demi-largeur).
func vient_de(source: Vector4) -> void:
	_source = source


## Où il est maintenant. lequel : 0 ou 1. oeil : d'où on regarde, pour son reflet au sol.
func suit(lequel: int, chat: Chat, oeil: Vector3) -> void:
	if _qui[lequel] != chat:
		_adopte(lequel, chat)
	var ou := chat.global_position
	var sol: float = chat.allure.hauteur.call(ou)
	var change := absf(sol - _plans[lequel]) > 0.03
	var delta := get_process_delta_time()
	_forces[lequel] = move_toward(_forces[lequel], 0.0 if change else 1.0, delta * VITE)
	if _forces[lequel] <= 0.0 or not change:
		_plans[lequel] = sol
	var plan := _plans[lequel]
	_eux[lequel].global_transform = chat.squelette.global_transform
	# le carreau suit son ombre : elle part à l'opposé de la lumière
	var fuite := Vector2(ou.x - _source.x, ou.z - _source.z)
	var pente := 0.30 / maxf(_source.y - plan - 0.30, 0.25)
	var milieu := Vector2(ou.x, ou.z) + (fuite * pente * 0.5).limit_length(TAILLE * 0.24)
	var cote := Vector2(oeil.x - ou.x, oeil.z - ou.z).limit_length(TAILLE * 0.30)
	var pas := TAILLE / CASE  # il avance d'un point entier : le bord de l'ombre ne frémit pas
	milieu = milieu.snappedf(pas)
	var reflet := (Vector2(ou.x, ou.z) + cote).snappedf(pas)
	for i in RANGEES:
		var m := _m[lequel * RANGEES + i]
		var c := reflet if i == 2 else milieu
		m.set_shader_parameter("cadre", Vector4(c.x, c.y, plan, 1.0 / TAILLE))
	for i in chat._corps.size():
		var c := chat._corps[i]
		_boules[lequel * 5 + i] = Vector4(c.x - milieu.x, c.y - plan, c.z - milieu.y, c.w * EPAIS)
	_m_doux.set_shader_parameter("corps", _boules)
	_m[lequel * RANGEES].set_shader_parameter("d_ou", _source)
	_m[lequel * RANGEES + 2].set_shader_parameter("d_ou", Vector4(oeil.x, oeil.y, oeil.z, -2.0))
	_oeil.global_position = Vector3(ou.x, 6.0, ou.z)
	var q := str(lequel + 1)
	RenderingServer.global_shader_parameter_set(
		"ombre_" + q, Vector4(milieu.x, milieu.y, plan, _forces[lequel])
	)
	RenderingServer.global_shader_parameter_set("reflet_" + q, reflet)
	var a := chat._os("bassin")
	var b := chat._os("cou1")
	RenderingServer.global_shader_parameter_set("corps_" + q, Vector4(a.x, a.z, b.x, b.z))


func sans_personne() -> void:
	for i in 2:
		sans_lui(i)
	_plats.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_doux.render_target_update_mode = SubViewport.UPDATE_DISABLED


func sans_lui(i: int) -> void:
	if _eux[i]:
		_eux[i].queue_free()
		if is_instance_valid(_qui[i]):
			Robe.rend_silhouette(_qui[i], _eux[i])
	_eux[i] = null
	_qui[i] = null
	_forces[i] = 0.0
	RenderingServer.global_shader_parameter_set("ombre_%d" % (i + 1), PERSONNE)


func _adopte(lequel: int, chat: Chat) -> void:
	if _eux[lequel]:
		_eux[lequel].queue_free()
		if is_instance_valid(_qui[lequel]):
			Robe.rend_silhouette(_qui[lequel], _eux[lequel])
	_qui[lequel] = chat
	var mi := Robe.silhouette(chat)
	mi.material_override = _m[0]
	mi.custom_aabb = AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0)
	_plats.add_child(mi)
	mi.skeleton = mi.get_path_to(chat.squelette)
	_eux[lequel] = mi
	_plats.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_doux.render_target_update_mode = SubViewport.UPDATE_ALWAYS
