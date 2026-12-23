# gdlint: disable=max-file-lines
class_name Allure
extends RefCounted
## Les mouvements de Wisti : marche, trot, galop, virages, sauts, changements de posture.
## Une patte posée ne bouge plus tant qu'elle ne s'est pas levée : rien ne glisse.
## Rythmes et longueurs de pas mesurés sur de vrais chats ; dos et pattes d'après Muybridge (1887).

signal arrive
signal retombe

enum { LIBRE, POSEE, LEVEE }

const G := 9.81
## Selon la vitesse (m/s) : longueur d'un pas complet (m), part du temps où la patte est au sol.
const PAS := [
	[0.0, 0.22, 0.74],
	[0.25, 0.33, 0.69],
	[0.6, 0.47, 0.62],
	[1.0, 0.57, 0.55],
	[1.5, 0.68, 0.46],
	[2.4, 0.95, 0.35],
	[3.2, 1.15, 0.30],
]
## À quel moment du changement de posture chaque partie bouge (début, fin) :
## bassin, dos, tête, avant gauche, avant droite, arrière gauche, arrière droite, queue.
const TEMPS := {
	"":
	[
		[0.0, 1.0],
		[0.0, 1.0],
		[0.0, 0.75],
		[0.0, 0.8],
		[0.1, 0.9],
		[0.0, 0.8],
		[0.1, 0.9],
		[0.1, 1.0]
	],
	"assis":
	[
		[0.12, 1.0],
		[0.05, 0.95],
		[0.0, 0.8],
		[0.3, 0.8],
		[0.4, 0.9],
		[0.0, 0.6],
		[0.2, 0.8],
		[0.35, 1.0]
	],
	"couche":
	[
		[0.10, 0.9],
		[0.2, 1.0],
		[0.2, 1.0],
		[0.0, 0.7],
		[0.15, 0.85],
		[0.2, 0.9],
		[0.3, 1.0],
		[0.3, 1.0]
	],
}
const GROUPE_F := [
	0,
	0,
	0,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	0,
	3,
	3,
	4,
	4,
	2,
	2,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	3,
	4,
	5,
	6,
	0
]
const GROUPE_V := [
	0,
	3,
	3,
	3,
	3,
	3,
	3,
	5,
	5,
	5,
	5,
	5,
	5,
	4,
	4,
	4,
	4,
	4,
	4,
	6,
	6,
	6,
	6,
	6,
	6,
	7,
	7,
	7,
	7,
	7,
	7,
	7,
	7,
	3,
	5,
	5,
	4,
	6,
	6
]
const QUEUE_HAUTE: Array[Vector3] = [
	Vector3(0, 0.35, -0.94),
	Vector3(0, 0.75, -0.66),
	Vector3(0, 0.96, -0.28),
	Vector3(0, 1.0, -0.05),
	Vector3(0, 1.0, 0.05),
	Vector3(0, 0.95, 0.30),
	Vector3(0, 0.65, 0.76),
]
## Direction et côté du dessus, qui tournent ensemble d'une posture à l'autre.
const PAIRES := [
	[Corps.MAIN, Corps.MAINP],
	[Corps.DOIGT, Corps.DOIGTP],
	[Corps.ORTEIL, Corps.ORTEILP],
	[Corps.COTE + Corps.MAIN, Corps.COTE + Corps.MAINP],
	[Corps.COTE + Corps.DOIGT, Corps.COTE + Corps.DOIGTP],
	[Corps.COTE + Corps.ORTEIL, Corps.COTE + Corps.ORTEILP],
	[Corps.LIGNE, Corps.COUDE],
	[Corps.LIGNE + 1, Corps.GENOU],
	[Corps.LIGNE + 2, Corps.METAP],
	[Corps.LIGNE + 3, Corps.COTE + Corps.COUDE],
	[Corps.LIGNE + 4, Corps.COTE + Corps.GENOU],
	[Corps.LIGNE + 5, Corps.COTE + Corps.METAP],
]
const DEBOUTS := ["marche", "debout", "renifle", "tapi", "gratte", "etire", "vol"]
const APPUIS := [Corps.PAUME, Corps.COTE + Corps.PAUME, Corps.PIED, Corps.COTE + Corps.PIED]

static var _bases := {}

var corps: Corps
var place := Vector3.ZERO  ## milieu du corps, au niveau du sol sous lui
var cap := 0.0
var vitesse := 0.0
var rotation := 0.0  ## radians par seconde
var nom := "debout"
var temps := 0.0  ## depuis le début de la posture
var progres := 1.0  ## 0 -> 1 pendant un changement de posture
var saut := 0.0  ## temps depuis le début du saut, 0 = pas de saut
var f := PackedFloat32Array()
var v := PackedVector3Array()
var phase := 0.0
var effort := 0.0  ## 0 calme, 1 il court
var affut := 0.0  ## 1 : il avance ventre à terre
var queue_haute := 0.0  ## 1 : la queue dressée, le bout recourbé : il est content de te voir
var hauteur := func(_p: Vector3) -> float: return 0.0  ## hauteur du sol ou du meuble sous un point

var _but_f := PackedFloat32Array()
var _but_v := PackedVector3Array()
var _ecart_f := PackedFloat32Array()  ## ce qu'il reste de la posture d'avant
var _ecart_v := PackedVector3Array()
var _elan_f := PackedFloat32Array()
var _elan_v := PackedVector3Array()
var _sorti_f := PackedFloat32Array()
var _sorti_v := PackedVector3Array()
var _hier_f := PackedFloat32Array()
var _hier_v := PackedVector3Array()
var _virages: Array = []  ## pour chaque paire : rotation à rattraper (axe, angle), élan
var _queue_de := PackedVector3Array()  ## queue : écart de pli de chaque anneau
var _dt := 1.0 / 60.0
var _t_change := 9.0
var _d_change := 1.0
var _pivot := Vector2.ZERO  ## il tourne en se couchant : cap de départ, cap d'arrivée
var _d_en_bas := false  ## il part d'une posture assise ou couchée
var _temps_groupes: Array = TEMPS[""]

