class_name MiroirMalin
extends Node
## Wisti se regarde dans un miroir posé par terre. Il se trouve beau. Et son reflet lui fait un clin
## d'œil : il n'en revient pas. Il faut un grand miroir sur pied, ou une armoire à glace.

const COUCHE := 1 << 10  ## celle que voit la caméra du miroir
const DEVANT := 0.43  ## où il s'assoit, devant la glace (m)
const RECUL := 1.42
const DE_COTE := 0.46  ## la vue passe par-dessus son épaule (radians)
const CLIN := 2.7
const SURSAUT := 3.35
const PATTE := 6.1
const FIN := 9.6

var en_cours := false
var _s: Surprises
var _t := randf_range(45.0, 110.0)  ## avant la prochaine fois
var _u := -1.0
var _attente := 0.0
var _chat: Chat
var _glace := {}  ## {m, zone, ou, n} : le meuble, sa zone de miroir, son milieu, vers où il regarde
var _vue: SubViewport
var _camera: Camera3D
var _reflet: MeshInstance3D
var _recul := -1.0
var _cote := 1.0
var _fait := {}


func _init(s: Surprises) -> void:
	_s = s
	name = "MiroirMalin"
	process_priority = 90  # après la caméra de la pièce


func _process(delta: float) -> void:
	if en_cours:
		_attente += delta
		if _attente > 22.0 or not _s.chez_nous() or _abandonne():
			_arrete()
		else:
			_filme(delta)
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 5.0
	var c: Chat = _s.salon.duo.chats[0] if _s.chez_nous() else null
	if c == null or not _s.libre() or _s.scene() or not Duo.dispo(c) or not c.visible:
		return
	if c.etat in Chat.DORMEUSES or c.etage != Lieux.SOL or not commence():
		return
	_t = randf_range(400.0, 900.0)


## Les miroirs où un chat se voit, assis par terre.
static func glaces(salle: Salle) -> Array:
	var l := []
	for m: Meuble in salle.meubles:
		if m.o.get("y", 0.0) > 0.05 or m.ce.get("pose", "sol") != "sol":
			continue
		var z: int = m.ce.zones.find_custom(func(q: Array) -> bool: return q[0] == 8)
		if z < 0:
			continue
		var q := _plan(m, z)
		if not q.is_empty() and q.bas < 0.25:
			l.append(q)
	return l


## Le plan de la glace : son milieu et sa direction, d'après sa maille.
static func _plan(m: Meuble, zone: int) -> Dictionary:
	var a: Array = m.mesh.surface_get_arrays(0)
	var ou: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var teintes: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var milieu := Vector3.ZERO
	var n := Vector3.ZERO
	var aire := 0.0
	var bas := INF
	for i in range(0, tri.size(), 3):
		if int(teintes[tri[i]].r * 8.0) != zone:
			continue
		var p := ou[tri[i]]
		var v := (ou[tri[i + 2]] - p).cross(ou[tri[i + 1]] - p)
		if v.z < absf(v.x) or v.z < absf(v.y):  # la tranche et le dos ne reflètent rien
			continue
		var l := v.length()
		milieu += (p + ou[tri[i + 1]] + ou[tri[i + 2]]) / 3.0 * l
		n += v
		aire += l
		bas = minf(bas, minf(p.y, minf(ou[tri[i + 1]].y, ou[tri[i + 2]].y)))
	if aire < 0.1:
		return {}
	var tour := Basis(Vector3.UP, m.o.get("a", 0.0))
	return {m = m, zone = zone, ou = m.vers(milieu / aire), n = (tour * n).normalized(), bas = bas}


func commence() -> bool:
	var c: Chat = _s.salon.duo.chats[0]
	for g: Dictionary in glaces(_s.salon.piece.salle):
		var d: Vector3 = (g.n * Vector3(1, 0, 1)).normalized()
		var ou: Vector3 = g.ou * Vector3(1, 0, 1) + d * DEVANT * lerpf(1.0, c.taille, 0.5)
		if c.lieux.accessible(ou).distance_to(ou) > 0.08:
			continue
		_glace = g
		_chat = c
		_prepare()
		c.oublie()
		c._plan.append({fais = "va", vers = ou, allure = 0.45, cap = atan2(-d.x, -d.z)})
		c._plan.append(Envies.pose("assis", 0.9, 0.2))
		c._plan.append({fais = "farce", de = _se_regarde})
		return true
	return false


