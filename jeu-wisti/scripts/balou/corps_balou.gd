class_name CorpsBalou
extends Node3D
## Balou, berger malinois : ses os, et tout ce qui les fait bouger. Rien n'est enregistré
## d'avance : ses pieds se posent au sol et y restent, ses jambes suivent, le dos accompagne.
## z devant lui, x à sa gauche. On lui dit où aller (place, cap, vitesse) et comment se tenir.

const AVG := 0  ## ses quatre pieds : avant gauche, avant droit, arrière gauche, arrière droit
const AVD := 1
const ARG := 2
const ARD := 3
const COTES := ["G", "D", "G", "D"]
const HAUT_PIED := 0.040  ## le bas du canon, au-dessus du sol
## Les allures : le décalage de chaque pied, la part du temps où il porte, la levée, la foulée par
## seconde à la vitesse la plus basse et à la plus haute.
const PAS := {de = [0.25, 0.75, 0.0, 0.5], pose = 0.63, leve = 0.055, bat = Vector2(0.9, 1.7)}
const TROT := {de = [0.5, 0.0, 0.0, 0.5], pose = 0.46, leve = 0.095, bat = Vector2(1.8, 2.3)}
const GALOP := {de = [0.50, 0.62, 0.0, 0.10], pose = 0.27, leve = 0.150, bat = Vector2(2.4, 2.9)}
const V_TROT := 1.05  ## m/s : au-delà, il trotte
const V_GALOP := 2.7

## Ses postures : ce que chaque réglage vaut quand il s'y tient. Le reste est à zéro.
const POSES := {
	debout = {},
	assis =
	{
		bas = -0.335,
		avance = 0.075,
		tangue = -0.86,
		dos = 0.30,
		cou = 0.42,
		pieds = 1.0,
		queue = -0.55
	},
	appel =
	{bas = 0.0, avance = -0.05, tangue = 0.50, dos = 0.10, cou = -0.80, jeu = 1.0, queue = 1.25},
	couche = {bas = -0.40, tangue = -0.05, cou = 0.05, couche = 1.0},
	dort =
	{bas = -0.405, tangue = 0.02, dos = 0.06, cou = 1.0, couche = 1.0, queue = -0.7, dort = 1.0},
	ramasse = {bas = -0.13, tangue = -0.10, cou = 0.1, queue = 0.2},
	envol = {tangue = -0.42, cou = 0.30, vol = 1.0, queue = 0.7},
	plane = {tangue = 0.0, cou = 0.05, vol = 2.0, queue = 0.6},
	atterrit = {tangue = 0.46, cou = -0.38, vol = 3.0, queue = 0.9},
	fenetre = {bas = 0.05, tangue = -1.27, dos = 0.02, cou = 0.50, debout = 1.0, queue = 0.5},
	flaire = {tangue = 0.10, cou = 0.95, tete = -0.35, queue = 0.35}
}

var vitesse := 0.0  ## m/s, vers l'avant
var tourne := 0.0  ## rad/s : le dos se courbe dans le virage
var pose := "debout"
var vite_pose := 5.0  ## à quelle allure il change de posture
var regarde := Vector3.INF  ## ce qu'il regarde (monde)
var joie := 0.0  ## de combien il remue la queue
var souffle := 0.2  ## 1 : il halète, langue dehors
var oreilles := 0.0  ## 1 : en arrière ; -1 : dressées vers l'avant
var penche := 0.0  ## la tête sur le côté, quand il ne comprend pas
var bord := Vector3.INF  ## où poser ses pattes avant, debout à la fenêtre (monde)
var sol := 0.0  ## la hauteur du sol sous lui (monde)
var gueule := 0.0

var _sk: Skeleton3D
var _peau: ShaderMaterial
var _os: Dictionary[String, int] = {}
var _repos: Dictionary[String, Vector3] = {}  ## la place de chaque articulation, debout
var _r: Dictionary[String, float] = {}  ## les réglages du moment
var _phase := 0.0
var _allure: Dictionary = PAS
var _pieds: Array[Dictionary] = []
var _t := randf() * 10.0
var _jappe := 0.0
var _regard := Vector2.ZERO
var _yeux: Array[MeshInstance3D] = []
var _langue: MeshInstance3D
var _meches: MeshInstance3D
var _base: Dictionary[String, Transform3D] = {}  ## les repères déjà calculés, dans son corps
var _queue := Vector2.ZERO