var _etat := PackedInt32Array([POSEE, POSEE, POSEE, POSEE])
var _u := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## où en est chaque patte dans son pas
var _s := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## 0 -> 1 pendant qu'elle est en l'air
var _duree := PackedFloat32Array([0.25, 0.25, 0.25, 0.25])
var _sol := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _sol_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _de := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _de_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _vers := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _vers_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _libre := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _talon := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## 1 : seul le bout des doigts touche encore
var _hausse := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _en_marche := false
var _marche := 0.0  ## part des mouvements de marche dans le corps
var _courbe := 0.0
var _tasse := 0.0  ## il se baisse un peu quand une patte est tendue à fond
var _chemin := PackedVector3Array()
var _depuis := Vector3.ZERO  ## le début de la ligne qu'il suit
var _allure := 0.6
var _cap_final := INF
var _saut := {}
var _queue_haute := 0.0


func _init(s: Skeleton3D) -> void:
	corps = Corps.new(s)
	for a: PackedFloat32Array in [f, _but_f, _ecart_f, _elan_f, _sorti_f, _hier_f]:
		a.resize(Corps.NF)
	for a: PackedVector3Array in [v, _but_v, _ecart_v, _elan_v, _sorti_v, _hier_v]:
		a.resize(Corps.NV)
	_queue_de.resize(7)
	for posture: String in Poses.TOUTES:
		corps.complete(_base(posture)[0], _base(posture)[1])


## Le met d'un coup dans une posture, à un endroit.
func pose_net(posture: String, ou := Vector3.ZERO, vers := 0.0) -> void:
	nom = posture
	place = ou
	cap = vers
	temps = 0.0
	progres = 1.0
	vitesse = 0.0
	rotation = 0.0
	saut = 0.0
	_marche = 0.0
	_courbe = 0.0
	_en_marche = false
	_chemin.clear()
	_cap_final = INF
	_t_change = 9.0
	_vise(0.0)
	for i in Corps.NF:
		_ecart_f[i] = 0.0
		_elan_f[i] = 0.0
		_sorti_f[i] = _but_f[i]
		_hier_f[i] = _but_f[i]
	for i in Corps.NV:
		_ecart_v[i] = Vector3.ZERO
		_elan_v[i] = Vector3.ZERO
		_sorti_v[i] = _but_v[i]
		_hier_v[i] = _but_v[i]
	for i in 4:
		_etat[i] = POSEE
		_libre[i] = 1.0 - _but_f[Corps.APPUI + i]
		_sol[i] = _au_sol(_but_v[APPUIS[i]])
		_sol_cap[i] = cap


## Change de posture. avance : de combien le corps se déplace pendant ce temps (m, vers l'avant).
func change(posture: String, duree: float) -> void:
	if posture == nom:
		return
	var avance := _ancre(nom, posture)
	_d_en_bas = nom not in DEBOUTS
	_pivot = Vector2.ZERO
	nom = posture
	temps = 0.0
	_t_change = 0.0
	_d_change = duree
	_temps_groupes = TEMPS.get(posture, TEMPS[""])
	progres = 0.0
	# le repère du corps avance d'un coup, la posture recule d'autant : rien ne bouge à l'image
	var d := Vector3(0, 0, avance)
	place += Basis(Vector3.UP, cap) * d
	for i: int in [
		Corps.BP,
		Corps.PAUME,
		Corps.JARRET,
		Corps.PIED,
		Corps.COTE + Corps.PAUME,
		Corps.COTE + Corps.JARRET,
		Corps.COTE + Corps.PIED
	]:
		_sorti_v[i] -= d
		_hier_v[i] -= d
	_vise(0.0)
	for i in Corps.NF:
		_ecart_f[i] = _sorti_f[i] - _but_f[i]
		_elan_f[i] = (_sorti_f[i] - _hier_f[i]) / _dt
	for i in Corps.NV:
		_ecart_v[i] = _sorti_v[i] - _but_v[i]
		_elan_v[i] = (_sorti_v[i] - _hier_v[i]) / _dt
	_virages.clear()
	for p: Array in PAIRES:
		var ici := _oriente(_sorti_v[p[0]], _sorti_v[p[1]])
		var reste_a_tourner := _arc(_oriente(_but_v[p[0]], _but_v[p[1]]), ici)
		_virages.append([reste_a_tourner, _arc(_oriente(_hier_v[p[0]], _hier_v[p[1]]), ici) / _dt])
	var ici := _plis(_sorti_v)
	var but := _plis(_but_v)
	for i in 7:
		_queue_de[i] = ici[i] - but[i]


## Couché, il se tourne en même temps qu'il change de posture : aucune patte n'est posée.
func pivote(vers: float) -> void:
	_pivot = Vector2(cap, vers)


static func _oriente(d: Vector3, dessus: Vector3) -> Quaternion:
	return Corps._repere(d, dessus).get_rotation_quaternion()


## La plus petite rotation de a vers b, écrite axe x angle.
static func _arc(a: Quaternion, b: Quaternion) -> Vector3:
	var q := b * a.inverse()
	if q.w < 0.0:
		q = -q
	return q.get_axis() * q.get_angle() if q.w < 0.9999999 else Vector3.ZERO


static func _tourne(arc: Vector3) -> Quaternion:
	var l := arc.length()
	return Quaternion(arc / l, l) if l > 1e-6 else Quaternion.IDENTITY


## Les plis de la queue, chaque anneau par rapport au précédent (axe x angle). Elle se déroule comme
## une vraie queue quand on les mélange.
static func _plis(a: PackedVector3Array) -> PackedVector3Array:
	var plis := PackedVector3Array()
	var r := Quaternion.IDENTITY
	for i in 7:
		var d := r.inverse() * a[Corps.QUEUE + i].normalized()
		var axe := Vector3.FORWARD.cross(d)
		var sinus := axe.length()
		var pli := axe / maxf(sinus, 1e-6) * atan2(sinus, Vector3.FORWARD.dot(d))
		plis.append(pli)
		r *= _tourne(pli)
	return plis


static func _deplie(plis: PackedVector3Array, a: PackedVector3Array) -> void:
	var r := Quaternion.IDENTITY
	for i in 7:
		r *= _tourne(plis[i])
		a[Corps.QUEUE + i] = r * Vector3.FORWARD


## En s'asseyant ou en se couchant, certaines pattes restent où elles sont : le corps vient à elles.
func _ancre(avant: String, apres: String) -> float:
	var a := _base(avant)
	var b := _base(apres)
	if avant in ["debout", "marche"] and apres in ["assis", "toilette", "patte"]:
		return a[1][Corps.PAUME].z - b[1][Corps.PAUME].z
	if avant in ["assis", "toilette", "patte"] and apres == "debout":
		return a[1][Corps.PAUME].z - b[1][Corps.PAUME].z
	if apres == "marche":
		return 0.0
	return a[1][Corps.BP].z - b[1][Corps.BP].z