func _abandonne() -> bool:
	return ([_chat._etape] + _chat._plan).all(
		func(e: Dictionary) -> bool: return e.get("de", Callable()) != _se_regarde
	)


# ---------------------------------------------------------------- le reflet


func _prepare() -> void:
	en_cours = true
	_u = -1.0
	_attente = 0.0
	_fait.clear()
	_recul = _s.salon._recul_voulu
	var n: Vector3 = _glace.n
	var ici := angle_difference(atan2(n.x, n.z), _s.salon._lacet_voulu)
	_cote = 1.0 if ici >= 0.0 else -1.0
	for mi: Node in _chat.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers |= COUCHE
	_vue = SubViewport.new()
	_vue.transparent_bg = true
	_vue.world_3d = _s.salon.camera.get_world_3d()
	_vue.size = Vector2i(Vector2(_s.salon.ui.vue.size) * 0.7)
	_vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera = Camera3D.new()
	_camera.cull_mask = COUCHE
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_camera.environment = air
	_vue.add_child(_camera)
	add_child(_vue)
	_camera.make_current()
	_reflet = MeshInstance3D.new()
	_reflet.mesh = _glace.m.mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surprises/glace.gdshader")
	m.render_priority = 2
	m.set_shader_parameter("image", _vue.get_texture())
	m.set_shader_parameter("glace", _glace.zone)
	_reflet.material_override = m
	_reflet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glace.m.add_child(_reflet)


## De l'autre côté de la glace.
func _derriere(p: Vector3) -> Vector3:
	var n: Vector3 = _glace.n
	return p - n * 2.0 * (p - _glace.ou as Vector3).dot(n)


## La caméra du miroir est celle de la pièce, passée de l'autre côté : elle voit ce qu'il reflète.
func _filme(delta: float) -> void:
	var c: Camera3D = _s.salon.camera
	var n: Vector3 = _glace.n
	var m: ShaderMaterial = _reflet.material_override
	if _u >= 0.0:
		var tete := _chat.visage()
		var face: Vector3 = tete.lerp(_derriere(tete), 0.42)
		_s.montre(face + Vector3(0, -0.03, 0))
		if _s.salon._calme > 0.6:  # on touche l'écran : la vue est à toi
			_s.salon._t_vue = 0.0
			var vers := atan2(n.x, n.z) + DE_COTE * _cote
			var k := 1.0 - exp(-delta * 2.6)
			_s.salon._lacet_voulu = lerp_angle(_s.salon._lacet_voulu, vers, k)
			_s.salon._tangage_voulu = lerpf(_s.salon._tangage_voulu, 0.20, k)
			_s.salon._recul_voulu = lerpf(_s.salon._recul_voulu, RECUL, k)
	var devant := (c.global_position - _glace.ou as Vector3).dot(n) > 0.02
	var pres := _chat.position.distance_to(_glace.ou) < 1.5
	_vue.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if devant and pres else SubViewport.UPDATE_DISABLED
	)
	var force: float = m.get_shader_parameter("force") if _attente > delta else 0.0
	m.set_shader_parameter("force", move_toward(force, 1.0 if devant and pres else 0.0, delta * 2))
	var b := c.global_basis.orthonormalized()
	var r := func(v: Vector3) -> Vector3: return v - n * 2.0 * v.dot(n)
	_camera.global_transform = Transform3D(
		Basis(-r.call(b.x), r.call(b.y), r.call(b.z)), _derriere(c.global_position)
	)
	_camera.projection = c.projection
	_camera.fov = c.fov
	_camera.near = c.near
	_camera.far = c.far
	_camera.size = c.size
	_camera.frustum_offset = Vector2(-c.frustum_offset.x, c.frustum_offset.y)


# ---------------------------------------------------------------- la scène