func _init() -> void:
	name = "CorpsBalou"
	_sk = load("res://prive/balou.scn").instantiate()
	add_child(_sk)
	for i in _sk.get_bone_count():
		_os[_sk.get_bone_name(i)] = i
		_repos[_sk.get_bone_name(i)] = _sk.get_bone_global_rest(i).origin
	_peau = ShaderMaterial.new()
	_peau.shader = load("res://shaders/balou.gdshader")
	_peau.set_shader_parameter("robe", load("res://prive/balou_robe.png"))
	_peau.set_shader_parameter("peau", load("res://prive/balou_peau.png"))
	_peau.set_shader_parameter("corps_combien", 0)
	var mi: MeshInstance3D = _sk.get_node("Peau")
	mi.material_override = _peau
	mi.extra_cull_margin = 1.0
	_meches = _sk.get_node("Meches")
	_meches.material_override = _peau
	_meches.extra_cull_margin = 1.0
	_meches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meches.visibility_range_end = 5.0  # de loin, on ne les distingue plus
	_fait_les_yeux()
	_fait_la_langue()
	for i in 4:
		_pieds.append({ou = Vector3.ZERO, de = Vector3.ZERO, porte = true, t = 0.0, plie = 0.0})
	for q: String in [
		"bas",
		"avance",
		"tangue",
		"dos",
		"cou",
		"tete",
		"pieds",
		"queue",
		"jeu",
		"couche",
		"vol",
		"debout",
		"dort"
	]:
		_r[q] = 0.0


func _ready() -> void:
	replante()


## Il est déjà dans cette posture, sans y arriver peu à peu.
func tout_de_suite() -> void:
	for q: String in _r:
		_r[q] = POSES[pose].get(q, 0.0)
	replante()


## Il vient d'apparaître, ou de retomber : ses quatre pieds sous lui.
func replante() -> void:
	for i in 4:
		_pieds[i].ou = _chez_lui(i)
		_pieds[i].de = _pieds[i].ou
		_pieds[i].porte = true


