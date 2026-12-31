class_name DansLeCarton
extends Node
## Très rarement, le carton bouge tout seul, et ce n'est pas un chat qui en sort.

enum { RIEN, BOUGE, SORT, PARLE, RENTRE }

const LARGE := 0.53  ## son dessin, en vrai (m)
const FOND := 0.045  ## où il s'arrête : le carton cache la suite
const RAREMENT := 0.06  ## chaque fois qu'on pose le carton
const PROMIS := 3  ## mais à la troisième fois, c'est sûr
const EN_PASSANT := 0.02  ## et chaque minute où il traîne là
const MOTS := [
	"Quoi ? Eux, ils ont le droit.",
	"Je comprends tout, maintenant.\nOn est vraiment bien, là-dedans.",
	"Il y a de la place pour deux, tu sais.\nEn se serrant.",
	"Ah, tu me cherchais ?\nMoi, je t'avais déjà trouvée.",
]

var s: Surprises
var en_cours := false

var _etape := RIEN
var _t := 0.0
var _posait := false
var _minute := 60.0
var _lui: MeshInstance3D
var _m: StandardMaterial3D
var _dessins: Array[Texture2D] = []
var _k := 0


func _init(les: Surprises) -> void:
	s = les
	name = "DansLeCarton"


func _process(delta: float) -> void:
	var c: Carton = s.salon.carton
	if c == null:
		return
	if _etape == RIEN:
		_attend(delta, c)
		return
	_t -= delta
	if not s.chez_nous() or c.ou_en_est != Carton.POSE or _un_chat_arrive():
		_fini(c)
		return
	_vit(c)


## Le carton vient d'être posé, ou il est là depuis un moment.
func _attend(delta: float, c: Carton) -> void:
	var pose := c.ou_en_est == Carton.POSE
	if not pose:
		_posait = c.ou_en_est in [Carton.ATTEND, Carton.TOMBE]
		return
	if _t > 0.0:  # il s'est caché dedans
		_t -= delta
		if _t <= 0.0:
			if s.libre() and not _un_chat_arrive() and Luciano.existe():
				commence()
			else:
				_t = 4.0
		return
	if _posait:
		_posait = false
		var sait: Dictionary = s.salon.partie.sait
		sait["cartons"] = int(sait.get("cartons", 0)) + 1
		if int(sait.cartons) == PROMIS or randf() < RAREMENT:
			_t = randf_range(3.0, 7.0)
		return
	_minute -= delta
	if _minute < 0.0:
		_minute = 60.0
		if randf() < EN_PASSANT:
			_t = 0.1


## Un chat est dedans, ou en l'air.
func _un_chat_arrive() -> bool:
	return s.salon.duo.chats.any(
		func(c: Chat) -> bool: return c.etage == Lieux.CARTON or c.allure.saut > 0.0
	)


func commence() -> void:
	_etape = BOUGE
	_t = 1.7
	_k = 0
	en_cours = true
	for g in ["", "_2"]:
		_dessins.append(load("res://prive/luciano_ville_%s%s.webp" % ["fier", g]))
	Bruitages.joue("carton", 0.35, 1.25, Carton.centre())


func _vit(c: Carton) -> void:
	var ou := Carton.centre()
	s.montre(ou + Vector3(0, 0.30, 0))
	for q: Chat in s.salon.duo.chats:
		q._regard_libre = ou + Vector3(0, 0.25, 0)
		q._t_regard = 0.4
	match _etape:
		BOUGE:
			var fort := smoothstep(1.7, 1.2, _t) * smoothstep(0.0, 0.25, _t)
			c.rotation = Vector3(sin(_t * 31.0) * 0.022, sin(_t * 23.0) * 0.05, 0) * fort
			if _t < 0.85 and _k == 0:
				_k = 1
				Bruitages.joue("carton", 0.3, 1.4, ou)
			if _t <= 0.0:
				c.rotation = Vector3.ZERO
				_sort(c)
		SORT, RENTRE:
			var k := clampf(_t / 0.42, 0.0, 1.0)
			var u := 1.0 - k if _etape == SORT else k
			_lui.position.y = _haut(u)
			_face_a_toi()
			if _t <= 0.0:
				if _etape == RENTRE:
					_fini(c)
				else:
					_parle()
		PARLE:
			_montre(int(maxf(0.0, _t - 2.2) / Luciano.POSE) % 2)
			_face_a_toi()
			if _t <= 0.0:
				_etape = RENTRE
				_t = 0.42
				Bruitages.joue("carton", 0.3, 1.1, ou)


## Il jaillit, il dépasse un peu, il retombe à sa place.
func _haut(u: float) -> float:
	var v := u - 1.0
	var elan := v * v * (2.7 * v + 1.7) + 1.0
	return FOND + (elan - 1.0) * LARGE * 0.92


func _sort(c: Carton) -> void:
	_etape = SORT
	_t = 0.42
	var q := QuadMesh.new()
	var haut := LARGE / Luciano.FORME * Luciano.BUSTE
	q.size = Vector2(LARGE, haut)
	q.center_offset = Vector3(0, haut * 0.5, 0)
	_m = StandardMaterial3D.new()
	_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m.uv1_scale = Vector3(1, Luciano.BUSTE, 1)
	_m.albedo_color = Color.WHITE.lerp(Color("8b86a6"), Heure.nuit() * 0.8)
	_lui = MeshInstance3D.new()
	_lui.mesh = q
	_lui.material_override = _m
	_lui.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_montre(0)
	c.add_child(_lui)
	_lui.position = Vector3(0, _haut(0.0), -0.02)
	_face_a_toi()
	Bruitages.joue("carton", 0.8, 1.0, Carton.centre())
	Bruits.joue("message")


func _parle() -> void:
	_etape = PARLE
	_t = 4.6
	var sait: Dictionary = s.salon.partie.sait
	var n := int(sait.get("carton_dit", 0))
	sait["carton_dit"] = n + 1
	s.salon.ui.bulle(MOTS[n % MOTS.size()], Luciano.portrait(""), 4.4)
	s.trouve("carton")


func _montre(k: int) -> void:
	_m.albedo_texture = _dessins[k]


## Un dessin à plat n'a qu'un bon côté.
func _face_a_toi() -> void:
	var v: Vector3 = s.salon.camera.global_position - _lui.global_position
	_lui.global_rotation = Vector3(0, atan2(v.x, v.z), 0)


func _fini(c: Carton) -> void:
	_etape = RIEN
	_t = 0.0
	en_cours = false
	_minute = 60.0
	c.rotation = Vector3.ZERO
	if _lui:
		_lui.queue_free()
		_lui = null
	_dessins.clear()