## Assis devant la glace. Vrai quand il a fini.
func _se_regarde(delta: float) -> bool:
	if not en_cours:
		return true
	_u = maxf(_u, 0.0) + delta
	var c := _chat
	var g := c.allure.gestes
	var tete := c.visage()
	var lui := _derriere(tete)
	c._regard_libre = lui
	c._t_regard = 0.4
	c.vivant.vif = 0.8
	_une_fois("penche", 1.0, g.fait.bind("penche", 1.5))
	# le clin d'œil : on ne le voit que dans la glace
	var clin := smoothstep(0.0, 0.10, _u - CLIN) * (1.0 - smoothstep(0.46, 0.60, _u - CLIN))
	c.vivant.clin_d_oeil[0 if _cote > 0.0 else 1] = clin
	_une_fois("eclat", CLIN + 0.16, _brille)
	var m: ShaderMaterial = _reflet.material_override
	var b := (_u - CLIN - 0.16) / 0.55
	m.set_shader_parameter("brille", sin(clampf(b, 0.0, 1.0) * PI))
	_une_fois("sursaut", SURSAUT, _sursaute)
	if _u > SURSAUT:
		c.attention.arriere = 1.0 - smoothstep(0.4, 1.6, _u - SURSAUT)
	_une_fois("doute", SURSAUT + 1.2, g.fait.bind("penche", 1.2))
	# il s'approche, et touche la glace du bout de la patte : l'autre fait pareil
	var p := c.allure.prise
	p.penche = 0.55 * smoothstep(PATTE - 1.0, PATTE - 0.2, _u) * (1.0 - smoothstep(8.2, 8.8, _u))
	if _u > PATTE and _u < PATTE + 1.7:
		var n: Vector3 = _glace.n
		var la := tete.lerp(lui, 0.5) + Vector3(0, -0.05 * c.taille, 0)
		la += n.cross(Vector3.UP).normalized() * 0.03 * _cote
		var tape := smoothstep(0.35, 0.55, _u - PATTE)
		p.vise(0 if _cote < 0.0 else 1, la + n * lerpf(0.08, 0.012, tape), n, 18.0)
	elif _u > PATTE:
		p.lache()
	_une_fois("toc", PATTE + 0.55, func() -> void: Bruitages.joue("toc", 0.5, 1.25, tete, c))
	if _u > 8.6:  # et il te prend à témoin
		c._regard_libre = _s.salon.camera.global_position
	_une_fois("dit", 8.9, _temoin)
	if _u < FIN:
		return false
	_arrete()
	return true


func _une_fois(quoi: String, quand: float, fait: Callable) -> void:
	if _u >= quand and not _fait.has(quoi):
		_fait[quoi] = true
		fait.call()


func _brille() -> void:
	Bruits.joue("eclat")
	var c: Camera3D = _s.salon.camera
	var oeil := _derriere(_chat._pres("oeil.L" if _cote > 0.0 else "oeil.R", Vector3.ZERO))
	var n: Vector3 = _glace.n
	var d := oeil - c.global_position
	var la := c.global_position + d * ((_glace.ou - c.global_position as Vector3).dot(n) / d.dot(n))
	# au coin de l'œil
	la += (c.global_basis.y * 0.042 - c.global_basis.x * 0.040 * _cote) * _chat.taille
	(_reflet.material_override as ShaderMaterial).set_shader_parameter("eclat", la)


func _sursaute() -> void:
	_chat.allure.gestes.fait("sursaut", 1.1)
	_chat.excitation = 1.0
	Bruitages.joue("feule", 0.25, 1.35)
	if _s.salon.partie.vibrations:
		Input.vibrate_handheld(30, 0.5)


func _temoin() -> void:
	_chat.miaule(false)
	_s.trouve("miroir")
	_s.salon.ui.bulle("Tu as vu ? Son reflet\nlui a fait un clin d'œil !")


func _arrete() -> void:
	en_cours = false
	_u = -1.0
	_chat.vivant.clin_d_oeil = [0.0, 0.0]
	_chat.allure.prise.lache()
	_chat.allure.prise.penche = 0.0
	for mi: Node in _chat.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers &= ~COUCHE
	if _recul > 0.0 and absf(_s.salon._recul_voulu - RECUL) < 0.3:
		_s.salon._recul_voulu = _recul
	_vue.queue_free()
	if is_instance_valid(_reflet):
		var t := _reflet.create_tween()
		var m: ShaderMaterial = _reflet.material_override
		m.set_shader_parameter("image", null)
		t.tween_method(func(v: float) -> void: m.set_shader_parameter("force", v), 0.0, 0.0, 0.01)
		t.tween_callback(_reflet.queue_free)