static func _base(posture: String) -> Array:
	if not _bases.has(posture):
		var p: Array = Poses.TOUTES[posture]
		var vs := PackedVector3Array()
		for i in Corps.LIGNE:
			vs.append(Vector3(p[1][3 * i], p[1][3 * i + 1], p[1][3 * i + 2]))
		vs.resize(Corps.NV)
		_bases[posture] = [PackedFloat32Array(p[0]), vs]
	return _bases[posture]


# ---------------------------------------------------------------- consignes


## Suit un chemin (points au sol), à une vitesse en m/s, puis se tourne vers cap_final.
func suit(chemin: PackedVector3Array, allure: float, cap_final := INF) -> void:
	_chemin = chemin
	_depuis = place
	_allure = allure
	_cap_final = cap_final


func stoppe() -> void:
	_chemin.clear()
	_cap_final = INF


func en_route() -> bool:
	return not _chemin.is_empty() or _cap_final != INF


func immobile() -> bool:
	return not _en_marche and saut <= 0.0 and not en_route()


func reste() -> float:
	var l := 0.0
	var p := place
	for q in _chemin:
		l += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return l


## Le point du chemin un peu devant lui. S'il a débordé dans un virage, il revient sur sa ligne.
func _devant(avance: float) -> Vector3:
	var p := place
	if not _chemin.is_empty():
		var ligne := _chemin[0] - _depuis
		ligne.y = 0.0
		var long2 := ligne.length_squared()
		if long2 > 1e-4:
			p = _depuis + ligne * clampf((place - _depuis).dot(ligne) / long2, 0.0, 1.0)
	for q in _chemin:
		var l := Vector2(q.x - p.x, q.z - p.z).length()
		if l >= avance:
			return p.lerp(q, avance / maxf(l, 1e-5))
		avance -= l
		p = q
	return p


func regarde_devant() -> Vector3:
	if _chemin.is_empty():
		return place + Basis(Vector3.UP, cap) * Vector3(0, 0.25, 0.8)
	return _devant(0.7) + Vector3(0, 0.12, 0)


# ---------------------------------------------------------------- à chaque image


func maj(delta: float) -> void:
	_dt = maxf(delta, 0.001)
	temps += delta
	if saut > 0.0:
		_bondit(delta)
	else:
		_avance(delta)
	if _pivot != Vector2.ZERO and progres < 1.0:
		cap = lerp_angle(_pivot.x, _pivot.y, smoothstep(0.0, 1.0, progres))
	_queue_haute = lerpf(_queue_haute, queue_haute, 1.0 - exp(-delta * 2.5))
	_vise(temps)
	_melange(delta)
	_pas(delta)
	if saut > 0.0:
		_corps_en_saut()
	else:
		_corps_en_marche(delta)
	_pattes(delta)
	corps.libres = _libre
	corps.calcule(f, v)
	if saut <= 0.0:
		_tasse = lerpf(_tasse, 0.0, 1.0 - exp(-delta * 3.0))
		if corps.tension > 0.985 and _etat.count(LIBRE) == 0:
			_tasse = minf(_tasse + (corps.tension - 0.985) * delta * 6.0, 0.02)
	corps.applique()


## Avance le long du chemin comme un animal : il accélère, tourne en avançant, freine.
func _avance(delta: float) -> void:
	var veut := 0.0
	var ecart := 0.0
	if not _chemin.is_empty():
		while _chemin.size() > 1 and _plat(_chemin[0] - place) < 0.07 + 0.05 * vitesse:
			_depuis = _chemin[0]
			_chemin.remove_at(0)
		var l := reste()
		var d := _devant(0.13 + 0.16 * vitesse) - place
		ecart = angle_difference(cap, atan2(d.x, d.z))
		veut = minf(_allure, sqrt(2.0 * (1.0 + _allure) * maxf(l - 0.015, 0.0)) + 0.05)
		# demi-tour : il tourne presque sur place, puis repart
		veut *= lerpf(1.0, 0.16, smoothstep(0.5, 1.5, absf(ecart)))
		veut = minf(veut, 2.6 / maxf(absf(ecart) * 4.0, 0.4) + 0.15)
		# un meuble juste devant pendant qu'il tourne : il ralentit et tourne plus court
		if place.y < 0.05 and absf(ecart) > 0.15:
			var nez := place + Vector3(sin(cap), 0, cos(cap)) * (0.10 + 0.25 * vitesse)
			veut *= lerpf(0.25, 1.0, smoothstep(0.10, 0.28, Lieux.air(Vector2(nez.x, nez.z))))
		if l < 0.035 or (l < 0.10 and absf(ecart) > 1.2):
			_chemin.clear()
			veut = 0.0
			ecart = 0.0
			if _cap_final == INF:
				arrive.emit()
	elif _cap_final != INF:
		ecart = angle_difference(cap, _cap_final)
		if absf(ecart) < 0.05 and absf(rotation) < 0.3:
			_cap_final = INF
			ecart = 0.0
			arrive.emit()
	# il ne démarre que lorsque son corps est prêt : levé, tourné vers le départ
	if nom not in ["marche", "debout"]:
		veut = 0.0
		ecart = 0.0
	elif nom == "marche" and progres < 1.0:
		var debut := 0.4 if _d_en_bas else 0.05
		veut *= smoothstep(debut, debut + 0.55, progres)
		ecart *= smoothstep(debut, debut + 0.45, progres)
	var force := 1.3 + 2.6 * maxf(_allure - 0.6, 0.0)
	vitesse = move_toward(vitesse, veut, delta * (force if veut > vitesse else force * 1.25))
	var max_tour := minf(2.7, 3.4 / maxf(vitesse, 0.5))
	rotation = move_toward(
		rotation,
		clampf(ecart * 4.2, -max_tour, max_tour),
		delta * (10.0 if vitesse < 1.0 else 14.0)
	)
	var milieu := cap + rotation * delta * 0.5
	cap = wrapf(cap + rotation * delta, -PI, PI)
	place += Vector3(sin(milieu), 0, cos(milieu)) * vitesse * delta
	place.y = lerpf(place.y, hauteur.call(place), 1.0 - exp(-delta * 9.0))
	effort = lerpf(effort, smoothstep(0.7, 2.0, vitesse), 1.0 - exp(-delta * 2.0))


