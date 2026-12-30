class_name Bulles
extends Node3D
## Des bulles de savon. On garde le doigt posé, elles s'envolent ; elles flottent, frôlent les
## meubles, et éclatent : par terre, toutes seules, ou sous sa patte.

signal eclate(par_lui: bool, ou: Vector3)

const PLEIN := 16
const CADENCE := 0.17  ## une bulle de plus toutes les… (s)
const PORTEE := 0.78  ## plus haut, il ne fait que regarder (m)
const PATTE := 0.034

var cible := -1  ## celle qu'il a choisie

var _bulles: Array[Dictionary] = []  ## {ou, vit, r, vie, graine, ne}
var _mailles: MultiMesh
var _gouttes: CPUParticles3D
var _souffle := 0.0
var _t := 0.0


func _init() -> void:
	_mailles = MultiMesh.new()
	_mailles.transform_format = MultiMesh.TRANSFORM_3D
	_mailles.use_custom_data = true
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 24
	s.rings = 12
	_mailles.mesh = s
	_mailles.instance_count = PLEIN
	_mailles.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = _mailles
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bulle.gdshader")
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-3.5, 0, -3), Vector3(7, 3, 7))
	add_child(i)
	_gouttes = CPUParticles3D.new()
	_gouttes.emitting = false
	_gouttes.one_shot = true
	_gouttes.amount = 9
	_gouttes.lifetime = 0.34
	_gouttes.explosiveness = 1.0
	_gouttes.spread = 180.0
	_gouttes.initial_velocity_min = 0.25
	_gouttes.initial_velocity_max = 0.6
	_gouttes.gravity = Vector3(0, -2.5, 0)
	var g := SphereMesh.new()
	g.radius = 0.0013
	g.height = 0.0026
	g.radial_segments = 6
	g.rings = 3
	var eau := StandardMaterial3D.new()
	eau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eau.albedo_color = Color(0.92, 0.97, 1.0)
	g.material = eau
	_gouttes.mesh = g
	add_child(_gouttes)


func combien() -> int:
	return _bulles.size()


## Le doigt est posé : on souffle de là, vers la pièce.
func souffle(de: Vector3, vers: Vector3, dt: float) -> void:
	_souffle -= dt
	if _souffle > 0.0 or _bulles.size() >= PLEIN:
		return
	_souffle = CADENCE * randf_range(0.7, 1.5)
	var r := lerpf(0.017, 0.038, pow(randf(), 1.6))
	var v := vers * randf_range(0.30, 0.62) + Vector3(randf_range(-0.22, 0.22), 0.16, 0)
	_bulles.append(
		{ou = de, vit = v, r = r, vie = randf_range(5.0, 11.0), graine = randf(), ne = 0.0}
	)
	if randf() < 0.5:
		Bruitages.joue("souffle", 0.35, randf_range(0.9, 1.2))


func maj(dt: float, chat: Chat) -> void:
	_t += dt
	var pattes := PackedVector3Array()
	for o: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		pattes.append(chat._pres(o, Toucher.PATTE))
	pattes.append(chat.jeu.bouche_de_lui())
	var i := 0
	while i < _bulles.size():
		if _vit(_bulles[i], dt, pattes):
			i += 1
			continue
		_bulles.remove_at(i)
		if cible == i:
			cible = -1
		elif cible > i:
			cible -= 1
	_mailles.visible_instance_count = _bulles.size()
	for k in _bulles.size():
		var b := _bulles[k]
		var nait := smoothstep(0.0, 0.22, b.ne) as float
		var t := Basis.from_scale(Vector3.ONE * maxf(b.r * nait, 0.0001))
		_mailles.set_instance_transform(k, Transform3D(t, b.ou))
		_mailles.set_instance_custom_data(k, Color(b.graine, 0, 0))
	_choisit(chat)