func _fait_les_yeux() -> void:
	var m := SphereMesh.new()
	m.radius = float(_sk.get_meta("rayon")) * 0.985
	m.height = m.radius * 2.0
	m.radial_segments = 20
	m.rings = 12
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/balou_oeil.gdshader")
	var o: Vector3 = _sk.get_meta("oeil")
	var a := BoneAttachment3D.new()
	a.bone_name = "tete"
	_sk.add_child(a)
	for k: float in [1.0, -1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(o.x * k, o.y, o.z) - _repos.tete
		mi.set_meta("cote", k)
		a.add_child(mi)
		_yeux.append(mi)


## Sa langue : une petite bande rose qui pend sur le côté quand il a chaud, ou qu'il est content.
func _fait_la_langue() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 10:
		for i in 4:
			for q: Vector2 in [
				Vector2(i, j),
				Vector2(i, j + 1),
				Vector2(i + 1, j + 1),
				Vector2(i, j),
				Vector2(i + 1, j + 1),
				Vector2(i + 1, j)
			]:
				st.set_uv(Vector2(q.x / 2.0 - 1.0, q.y / 10.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x / 2.0 - 1.0, 0.0, q.y / 10.0) * 0.05)
	_langue = MeshInstance3D.new()
	_langue.mesh = st.commit()
	_langue.custom_aabb = AABB(Vector3(-0.1, -0.15, -0.05), Vector3(0.2, 0.25, 0.25))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/balou_langue.gdshader")
	_langue.material_override = m
	_langue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := BoneAttachment3D.new()
	a.bone_name = "machoire"
	_sk.add_child(a)
	a.add_child(_langue)
	_langue.position = Vector3(0.0, -0.0165, 0.052)
	_langue.rotation.x = float(_sk.get_meta("ouvre")) + 0.10


func _os_a(nom: String, p := Vector3.ZERO) -> Vector3:
	return (
		global_transform * ((_base.get(nom, Transform3D(Basis(), _repos[nom])) as Transform3D) * p)
	)


func visage() -> Vector3:
	return _os_a("tete", Vector3(0, 0.02, 0.08))


func museau() -> Vector3:
	return _os_a("tete", Vector3(0, -0.02, 0.20))


## Le bout d'une patte : avant gauche, avant droite, arrière gauche, arrière droite.
func pied(i: int) -> Vector3:
	return _os_a(("piedav" if i < 2 else "piedar") + COTES[i])


func croupe() -> Vector3:
	return _os_a("racine")


## Où cette ligne le touche ; INF : elle passe à côté. Un doigt est large.
func touche(o: Vector3, d: Vector3) -> Vector3:
	var pres := INF
	var boules := [
		[museau(), 0.12],
		[visage(), 0.17],
		[_os_a("poitrine"), 0.24],
		[_os_a("dos1"), 0.24],
		[croupe(), 0.23]
	]
	for b: Array in boules:
		var v: Vector3 = (b[0] as Vector3) - o
		var t := v.dot(d)
		if t > 0.0 and (v - d * t).length() < (b[1] as float) and t < pres:
			pres = t
	return o + d * pres if pres < INF else Vector3.INF


## Un aboiement : la tête part, la gueule claque.
func jappe() -> void:
	_jappe = 1.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_jappe = move_toward(_jappe, 0.0, delta * 4.5)
	var but: Dictionary = POSES[pose]
	for q: String in _r:
		_r[q] = lerpf(_r[q], but.get(q, 0.0), 1.0 - exp(-vite_pose * delta))
	_marche(delta)
	_tient_son_corps(delta)
	for i in 4:
		_jambe(i)
	_vit()


## Où serait ce pied s'il se tenait là, tranquille (monde).
func _chez_lui(i: int) -> Vector3:
	var p: Vector3 = _repos[("piedav" if i < 2 else "piedar") + COTES[i]]
	if i < 2:
		p += Vector3(signf(p.x) * 0.045, 0.0, 0.235) * _r.jeu + Vector3(0, 0, 0.13) * _r.couche
	else:
		p += (
			Vector3(signf(p.x) * 0.050, 0.0, 0.235) * _r.pieds
			+ Vector3(signf(p.x) * 0.05, 0.0, 0.22) * _r.couche
		)
		p += Vector3(signf(p.x) * 0.02, 0.0, 0.17) * _r.debout
	p.y = 0.0
	var g := global_transform * p
	g.y = sol
	return g


func _marche(delta: float) -> void:
	# tourner sur place, c'est marcher aussi : de petits pas vifs, chaque pied devançant le virage
	var v := maxf(absf(vitesse), absf(tourne) * 0.45)
	if v > V_GALOP * (0.92 if _allure == GALOP else 1.0):
		_allure = GALOP
	elif v > V_TROT * (0.88 if _allure != PAS else 1.0):
		_allure = TROT
	else:
		_allure = PAS
	var bas := 0.0 if _allure == PAS else (V_TROT if _allure == TROT else V_GALOP)
	var haut := V_TROT if _allure == PAS else (V_GALOP if _allure == TROT else 6.0)
	var bat: float = lerpf(_allure.bat.x, _allure.bat.y, clampf((v - bas) / (haut - bas), 0.0, 1.0))
	var va := v > 0.04 or absf(tourne) > 0.25
	if va:
		_phase = fposmod(_phase + delta * bat, 1.0)
	var en_l_air := _r.vol > 0.35
	for i in 4:
		var p := _pieds[i]
		if en_l_air:
			p.porte = false
			p.vole = true
			continue
		if p.get("vole", false):  # il retombe : ce pied se pose là où il est
			p.vole = false
			p.ou = _chez_lui(i)
			p.porte = true
		var ici := _chez_lui(i)
		var f := fposmod(_phase + _allure.de[i], 1.0)
		var pose_part: float = _allure.pose
		if va and f >= pose_part:
			if p.porte:
				p.porte = false
				p.de = p.ou
				p.d0 = f
			var k := clampf((f - p.d0) / maxf(1.0 - p.d0, 0.05), 0.0, 1.0)
			# il se posera un peu en avant, pour que son corps passe au-dessus de lui
			var porte := pose_part / bat
			var devant := global_basis.z * vitesse * porte * 0.5
			var reste := (1.0 - k) * (1.0 - pose_part) / bat
			var cap := clampf(tourne * (porte * 0.5 + reste), -0.8, 0.8)
			var bras := (ici - global_position) * Vector3(1, 0, 1)
			var vers := global_position + bras.rotated(Vector3.UP, cap) + devant
			vers.y = sol
			var s := k * k * (3.0 - 2.0 * k)
			p.ou = (p.de as Vector3).lerp(vers, s)
			p.ou.y = sol + sin(PI * pow(k, 0.85)) * float(_allure.leve)
			p.t = k
			p.plie = sin(PI * k)
		else:
			if not p.porte:
				p.porte = true
				p.ou.y = sol
			p.t = f / pose_part if va else 0.5
			p.plie = lerpf(p.plie, 0.0, 1.0 - exp(-18.0 * delta))
			# immobile, il rapproche d'un petit pas le pied resté trop loin
			if (
				not va
				and p.get("rapproche", 0.0) <= 0.0
				and (p.ou as Vector3).distance_to(ici) > 0.035
			):
				var autre: bool = _pieds[i ^ 1].get("rapproche", 0.0) > 0.0
				if not autre:
					p.rapproche = 1.0
					p.de = p.ou
		if p.get("rapproche", 0.0) > 0.0 and p.porte:
			p.rapproche = maxf(p.rapproche - delta * 4.5, 0.0)
			var k: float = 1.0 - p.rapproche
			p.ou = (p.de as Vector3).lerp(ici, k * k * (3.0 - 2.0 * k))
			p.ou.y = sol + sin(PI * k) * 0.03
			p.plie = sin(PI * k) * 0.6


## Le bassin, le dos, le cou, la tête et la queue.
func _tient_son_corps(delta: float) -> void:
	var v := absf(vitesse)
	var w := TAU * _phase
	var pas := clampf(v / V_TROT, 0.0, 1.0)
	var trot := 1.0 if _allure == TROT else 0.0
	var galop := 1.0 if _allure == GALOP else 0.0
	_r.trot = lerpf(_r.get("trot", 0.0), trot, 1.0 - exp(-6.0 * delta))
	_r.galop = lerpf(_r.get("galop", 0.0), galop * pas, 1.0 - exp(-6.0 * delta))
	var g: float = _r.galop * (1.0 - minf(_r.vol, 1.0))
	var respire := sin(_t * lerpf(1.6, 13.0, souffle)) * lerpf(0.004, 0.0035, souffle)
	respire = lerpf(respire, sin(_t * 1.75) * 0.014, _r.dort)
	var bas: float = (
		_r.bas
		+ 0.011 * pas * sin(2.0 * w + 0.6) * (1.0 - g)
		+ 0.030 * g * sin(w - 0.4)
		- 0.022 * g
		- 0.012 * _r.trot
	)
	var tangue: float = _r.tangue + 0.085 * g * sin(w + 2.4) + 0.012 * pas * sin(2.0 * w)
	var flexe := 0.27 * g * sin(w + 0.9)  # au galop, le dos se ramasse puis s'étire
	var roule := 0.022 * pas * sin(w) * (1.0 - g)
	var vire := clampf(tourne * 0.10, -0.22, 0.22)
	var b0 := (
		Basis(Vector3.RIGHT, tangue + flexe) * Basis(Vector3.BACK, roule) * Basis(Vector3.UP, -vire)
	)
	# il pivote autour du milieu de son dos, ou de ses hanches quand il s'assoit ou se dresse
	var milieu := Vector3(0.0, 0.50, -0.06)
	var hanches: Vector3 = _repos.racine
	var pivot := milieu.lerp(hanches, clampf(_r.pieds + _r.debout + _r.jeu, 0.0, 1.0))
	var o := pivot + b0 * (_repos.racine - pivot) + Vector3(0.0, bas, _r.avance)
	_base.clear()
	_met("racine", Transform3D(b0, o))
	var d: float = _r.dos / 3.0 - flexe * 0.52
	_suit("dos1", "racine", Basis(Vector3.RIGHT, d) * Basis(Vector3.UP, vire * 0.6))
	_suit("dos2", "dos1", Basis(Vector3.RIGHT, d - respire) * Basis(Vector3.UP, vire * 0.7))
	_suit("poitrine", "dos2", Basis(Vector3.RIGHT, d) * Basis(Vector3.UP, vire * 0.7))
	# le cou et la tête : ils vont chercher ce qu'il regarde
	var vu := Vector2.ZERO
	if regarde.is_finite():
		var c: Transform3D = _base.poitrine
		var l := global_transform.affine_inverse() * regarde - (c * (_repos.tete - _repos.poitrine))
		vu = Vector2(atan2(l.x, maxf(l.z, 0.02)), -atan2(l.y, Vector2(l.x, l.z).length()))
		vu = vu.clamp(Vector2(-1.35, -0.9), Vector2(1.35, 1.0))
	_regard = _regard.lerp(vu, 1.0 - exp(-7.0 * delta))
	var penchee: float = c_tangue()
	var balance := 0.030 * pas * sin(2.0 * w + 1.2) * (1.0 - g) - 0.10 * g * sin(w + 2.0)
	var leve := -0.10 * _jappe * sin(_jappe * PI)
	var cou: float = _r.cou + balance + leve + 0.30 * g + 0.10 * _r.trot
	var k := 1.0 if regarde.is_finite() else 0.0
	_r.vise = lerpf(_r.get("vise", 0.0), k, 1.0 - exp(-5.0 * delta))
	_suit("cou1", "poitrine", Basis(Vector3.UP, _regard.x * 0.28) * Basis(Vector3.RIGHT, cou * 0.5))
	_suit("cou2", "cou1", Basis(Vector3.UP, _regard.x * 0.30) * Basis(Vector3.RIGHT, cou * 0.5))
	# sa tête reste d'aplomb quoi que fasse le corps
	var droite: float = -penchee - _r.dos - cou + _r.tete
	var haut_bas: float = 0.24 + _regard.y * _r.vise + 0.10 * _r.dort
	_suit(
		"tete",
		"cou2",
		(
			Basis(Vector3.RIGHT, droite)
			* Basis(Vector3.UP, _regard.x * 0.42)
			* Basis(Vector3.RIGHT, haut_bas - 0.16 * _jappe)
			* Basis(Vector3.BACK, penche * 0.42 + 0.14 * _r.dort)
		)
	)
	var ferme: float = _sk.get_meta("ouvre")
	var halete := souffle * (0.55 + 0.10 * sin(_t * 13.0))
	gueule = clampf(maxf(halete, sin(_jappe * PI) * 1.25), 0.0, 1.3)
	_suit("machoire", "tete", Basis(Vector3.RIGHT, -ferme * (1.0 - gueule)))
	_peau.set_shader_parameter("gueule", minf(gueule, 1.0))
	_remue(delta, g, tangue)


func c_tangue() -> float:
	return (_base.racine as Transform3D).basis.get_euler().x


## La queue : portée selon l'humeur, elle fouette de droite à gauche, et le bout suit en retard.
func _remue(delta: float, g: float, tangue: float) -> void:
	var haut: float = _r.queue + 0.55 * joie + 0.55 * g + 0.25 * _r.trot - tangue * 0.8
	_queue.x = lerpf(_queue.x, haut, 1.0 - exp(-5.0 * delta))
	var f := _t * lerpf(6.0, 17.0, joie)
	var large := 0.62 * joie + 0.03
	var b := {}
	for i in 4:
		var bat := sin(f - i * 0.75) * large * (1.0 if i == 0 else 0.42)
		var leve: float = _queue.x * [0.75, 0.30, 0.22, 0.18][i]
		b[i] = Basis(Vector3.UP, bat) * Basis(Vector3.RIGHT, leve)
		_suit("queue%d" % (i + 1), "racine" if i == 0 else "queue%d" % i, b[i])


func _met(nom: String, x: Transform3D) -> void:
	_base[nom] = x
	var p := _sk.get_bone_parent(_os[nom])
	var l := x
	if p >= 0:
		l = (_base[_sk.get_bone_name(p)] as Transform3D).affine_inverse() * x
	_sk.set_bone_pose_position(_os[nom], l.origin)
	_sk.set_bone_pose_rotation(_os[nom], l.basis.get_rotation_quaternion())


func _suit(nom: String, parent: String, b: Basis) -> void:
	var p: Transform3D = _base[parent]
	_base[nom] = Transform3D(p.basis * b, p * (_repos[nom] - _repos[parent]))
	_sk.set_bone_pose_rotation(_os[nom], b.get_rotation_quaternion())


## Une jambe : le pied est donné ; le canon s'incline selon le pas, puis le coude (ou le genou) se
## place tout seul entre l'épaule (la hanche) et le poignet (le jarret).
func _jambe(i: int) -> void:
	var c: String = COTES[i]
	var avant := i < 2
	var n1 := ("bras" if avant else "cuisse") + c
	var n2 := ("avantbras" if avant else "jambe") + c
	var n3 := ("patte" if avant else "canon") + c
	var n4 := ("piedav" if avant else "piedar") + c
	var tronc: Transform3D = _base["poitrine" if avant else "racine"]
	var h: Vector3 = tronc * (_repos[n1] - _repos["poitrine" if avant else "racine"])
	var p := _pieds[i]
	var vers := global_transform.affine_inverse()
	var pied: Vector3 = vers * (p.ou as Vector3) + Vector3.UP * HAUT_PIED
	var plie: float = p.plie
	var incline := 0.0  # le canon : + le haut part en avant
	var orteils := 0.0
	if _r.vol > 0.02:
		var en_vol := _en_vol(i)
		var k: float = minf(_r.vol, 1.0)
		pied = pied.lerp(tronc * (en_vol.ou as Vector3), k)
		incline = en_vol.incline * k
		orteils = en_vol.orteils * k
	elif avant and _r.debout > 0.02 and bord.is_finite():
		var b := vers * bord + Vector3(_repos[n4].x * 1.15, HAUT_PIED, 0.0)
		pied = pied.lerp(b, smoothstep(0.25, 0.95, _r.debout))
		incline = -0.55 * _r.debout
	else:
		var loin := (h.z - pied.z - (_repos[n1].z - _repos[n4].z)) / 0.40
		if avant:  # en fin d'appui le poignet passe devant ; en l'air la patte se replie dessous
			incline = (
				clampf(loin, -0.5, 1.0) * 0.55
				+ plie * (1.25 if p.t < 0.55 else 1.25 * (1.0 - (p.t - 0.55) / 0.45))
			)
			orteils = plie * 0.9 * (1.0 - p.t) + maxf(loin, 0.0) * 0.5 * (0.0 if p.porte else 1.0)
			incline = lerpf(incline, -1.42, maxf(_r.jeu, _r.couche))
		else:
			incline = clampf(loin, -0.45, 1.0) * 0.75 + plie * 0.45
			orteils = plie * 0.8 * (1.0 - p.t)
			incline = lerpf(incline, -1.36, maxf(_r.pieds, _r.couche))
			incline = lerpf(incline, 0.15, _r.debout)
	var os3: Vector3 = _repos[n3] - _repos[n4]
	var bp := Basis(Vector3.RIGHT, incline)
	var haut := pied + bp * os3
	var l1: float = (_repos[n2] - _repos[n1]).length()
	var l2: float = (_repos[n3] - _repos[n2]).length()
	var d := haut - h
	var l := d.length()
	if l > (l1 + l2) * 0.995:  # trop loin : le pied se soulève plutôt que d'allonger la jambe
		haut = h + d / l * (l1 + l2) * 0.995
		pied = haut - bp * os3
		d = haut - h
		l = d.length()
	l = maxf(l, absf(l1 - l2) + 0.01)
	var a := acos(clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0))
	var u := d.normalized()
	var cote := tronc.basis.x.slerp(Vector3.RIGHT, 0.5).normalized()
	var plan := (cote - u * cote.dot(u)).normalized()
	# le coude pointe en arrière, le genou en avant
	var genou := h + u.rotated(plan, a if avant else -a) * l1
	if avant and _r.jeu > 0.3 or _r.couche > 0.3:
		genou.y = maxf(genou.y, 0.045)
	_tend(n1, h, _repos[n2] - _repos[n1], genou - h, tronc.basis)
	var mi := ("epaule" if avant else "hanche") + c
	_met(mi, Transform3D(tronc.basis.orthonormalized().slerp(_base[n1].basis, 0.5), h))
	_tend(n2, genou, _repos[n3] - _repos[n2], haut - genou, tronc.basis)
	_met(n3, Transform3D(bp, haut))
	_met(n4, Transform3D(Basis(Vector3.RIGHT, orteils), pied))