static func _plat(d: Vector3) -> float:
	return Vector2(d.x, d.z).length()


## La posture voulue à l'instant t, avec ses petits mouvements vivants.
func _vise(t: float) -> void:
	var b := _base(nom)
	_but_f = b[0].duplicate()
	_but_v = b[1].duplicate()
	var o := TAU * t / 4.0
	if _queue_haute > 0.01 and nom in DEBOUTS:
		var bas := _plis(_but_v)
		var haut := _but_v.duplicate()
		for i in 7:
			var onde := 0.10 * sin(TAU * phase - i * 0.5) * (0.2 + 0.15 * i)
			haut[Corps.QUEUE + i] = QUEUE_HAUTE[i] + Vector3(onde, 0, 0)
		haut = _plis(haut)
		for i in 7:
			haut[i] = bas[i].lerp(haut[i], smoothstep(0.0, 1.0, _queue_haute))
		_deplie(haut, _but_v)
	match nom:
		"debout":
			_but_v[Corps.BP] += Vector3(0.002 * sin(o), 0.0012 * sin(o + 1.2), 0)
			_queue(3.0, 4.0, o)
		"assis", "toilette", "patte":
			_but_f[Corps.SP] += 0.5 * sin(o)
			_but_f[Corps.SP + 3] += 0.6 * sin(o)
			# le bout de la queue se soulève et se repose
			_but_v[Corps.QUEUE + 5].y += 0.09 + 0.10 * sin(o)
			_but_v[Corps.QUEUE + 6] += Vector3(0.28 * sin(o + 1.2), 0.33 + 0.33 * sin(o - 0.6), 0)
		"couche":
			_but_f[Corps.SP] += 0.5 * sin(o)
			_but_f[Corps.SP + 3] += 0.5 * sin(o)
	match nom:
		"toilette":
			var l := maxf(0.0, sin(TAU * 1.2 * t))
			_but_v[Corps.COTE + Corps.PAUME].y += 0.005 * l
			_but_f[Corps.TETE] -= 9.0 * l
		"patte":
			var w := sin(TAU * 2.0 * clampf((t - 0.24) / 0.93, 0.0, 1.0))
			_but_v[Corps.PAUME] += Vector3(-0.036 * w, -0.032 * w, 0.010 * absf(w))
			_but_v[Corps.MAIN] += Vector3(-0.45 * w, -0.5 * w, 0)
			_but_v[Corps.DOIGT] += Vector3(-0.3 * w, 0, 0)
			_but_f[Corps.TETE + 1] -= 4.0 * w
			_but_f[Corps.TETE + 2] += 3.0 * w
		"gratte":  # une patte tire pendant que l'autre revient devant
			for k in 2:
				var w := TAU * 1.05 * t + PI * k
				_but_f[Corps.APPUI + k] = 0.0
				_but_v[Corps.COTE * k + Corps.PAUME] += Vector3(
					0, 0.016 * maxf(0.0, sin(w)), -0.030 * cos(w)
				)
				_but_f[Corps.OMO + 2 * k] += 5.0 * cos(w)
			_but_f[Corps.SY + 2] += 2.0 * cos(TAU * 1.05 * t)
			_but_f[Corps.TETE + 2] += 2.5 * cos(TAU * 1.05 * t)
		"renifle":  # il suit l'odeur, le nez au ras du sol
			_but_f[Corps.COUY] += 7.0 * sin(o * 1.3)
			_but_f[Corps.TETE + 1] += 12.0 * sin(o * 1.3 + 0.5)
			_but_f[Corps.COU] += 3.0 * sin(o * 2.9)
			_but_f[Corps.TETE] += 1.6 * sin(TAU * 3.2 * t) * smoothstep(-0.2, 0.4, sin(o * 1.1))
		"rond", "pain":
			_but_f[Corps.SP + 1] += 0.5 * sin(o)
		"ventre":
			_but_f[Corps.TETE + 2] += 3.0 * sin(o * 1.25)
			for k in 2:
				var m := 0.012 * sin(o * 1.25 + PI * k)
				_but_v[Corps.COTE * k + Corps.PAUME] += Vector3(m * 0.1, m * 0.5, m)
				_but_v[Corps.COTE * k + Corps.PIED].z -= m
				_but_v[Corps.COTE * k + Corps.JARRET].z -= m * 0.6


## La queue ondule : une vague va de la base vers le bout.
func _queue(cote: float, haut: float, o: float) -> void:
	for i in 7:
		var r := (
			Basis(Vector3.UP, deg_to_rad(cote * (i + 1) * 0.7 * sin(o - i * 0.55)))
			* Basis(Vector3.RIGHT, deg_to_rad(haut * (i + 1) * 0.6 * sin(o - i * 0.63)))
		)
		_but_v[Corps.QUEUE + i] = r * _but_v[Corps.QUEUE + i]


## Passe d'une posture à l'autre : l'écart avec la nouvelle s'efface, sans jamais casser l'élan.
func _melange(delta: float) -> void:
	_t_change += delta
	progres = clampf(_t_change / _d_change, 0.0, 1.0)
	var e := _hier_f
	_hier_f = _sorti_f
	_sorti_f = e
	var ev := _hier_v
	_hier_v = _sorti_v
	_sorti_v = ev
	if progres >= 1.0 and _t_change > 0.7:
		_sorti_f = _but_f.duplicate()
		_sorti_v = _but_v.duplicate()
	else:
		var garde := PackedFloat32Array()
		for g: Array in _temps_groupes:
			var x := clampf((progres - g[0]) / (g[1] - g[0]), 0.0, 1.0)
			garde.append(1.0 - x * x * x * (x * (x * 6.0 - 15.0) + 10.0))
		var lance := _t_change * exp(-_t_change * 11.0)
		for i in Corps.NF:
			_sorti_f[i] = _but_f[i] + _ecart_f[i] * garde[GROUPE_F[i]] + _elan_f[i] * lance
		for i in Corps.NV:
			_sorti_v[i] = _but_v[i] + _ecart_v[i] * garde[GROUPE_V[i]] + _elan_v[i] * lance
		for i in PAIRES.size():
			var p: Array = PAIRES[i]
			var q := (
				_tourne(_virages[i][1] * lance)
				* _tourne(_virages[i][0] * garde[GROUPE_V[p[0]]])
				* _oriente(_but_v[p[0]], _but_v[p[1]])
			)
			_sorti_v[p[0]] = q * Vector3.RIGHT
			_sorti_v[p[1]] = q * Vector3.UP
		for k in 2:
			var c := Corps.COTE * k
			var pied := _sorti_v[Corps.LIGNE + 3 * k + 2]
			_sorti_v[c + Corps.JARRET] = _sorti_v[c + Corps.PIED] - pied * corps.meta
		var plis := _plis(_but_v)
		for i in 7:
			plis[i] += _queue_de[i] * garde[7]
		_deplie(plis, _sorti_v)
	f = _sorti_f.duplicate()
	v = _sorti_v.duplicate()


