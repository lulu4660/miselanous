class_name CourseBalou
extends RefCounted
## Ses trajets : il suit un chemin, se penche dans ses virages, freine avant d'arriver, et saute.

const LARGE := 0.24  ## la place qu'il lui faut de chaque côté (m)
const ACCELERE := 6.5
const FREINE := 6.0
const PESANTEUR := 9.8
const RESPECT := 0.85  ## jamais plus près d'un chat que ça (m)

var corps: CorpsBalou
var saute_t := -1.0  ## où il en est de son saut, de 0 à 1 ; -1 : par terre
var libre := false  ## dehors, derrière la clôture : rien à contourner

var eux: Array = []  ## les chats qui courent autour de lui

var _chemin := PackedVector3Array()
var _i := 0
var _vite := 1.0
var _cap := INF
var _pres := 0.22
var _de := Vector3.ZERO
var _a := Vector3.ZERO
var _haut := 1.0
var _dure := 0.7


func _init(c: CorpsBalou) -> void:
	corps = c


## cap : vers où il se tourne une fois arrivé ; INF : il reste comme il est.
func va(chemin: PackedVector3Array, vite: float, cap := INF, pres := 0.22) -> void:
	_chemin = chemin
	_i = 0
	_vite = vite
	_cap = cap
	_pres = pres


## Il change d'avis en pleine course, sans ralentir.
func vise(p: Vector3, vite: float) -> void:
	va(PackedVector3Array([p]), vite, INF, 0.3)


func tourne_vers(p: Vector3) -> void:
	_chemin = PackedVector3Array()
	_cap = atan2(p.x - corps.position.x, p.z - corps.position.z)


func stoppe() -> void:
	_chemin = PackedVector3Array()
	_cap = INF


func arrive() -> bool:
	return _chemin.is_empty() and _cap == INF and saute_t < 0.0


func reste() -> float:
	return 0.0 if _chemin.is_empty() else _plat(_chemin[-1] - corps.position).length()


## Par-dessus ce qui est haut comme ça, d'un appel à la réception.
func saute(de: Vector3, a: Vector3, haut: float) -> void:
	stoppe()
	_de = de
	_a = a
	_haut = haut
	_dure = 2.0 * sqrt(2.0 * haut / PESANTEUR)
	saute_t = 0.0
	corps.rotation.y = atan2(a.x - de.x, a.z - de.z)
	corps.tourne = 0.0


func maj(delta: float) -> void:
	if saute_t >= 0.0:
		_en_l_air(delta)
		return
	var veut := 0.0
	var vire := 0.0
	if not _chemin.is_empty():
		var d := _plat(_chemin[_i] - corps.position)
		var fin := _i == _chemin.size() - 1
		if d.length() < (_pres if fin else 0.30 + 0.12 * corps.vitesse):
			_i += 1
			if fin:
				_chemin = PackedVector3Array()
		else:
			var e := angle_difference(corps.rotation.y, atan2(d.x, d.z))
			vire = (
				clampf(e * 5.0, -1.0, 1.0) * lerpf(3.0, 2.6, clampf(corps.vitesse / 5.0, 0.0, 1.0))
			)
			veut = _vite * clampf(1.0 - absf(e) / 1.7, 0.10, 1.0)
			veut = minf(veut, sqrt(2.0 * FREINE * 0.6 * maxf(reste() - _pres * 0.6, 0.0)) + 0.35)
	elif _cap != INF:
		var e := angle_difference(corps.rotation.y, _cap)
		vire = clampf(e * 4.0, -2.8, 2.8)
		if absf(e) < 0.07:
			_cap = INF
	corps.tourne = move_toward(corps.tourne, vire, delta * 16.0)
	corps.rotation.y += corps.tourne * delta
	veut = _leur_laisse_la_place(veut, delta)
	var pousse := ACCELERE if veut > corps.vitesse else FREINE
	corps.vitesse = move_toward(corps.vitesse, veut, delta * pousse)
	corps.position += corps.basis.z * corps.vitesse * delta
	if not libre:
		_s_ecarte(delta)


## Il ne touche jamais un chat : il pile quand l'un lui coupe la route, et fait un pas de côté.
func _leur_laisse_la_place(veut: float, delta: float) -> float:
	for c: Chat in eux:
		if not c.visible or c.etage != Lieux.SOL or c.porter.actif:
			continue
		var d := _plat(c.position - corps.position)
		var loin := d.length()
		if loin < 0.01:
			continue
		if d.dot(corps.basis.z) > -0.1 * loin:
			veut = minf(veut, maxf(loin - RESPECT, 0.0) * 2.2)
		if loin < RESPECT:
			corps.position -= d / loin * minf(RESPECT - loin, 2.6 * delta)
	return veut


## Il frôle un meuble, un tronc, un mur : il glisse le long.
func _s_ecarte(delta: float) -> void:
	for k: float in [0.30, -0.22]:
		var p := corps.position + corps.basis.z * k
		var q := Vector2(p.x, p.z)
		var d := Lieux.meubles(q)
		if d >= LARGE:
			continue
		var pente := Vector2(
			Lieux.meubles(q + Vector2(0.06, 0)) - Lieux.meubles(q - Vector2(0.06, 0)),
			Lieux.meubles(q + Vector2(0, 0.06)) - Lieux.meubles(q - Vector2(0, 0.06))
		)
		if pente.length() < 0.001:
			continue
		pente = pente.normalized() * (LARGE - d) * (1.0 - exp(-delta * 7.0))
		corps.position += Vector3(pente.x, 0, pente.y)


func _en_l_air(delta: float) -> void:
	saute_t += delta / _dure
	var t := minf(saute_t, 1.0)
	corps.position = _de.lerp(_a, t)
	corps.position.y = lerpf(_de.y, _a.y, t) + 4.0 * _haut * t * (1.0 - t)
	corps.vitesse = _plat(_a - _de).length() / _dure
	corps.vite_pose = 15.0
	corps.pose = "envol" if t < 0.36 else ("plane" if t < 0.60 else "atterrit")
	if saute_t >= 1.0:
		saute_t = -1.0
		corps.pose = "debout"
		corps.vite_pose = 9.0


static func _plat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)