## L'os n part de o et va dans le sens v ; r : son sens au repos.
func _tend(n: String, o: Vector3, r: Vector3, v: Vector3, dans: Basis) -> void:
	var b := Basis(Quaternion((dans * r).normalized(), v.normalized())) * dans
	_met(n, Transform3D(b.orthonormalized(), o))


## En l'air, ses pattes : devant repliées puis tendues, derrière étirées puis ramenées. Dans
## le repère de son poitrail (devant) ou de son bassin (derrière).
func _en_vol(i: int) -> Dictionary:
	var x: float = _repos[("piedav" if i < 2 else "piedar") + COTES[i]].x
	var decale := 0.02 if i % 2 == 0 else -0.02
	var v: float = _r.vol
	var e := [
		[Vector3(x, -0.27, 0.17 + decale), 1.7, 0.9],
		[Vector3(x, -0.25, 0.20 + decale), 1.75, 0.9],
		[Vector3(x, -0.40, 0.26 + decale), 0.05, 0.0]
	]
	if i >= 2:
		e = [
			[Vector3(x, -0.40, -0.23 + decale), 1.0, 0.9],
			[Vector3(x * 1.1, -0.29, -0.20 + decale), 1.1, 0.7],
			[Vector3(x, -0.31, 0.06 + decale), 0.5, 0.3]
		]
	var k := clampf(v - 1.0, 0.0, 1.99)
	var a: Array = e[int(k)]
	var b: Array = e[mini(int(k) + 1, 2)]
	var f := fposmod(k, 1.0)
	return {
		ou = (a[0] as Vector3).lerp(b[0], f),
		incline = lerpf(a[1], b[1], f),
		orteils = lerpf(a[2], b[2], f)
	}