# ---------------------------------------------------------------- pattes


static func _selon(vit: float, colonne: int) -> float:
	for i in range(1, PAS.size()):
		if vit < PAS[i][0]:
			var a: Array = PAS[i - 1]
			var b: Array = PAS[i]
			return lerpf(a[colonne], b[colonne], (vit - a[0]) / (b[0] - a[0]))
	return PAS[-1][colonne]


func trot() -> float:
	return smoothstep(0.85, 1.15, vitesse) * (1.0 - galop())


func galop() -> float:
	return smoothstep(1.65, 2.0, vitesse)


## Quand chaque patte se pose dans le cycle : le pas (l'une après l'autre), le trot (en diagonale),
## le galop (les deux arrière, puis les deux avant).
func _moment(i: int) -> float:
	var t := lerpf(0.25, 0.5, smoothstep(0.85, 1.15, vitesse))
	var pas: float = [t, t + 0.5, 0.0, 0.5][i]
	var gal: float = [0.70, 0.58, 0.0, 0.06][i]
	return pas + wrapf(gal - pas, -0.5, 0.5) * galop()


func _au_sol(p: Vector3) -> Vector3:
	var q := place + Basis(Vector3.UP, cap) * Vector3(p.x, 0, p.z)
	q.y = hauteur.call(q)
	return q


## Où sera le corps dans t secondes, s'il continue comme ça.
func _dans(t: float) -> Array:
	var c := cap + rotation * t
	var m := cap + rotation * t * 0.5
	return [place + Vector3(sin(m), 0, cos(m)) * vitesse * t, c]


func _pas(delta: float) -> void:
	if saut > 0.0:
		return
	var agite := absf(vitesse) + 0.13 * absf(rotation)
	# assis ou couché, il soulève d'abord l'arrière-train ; les pattes partent après
	if nom == "marche" and _d_en_bas and progres < 0.5:
		return
	var marche_voulue := nom == "marche" and agite > 0.05
	if marche_voulue and not _en_marche:
		_en_marche = true
		# premier pas : une patte avant, l'autre côté du virage
		phase = 0.89 if rotation <= 0.0 else 0.39
		for i in 4:
			_u[i] = minf(fposmod(phase - _moment(i), 1.0), 0.62)
	elif not marche_voulue and _en_marche:
		_en_marche = false
	if _en_marche:
		_cadence(delta, agite)
	else:
		_replace(delta)


## Marche, trot, galop : chaque patte suit son rang dans le cycle.
func _cadence(delta: float, agite: float) -> void:
	var longueur := _selon(agite, 1)
	var duree := longueur / maxf(agite, 0.12)
	if absf(rotation) > 0.01:
		duree = minf(duree, maxf(0.42, 1.15 / absf(rotation)))
	duree = minf(duree, 1.15)
	var appui := _selon(agite, 2)
	phase = fposmod(phase + delta / duree, 1.0)
	for i in 4:
		var veut := fposmod(phase - _moment(i), 1.0)
		var ecart := wrapf(veut - _u[i], -0.5, 0.5)
		var a := appui + (0.02 + 0.09 * galop() if i > 1 else -0.01)
		var avance := delta / duree * (1.0 + clampf(ecart * 4.0, -0.55, 0.9))
		if _etat[i] == LEVEE:  # en l'air, ni un éclair pour rattraper son rang, ni un ralenti
			avance = clampf(avance, delta * (1.0 - a) / 0.36, delta * (1.0 - a) / 0.17)
		_u[i] += avance
		if _etat[i] != LEVEE:
			# trop tendue, ou son tour est venu : elle se lève
			var bout: float = corps.tensions[i]
			if _u[i] >= a or bout > 1.03 or (bout > 0.996 and _u[i] > a * 0.5):
				_u[i] = maxf(_u[i], a)
				_leve(i)
			else:
				continue
		_s[i] = maxf(_s[i], (_u[i] - a) / (1.0 - a))
		if _s[i] >= 1.0:
			_u[i] = 0.0
			_s[i] = 0.0
			_etat[i] = POSEE
			_hausse[i] = 0.0
			continue
		# elle ira là où sera le corps au milieu du prochain appui
		var d := _dans((1.0 - _s[i]) * (1.0 - a) * duree + a * duree * 0.5)
		var neutre := v[APPUIS[i]]
		neutre.z += (0.035 if i > 1 else 0.02) * galop()
		var but: Vector3 = d[0] + Basis(Vector3.UP, d[1]) * Vector3(neutre.x, 0, neutre.z)
		but.y = hauteur.call(but)
		_vole(i, but, d[1])
		_hausse[i] = (0.040 if i < 2 else 0.028) * lerpf(0.65, 1.35, smoothstep(0.2, 1.6, agite))
		if i < 2:
			_hausse[i] += 0.035 * galop()


func _leve(i: int) -> void:
	_etat[i] = LEVEE
	_s[i] = 0.0
	_de[i] = _sol[i]
	_de_cap[i] = _sol_cap[i]
	_vers[i] = Vector3.INF


## La patte en l'air vise l'endroit où elle va se poser ; s'il change, elle y glisse.
func _vole(i: int, but: Vector3, vers: float) -> void:
	if _vers[i].is_finite():
		var suit := 1.0 - exp(-_dt * 14.0)
		_vers[i] = _vers[i].lerp(but, suit)
		_vers_cap[i] = lerp_angle(_vers_cap[i], vers, suit)
	else:
		_vers[i] = but
		_vers_cap[i] = vers
	var x := _s[i]
	var k := x * x * (3.0 - 2.0 * x)
	_sol[i] = _de[i].lerp(_vers[i], k)
	_sol_cap[i] = _de_cap[i] + wrapf(_vers_cap[i] - _de_cap[i], -PI, PI) * k