## Faux quand elle éclate.
func _vit(b: Dictionary, dt: float, pattes: PackedVector3Array) -> bool:
	b.ne += dt
	b.vie -= dt
	var g: float = b.graine * 20.0
	# l'air tiède la porte, puis elle redescend doucement
	var air := Vector3(sin(_t * 0.7 + g) * 0.05, 0.0, cos(_t * 0.6 + g * 1.7) * 0.04)
	air.y = lerpf(0.05, -0.085, smoothstep(0.6, 3.0, b.ne)) + 0.03 * sin(_t * 1.3 + g)
	b.vit = (b.vit as Vector3).lerp(air, 1.0 - exp(-dt * 2.2))
	b.ou += b.vit * dt
	var o := Relief.obstacle(b.ou, b.r)
	if o.w > 0.0:
		b.ou += Vector3(o.x, o.y, o.z) * o.w
		b.vit = (b.vit as Vector3).slide(Vector3(o.x, o.y, o.z)) * 0.6
		if o.y > 0.6:
			b.vie = minf(b.vie, 0.5)
	if b.ou.y < b.r + 0.004:
		b.ou.y = b.r + 0.004
		b.vit = Vector3.ZERO
		b.vie = minf(b.vie, randf_range(0.4, 1.8))
	for k in pattes.size():
		if b.ne > 0.4 and pattes[k].distance_to(b.ou) < b.r + (PATTE if k < 4 else 0.022):
			_pop(b, true)
			return false
	if b.vie < 0.0:
		_pop(b, false)
		return false
	return true


func _pop(b: Dictionary, par_lui: bool) -> void:
	Bruitages.joue(
		"pop", 0.6 if par_lui else 0.28, lerpf(1.25, 0.8, inverse_lerp(0.017, 0.038, b.r)), b.ou
	)
	_gouttes.position = b.ou
	_gouttes.restart()
	eclate.emit(par_lui, b.ou)


## Celle qu'il peut avoir : basse, proche, et devant lui. Il n'en change pas sans raison.
func _choisit(chat: Chat) -> void:
	var portee := PORTEE * lerpf(chat.taille, 1.0, 0.15)  # petit, il n'attrape pas si haut
	if cible >= 0 and cible < _bulles.size():
		var b := _bulles[cible]
		var loin := ((b.ou - chat.position) * Vector3(1, 0, 1)).length() as float
		if b.ou.y < portee + 0.12 * chat.taille and loin < 1.2 and _t_libre(b.ou):
			return
	cible = -1
	var mieux := INF
	for i in _bulles.size():
		var b := _bulles[i]
		if b.ou.y > portee or b.ne < 0.5 or not _t_libre(b.ou):
			continue
		var d: Vector3 = b.ou - chat.position
		var note := (
			(d * Vector3(1, 0.6, 1)).length() - 0.25 * d.normalized().dot(chat.global_basis.z)
		)
		if note < mieux:
			mieux = note
			cible = i


## Pas au-dessus d'un meuble : il n'irait pas la chercher là.
func _t_libre(p: Vector3) -> bool:
	return Lieux.air(Vector2(p.x, p.z)) > 0.05


## Où est celle qu'il veut ; INF s'il n'y en a pas.
func ou() -> Vector3:
	return _bulles[cible].ou if cible >= 0 and cible < _bulles.size() else Vector3.INF


func rayon() -> float:
	return _bulles[cible].r if cible >= 0 and cible < _bulles.size() else 0.025


## Sa patte est dessus.
func attrape() -> void:
	if cible >= 0 and cible < _bulles.size():
		_pop(_bulles[cible], true)
		_bulles.remove_at(cible)
		cible = -1


## La bulle la plus proche, pour la suivre des yeux même quand elle est trop haute.
func a_regarder(de: Vector3) -> Vector3:
	var mieux := Vector3.INF
	var pres := INF
	for b in _bulles:
		var l: float = de.distance_to(b.ou)
		if l < pres:
			pres = l
			mieux = b.ou
	return mieux