## Ses oreilles, ses yeux, sa langue.
func _vit() -> void:
	for c: String in ["G", "D"]:
		var k := 1.0 if c == "G" else -1.0
		var tic := 0.12 * maxf(sin(_t * 0.9 + k) - 0.93, 0.0) * 14.0 * sin(_t * 30.0)
		var arriere := clampf(oreilles + 0.35 * _r.galop, -0.4, 1.0)
		var b := (
			Basis(Vector3.RIGHT, -0.75 * arriere + tic * 0.4)
			* Basis(Vector3.UP, k * (0.75 * maxf(arriere, 0.0) + 0.12))
			* Basis(Vector3.BACK, -k * 0.30 * maxf(arriere, 0.0))
		)
		_sk.set_bone_pose_rotation(_os["oreille" + c], b.get_rotation_quaternion())
	for y in _yeux:
		var k: float = y.get_meta("cote")
		y.rotation = Vector3(0.06 + 0.10 * _regard.y, k * 0.10 + 0.15 * _regard.x, 0.0)
		(y.material_override as ShaderMaterial).set_shader_parameter("ferme", _r.dort)
	_langue.visible = gueule > 0.12
	if _langue.visible:
		var m: ShaderMaterial = _langue.material_override
		m.set_shader_parameter(
			"sortie", clampf(souffle * 1.3 - 0.2, 0.0, 1.0) * (0.92 + 0.08 * sin(_t * 13.0))
		)