## À l'arrêt : une patte mal placée fait un petit pas, jamais deux du même côté à la fois.
func _replace(delta: float) -> void:
	var en_l_air := 0
	for i in 4:
		if _etat[i] == LEVEE:
			_s[i] += delta / _duree[i]
			_vole(i, _au_sol(_but_v[APPUIS[i]]), cap)
			if _s[i] >= 1.0:
				_etat[i] = POSEE
				_s[i] = 0.0
				_hausse[i] = 0.0
			else:
				en_l_air += 1
	if en_l_air > 1:
		return
	var pire := 0.016
	var qui := -1
	for i in 4:
		if _libre[i] > 0.5:
			_sol[i] = _au_sol(_but_v[APPUIS[i]])
			_sol_cap[i] = cap
			continue
		if _etat[i] == LEVEE or _etat[i ^ 1] == LEVEE:
			continue
		var g: Array = _temps_groupes[[3, 4, 5, 6][i]]
		if progres < g[0]:
			continue
		var e := (
			_plat(_au_sol(_but_v[APPUIS[i]]) - _sol[i])
			+ 0.05 * absf(wrapf(cap - _sol_cap[i], -PI, PI))
		)
		if e > pire:
			pire = e
			qui = i
	if qui >= 0:
		_leve(qui)
		_duree[qui] = clampf(0.18 + pire * 1.3, 0.2, 0.42)
		_hausse[qui] = clampf(0.012 + pire * 0.12, 0.014, 0.035)


## Ramène chaque patte dans le repère du corps, avec le poignet et la cheville qui suivent.
func _pattes(delta: float) -> void:
	var inv := Basis(Vector3.UP, -cap)
	var course := clampf(_selon(vitesse, 1) * _selon(vitesse, 2) * 0.5, 0.06, 0.17)
	for i in 4:
		if saut <= 0.0:
			# une patte en l'air ne se pose qu'une fois arrivée à sa place
			if _but_f[Corps.APPUI + i] < 0.5 or progres > 0.7 or nom == "marche":
				_libre[i] = move_toward(_libre[i], 1.0 - _but_f[Corps.APPUI + i], delta / 0.24)
		var l := smoothstep(0.0, 1.0, _libre[i])
		var c := Corps.COTE * (i & 1)
		var a: int = APPUIS[i]
		var p := inv * (_sol[i] - place)
		var h := 0.0
		var tend := 0.0
		if _etat[i] == LEVEE:
			h = pow(sin(PI * _s[i]), 0.85)
			if i < 2 and _en_marche:
				# au galop, les pattes avant se tendent loin devant avant de se poser
				tend = galop() * smoothstep(0.35, 0.8, _s[i]) * (1.0 - smoothstep(0.78, 1.0, _s[i]))
		var tourne := Basis(Vector3.UP, wrapf(_sol_cap[i] - cap, -PI, PI) * (1.0 - l))
		var neutre := v[a]
		var semelle: float = neutre.y
		if saut > 0.0 and _saut.etape > 0:  # la posture bascule, mais la patte au sol y reste
			semelle = _base("tapi")[1][a].y
		var pose := Vector3(p.x, semelle + p.y + h * _hausse[i] + 0.035 * tend, p.z + 0.03 * tend)
		var recule := clampf((neutre.z - pose.z) / course, -1.3, 1.3) * _marche * (1.0 - l)
		# fin d'appui : le talon se lève avant les doigts
		var fin := 0.0
		if _en_marche:
			if _etat[i] == LEVEE:
				fin = 1.0 - smoothstep(0.0, 0.4, _s[i])
			else:
				fin = smoothstep(0.68, 1.0, _u[i] / _selon(vitesse, 2))
		_talon[i] = lerpf(_talon[i], fin, 1.0 - exp(-delta * 28.0))
		fin = _talon[i]
		if h > 0.0:  # le poignet se casse en douceur
			h = pow(sin(PI * _s[i]), 2.0)
		h *= clampf(_hausse[i] / 0.03, 0.0, 1.3) * (1.0 - 0.85 * tend)
		if i < 2:
			v[a] = pose.lerp(neutre, l)
			var mm := v[c + Corps.MAIN].normalized()
			var dd := v[c + Corps.DOIGT].normalized()
			# couché, la patte glisse à plat : le poignet ne se casse que s'il est debout
			var droite := smoothstep(0.2, 0.8, -mm.y) * (1.0 - l)
			mm = Corps.leve((37.0 * tend - 17.0 * fin - 58.0 * h) * droite) * mm
			dd = Corps.leve((-32.0 * fin - 56.0 * h) * droite) * dd
			_dirige(c + Corps.MAIN, c + Corps.MAINP, mm, tourne)
			_dirige(c + Corps.DOIGT, c + Corps.DOIGTP, dd, tourne)
			f[Corps.OMO + 2 * i] -= recule * 11.0
		else:
			var j := v[c + Corps.JARRET] - neutre
			j.z += (0.030 * recule - 0.016 * h) * (1.0 - l)
			j.y += (0.006 * recule + 0.012 * fin + 0.006 * h) * (1.0 - l)
			v[a] = pose.lerp(neutre, l)
			v[c + Corps.JARRET] = v[a] + tourne * j.normalized() * corps.meta
			var oo := v[c + Corps.ORTEIL].normalized()
			oo = Corps.leve((-23.0 * fin - 36.0 * h) * (1.0 - l)) * oo
			_dirige(c + Corps.ORTEIL, c + Corps.ORTEILP, oo, tourne)
			v[c + Corps.METAP] = tourne * v[c + Corps.METAP]
			v[Corps.LIGNE + 3 * (i & 1) + 2] = tourne * v[Corps.LIGNE + 3 * (i & 1) + 2]


## Change la direction d'un bout de patte : le dessus suit.
func _dirige(quoi: int, dessus: int, vers: Vector3, tourne := Basis.IDENTITY) -> void:
	var d := vers.normalized()
	v[dessus] = tourne * Corps.porte(v[quoi].normalized(), d, v[dessus])
	v[quoi] = tourne * d


# ---------------------------------------------------------------- corps


## Ce que le corps ajoute en marchant : bascule des hanches, dos qui ondule, qui se plie au galop.
func _corps_en_marche(delta: float) -> void:
	_marche = move_toward(_marche, 1.0 if _en_marche else 0.0, delta * 4.0)
	var c := rotation * 0.38 / maxf(vitesse, 0.20)
	_courbe = lerpf(_courbe, clampf(c, -0.95, 0.95) if _en_marche else 0.0, 1.0 - exp(-delta * 7.0))
	v[Corps.BP].y -= _tasse + 0.050 * affut * _marche
	f[Corps.CHAIR + 6] = maxf(f[Corps.CHAIR + 6], affut * _marche)
	f[Corps.COU] -= 14.0 * affut * _marche
	f[Corps.COU + 1] -= 6.0 * affut * _marche
	if _marche <= 0.0 and absf(_courbe) < 0.001:
		return
	var m := smoothstep(0.0, 1.0, _marche)
	f[Corps.CENTRE] = m * smoothstep(0.4, 1.0, progres)
	var t := trot()
	var g := galop()
	var p := (1.0 - t - g) * m * smoothstep(0.0, 0.5, vitesse + 0.1 * absf(rotation))
	var x := TAU * phase
	# au pas
	v[Corps.BP] += Vector3(0.003 * sin(x), 0.004 * sin(2.0 * x + 0.6) - 0.004, 0) * p
	f[Corps.BR] += 2.5 * sin(x + 0.3) * p
	f[Corps.BY] += 3.5 * cos(x) * p
	for i in 4:
		f[Corps.SY + i] -= [2.2, 1.8, 1.3, 1.2][i] * cos(x) * p
		f[Corps.SR + i] -= 1.1 * sin(x) * p
	# au trot : le dos reste droit, tout le corps rebondit à chaque diagonale
	v[Corps.BP].y += (0.006 * cos(2.0 * x + 2.4) - 0.008) * t * m
	f[Corps.BY] += 2.5 * cos(x) * t * m
	f[Corps.SY + 1] -= 2.5 * cos(x) * t * m
	f[Corps.COU] -= 5.0 * t * m
	# au galop : les pattes arrière passent devant les avant, dos rond ; puis il s'étire en vol
	if g > 0.0:
		var plie := cos(x - 0.15)
		plie = plie if plie > 0.0 else plie * 0.55
		v[Corps.BP].y += (0.012 * cos(x - 5.3) - 0.014) * g * m
		f[Corps.B] += (6.0 + 17.0 * plie) * g * m
		for i in 4:
			f[Corps.SP + i] -= ([5.0, 11.0, 10.0, 6.0][i] * plie + 1.5) * g * m
		f[Corps.COU] -= (12.0 - 9.0 * plie) * g * m
		f[Corps.COU + 1] -= 6.0 * g * m
	# en virage : la tête entre d'abord, le dos se courbe, la queue équilibre dehors
	var d := rad_to_deg(_courbe)
	f[Corps.BY] -= 0.36 * d
	for i in 4:
		f[Corps.SY + i] += [0.14, 0.18, 0.20, 0.20][i] * d
	f[Corps.COUY] += 0.12 * d
	f[Corps.COUY + 1] += 0.12 * d
	f[Corps.TETE + 1] += 0.55 * d
	f[Corps.BR] -= 6.0 * clampf(vitesse * rotation / 3.0, -1.0, 1.0)
	for i in 7:
		var vague := 5.0 * sin(x * (1.0 - g) - 0.55 * i + 1.9) * m * (0.5 + 0.12 * i)
		var souleve := (-14.0 * g * cos(x + 0.6 - 0.35 * i) + 10.0 * t + 22.0 * g) * m
		v[Corps.QUEUE + i] = (
			Basis(Vector3.UP, deg_to_rad(vague - d * (0.30 + 0.05 * i)))
			* Basis(Vector3.RIGHT, deg_to_rad(souleve * minf(1.0, 0.4 + 0.2 * i)))
			* v[Corps.QUEUE + i]
		)


# ---------------------------------------------------------------- sauts


## Saute vers un point (sol ou meuble). vite : bond de chasse, sans prendre son temps.
func saute(vers: Vector3, cap_vers: float, vite := false) -> void:
	var haut := vers.y - place.y
	var plat := _plat(vers - place)
	var bas := haut < -0.1
	var marge := 0.05 if haut > 0.1 else 0.10
	var h := maxf(haut, 0.0) + marge  # sommet du vol, au-dessus du départ
	var te := 0.30 if bas else 0.15
	# il pousse sur ses pattes arrière pendant te, puis il vole : vitesse voulue en quittant le sol
	var vy := G * (sqrt(te * te * 0.25 + 2.0 * h / G) - te * 0.5)
	if bas:  # il se penche, tend les pattes avant vers le sol et se laisse tomber
		vy = -0.35
	var monte := vy * te * 0.5
	var vol := (vy + sqrt(vy * vy + 2.0 * G * (monte - haut))) / G
	_saut = {
		de = place,
		vers = vers,
		cap = cap_vers,
		pret = 0.22 if vite else (0.62 if haut > 0.1 else 0.50),
		te = te,
		vy = vy,
		monte = monte,
		vol = vol,
		vx = plat / (te * 0.5 + vol),
		pente =
		(
			rad_to_deg(atan2(vy, plat / (te * 0.5 + vol))) * 0.85
			if haut > 0.1
			else (-34.0 if bas else 20.0)
		),
		fin = -30.0 if bas else 4.0,
		haut = haut,
		vite = vite,
		etape = 0,
	}
	saut = 0.0001
	_chemin.clear()
	_cap_final = INF
	_en_marche = false
	vitesse = 0.0
	rotation = 0.0
	change("tapi", _saut.pret * 0.9)


## Vrai dès que ses pattes ont quitté le sol.
func decolle() -> bool:
	return saut > 0.0 and saut > _saut.pret + _saut.te


## Où il atterrit, ou INF.
func cible_du_saut() -> Vector3:
	return _saut.vers if saut > 0.0 else Vector3.INF


func _bondit(delta: float) -> void:
	saut += delta
	_marche = move_toward(_marche, 0.0, delta * 5.0)
	_courbe = lerpf(_courbe, 0.0, 1.0 - exp(-delta * 10.0))
	var s := _saut
	var x: float = saut - s.pret
	cap = lerp_angle(cap, s.cap, 1.0 - exp(-delta * 8.0))
	var d := Vector3(s.vers.x - s.de.x, 0, s.vers.z - s.de.z).normalized()
	if x < 0.0:
		_replace(delta)
		return
	if s.etape == 0:
		s.etape = 1
		change("vol", 0.17)
	if x < s.te:
		var k: float = x / s.te
		place = s.de + d * s.vx * s.te * 0.5 * k * k + Vector3.UP * s.monte * k * k
	elif x < s.te + s.vol:
		var t: float = x - s.te
		place = s.de + d * s.vx * (s.te * 0.5 + t)
		place.y = s.de.y + s.monte + s.vy * t - 0.5 * G * t * t
	else:
		place = s.vers
	if s.etape == 1 and x > s.te + s.vol - 0.05:
		s.etape = 2
		change("tapi", 0.16)
	if s.etape == 2 and x > s.te + s.vol + 0.17:
		s.etape = 3
		change("debout", 0.42)
	if s.etape == 3 and x > s.te + s.vol + 0.42:
		saut = 0.0
		retombe.emit()


## En l'air, le corps bascule d'un bloc : les pattes libres tournent avec lui.
func _corps_en_saut() -> void:
	var s := _saut
	var x: float = saut - s.pret
	var pente := 0.0
	var vol: float = clampf((x - s.te) / s.vol, 0.0, 1.0)
	# les pattes avant touchent alors que l'arrière est encore en l'air
	var pose_av: float = s.te + s.vol - minf(0.10 / maxf(s.vx, 0.5), 0.10)
	if x < 0.0:
		pente = (6.0 if s.haut > 0.1 else -9.0) * smoothstep(-s.pret, 0.0, x)
		if s.vite or s.haut > 0.4:
			# il tortille des hanches juste avant de bondir
			var w := smoothstep(-0.45, -0.2, x) * (1.0 - smoothstep(-0.10, 0.0, x))
			f[Corps.BY] += 5.0 * w * sin(x * 26.0)
			f[Corps.SY] -= 5.0 * w * sin(x * 26.0)
	elif x < s.te:
		pente = lerpf(6.0 if s.haut > 0.1 else -9.0, s.pente, smoothstep(0.0, 1.0, x / s.te))
	else:
		pente = lerpf(s.pente, s.fin, smoothstep(0.0, 1.0, vol))
		pente *= 1.0 - smoothstep(pose_av, pose_av + (0.12 if s.fin > -10.0 else 0.26), x)
	f[Corps.CENTRE] = smoothstep(-0.08, 0.04, x) * (1.0 - smoothstep(pose_av, pose_av + 0.2, x))
	f[Corps.B] += pente * smoothstep(-s.pret, 0.02, x)
	var en_vol: bool = x > s.te * 0.9 and x < s.te + s.vol + 0.1
	if en_vol:
		# dos rond au milieu du vol, quand il ramène ses pattes arrière
		var rond := sin(PI * smoothstep(0.1, 1.0, vol))
		f[Corps.B] += 12.0 * rond
		for i in 4:
			f[Corps.SP + i] -= 6.0 * rond
	var r := Corps.leve(pente)
	var c := Vector3(0, 0.244, 0.052)
	var tend := smoothstep(0.15, 0.75, vol) if x > s.te else 0.0
	if s.haut < -0.1:
		tend = smoothstep(0.1, 0.9, x / s.te)
	var rentre := smoothstep(0.25, 0.85, vol)
	for i in 4:
		var cote := Corps.COTE * (i & 1)
		var signe := 1.0 - 2.0 * (i & 1)
		var pose_quand: float = pose_av + [0.0, 0.03, 0.09, 0.115][i]
		var tient: bool = x < (0.0 if i < 2 else s.te) or x >= pose_quand
		_but_f[Corps.APPUI + i] = 1.0 if tient else 0.0
		if tient:
			if x > 0.0 and _libre[i] >= 1.0:
				_etat[i] = POSEE
				_hausse[i] = 0.0
				# l'endroit où il se pose est compté depuis l'arrivée, pas depuis le corps encore en l'air
				var q: Vector3 = _base("debout")[1][APPUIS[i]]
				_sol[i] = s.vers + Basis(Vector3.UP, s.cap) * Vector3(q.x, 0, q.z)
				_sol[i].y = hauteur.call(_sol[i])
				_sol_cap[i] = s.cap
			_libre[i] = move_toward(_libre[i], 0.0, _dt * 9.0)
		else:
			_libre[i] = move_toward(_libre[i], 1.0, _dt * 9.0)
		if _libre[i] <= 0.0:
			continue
		# la patte se détache du sol peu à peu : elle bascule avec le corps en même temps
		var l := smoothstep(0.0, 1.0, _libre[i])
		var rb := Corps.leve(pente * l)
		if i < 2:
			# pattes avant : repliées, puis tendues vers l'endroit où il va se poser
			var pp := v[cote + Corps.PAUME].lerp(Vector3(0.032 * signe, 0.080, 0.380), tend)
			var mm := v[cote + Corps.MAIN].lerp(Vector3(0, -0.75, 0.65), tend)
			var dd := v[cote + Corps.DOIGT].lerp(Vector3(0, -0.25, 0.95), tend)
			v[cote + Corps.PAUME] = c + r * (pp - c)
			_dirige(cote + Corps.MAIN, cote + Corps.MAINP, v[cote + Corps.MAIN].lerp(mm, l), rb)
			_dirige(cote + Corps.DOIGT, cote + Corps.DOIGTP, v[cote + Corps.DOIGT].lerp(dd, l), rb)
		else:
			# pattes arrière : tendues derrière, puis ramenées sous le ventre
			var jj := v[cote + Corps.JARRET].lerp(Vector3(0.036 * signe, 0.095, -0.13), rentre)
			var pp := v[cote + Corps.PIED].lerp(Vector3(0.038 * signe, 0.030, -0.05), rentre)
			var oo := v[cote + Corps.ORTEIL].lerp(Vector3(0, -0.35, 0.94), rentre)
			var pied := (v[cote + Corps.JARRET] - v[cote + Corps.PIED]).lerp(jj - pp, l)
			v[cote + Corps.PIED] = c + r * (pp - c)
			v[cote + Corps.JARRET] = v[cote + Corps.PIED] + rb * pied
			_dirige(
				cote + Corps.ORTEIL, cote + Corps.ORTEILP, v[cote + Corps.ORTEIL].lerp(oo, l), rb
			)
	for i in 7:
		v[Corps.QUEUE + i] = (
			Corps.leve(pente * 0.6 * smoothstep(0.0, 0.14, x)) * v[Corps.QUEUE + i]
		)
