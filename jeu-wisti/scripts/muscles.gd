class_name Muscles
extends RefCounted
## Les os d'appoint : muscles et plis de la peau autour de chaque articulation. Leur place se déduit
## à chaque image de celle des vrais os, donc la chair est juste dans toutes les positions, même
## celles qu'on n'a jamais dessinées. atelier/muscles.py fait le même calcul : il a servi à régler
## les attaches de la peau sur des simulations de vraie chair (atelier/11_anatomie.py).

## MI : à mi-chemin de deux os. DROIT : comme l'os suivi, sans la torsion qu'il a prise autour de
## lui-même. TORD : l'os de départ, avec une part de la torsion de l'autre. SUIT : la peau entre
## le tronc et l'articulation.
enum { MI, DROIT, TORD, SUIT }
const TRONC := -1
## nom : comment, os de départ, os suivi, articulation qui le porte, part
const AVANT := {
	"aisselle": [MI, TRONC, 1, 1, 0.35],
	"deltoide": [MI, 0, 1, 1, 0.5],
	"triceps": [DROIT, 0, 1, 1, 0.25],
	"poitrail": [SUIT, TRONC, 1, 2, 0.45],
	"coude": [MI, 1, 2, 2, 0.5],
	"radius": [TORD, 2, 3, 3, 0.5],
	"poignet": [MI, 2, 3, 3, 0.5],
	"paume": [MI, 3, 4, 4, 0.5],
}
const ARRIERE := {
	"aine": [MI, TRONC, 0, 0, 0.35],
	"fesse": [MI, TRONC, 0, 0, 0.7],
	"quadriceps": [DROIT, TRONC, 0, 0, 0.25],
	"flanc": [SUIT, TRONC, 0, 1, 0.45],
	"genou": [MI, 0, 1, 1, 0.5],
	"tibia": [TORD, 1, 2, 2, 0.5],
	"jarret": [MI, 1, 2, 2, 0.5],
	"plante": [MI, 2, 3, 3, 0.5],
}

var _s: Skeleton3D
var _corps: Corps
var _racine: Transform3D
var _pattes: Array[Dictionary] = []
var _tour: Array[Quaternion] = []  ## la rotation de chaque os, tronc d'abord


func _init(corps: Corps, s: Skeleton3D) -> void:
	_s = s
	_corps = corps
	_racine = s.get_bone_global_rest(s.find_bone("racine")).affine_inverse()
	for k in 2:
		_patte(".L" if k == 0 else ".R", AVANT, 16 + 10 * k, 5, 5, k == 1)
		_patte(".L" if k == 0 else ".R", ARRIERE, 21 + 10 * k, 4, 1, k == 1)


func _patte(
	cote: String, noms: Dictionary, premier: int, os: int, tronc: int, droite: bool
) -> void:
	var l := []
	var regles := [MusclesRegles.TOURNE_AVANT, MusclesRegles.GLISSE_AVANT]
	if noms != AVANT:
		regles = [MusclesRegles.TOURNE_ARRIERE, MusclesRegles.GLISSE_ARRIERE]
	for nom: String in noms:
		var m: Array = noms[nom]
		var tourne: int = premier + (m[1] if m[0] == TORD else m[2])
		var axe := (_corps.repos(tourne + 1) - _corps.repos(tourne)).normalized()
		var os_ici := _s.find_bone(nom + cote)
		var porte := premier + (m[3] as int)
		var muscle := [os_ici, m[0], m[1] + 1, m[2] + 1, porte, m[4], axe]
		muscle.append(_par_trois(regles[0], l.size(), os * 4))
		muscle.append(_par_trois(regles[1], l.size(), os * 4))
		l.append(muscle)
	(
		_pattes
		. append(
			{
				muscles = l,
				premier = premier,
				os = os,
				tronc = tronc,
				droite = droite,
			}
		)
	)


## Les règles d'un muscle, trois plis à la fois : une seule multiplication au lieu de trois.
static func _par_trois(regles: PackedVector3Array, muscle: int, plis: int) -> Array[Basis]:
	var l: Array[Basis] = []
	for f in range(0, plis, 3):
		var b := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		for k in mini(3, plis - f):
			b[k] = regles[muscle * plis + f + k]
		l.append(b)
	return l


## À appeler quand les vrais os sont en place.
func applique() -> void:
	var base := _racine.basis.get_rotation_quaternion()
	for p in _pattes:
		var plis := _plis(p.premier, p.os, p.tronc, p.droite)
		var n := plis.size()
		for m: Array in p.muscles:
			var part: float = m[5]
			var q := _tour[m[2]].inverse() * _tour[m[3]]
			var ou := _corps.lieu[m[4]]
			match m[1]:
				DROIT:
					var v := _vrille(q, m[6])
					q = q * v.inverse() * _part(v, part)
				TORD:
					q = _part(_vrille(q, m[6]), part)
				_:
					q = _part(q, part)
			if m[1] == SUIT:
				var t: int = p.tronc
				var la := _corps.repos(m[4]) - _corps.repos(t)
				ou = (_corps.lieu[t] + _corps.tour[t] * la).lerp(ou, part)
			var r := Vector3.ZERO
			var g := Vector3.ZERO
			var tourne: Array[Basis] = m[7]
			var glisse: Array[Basis] = m[8]
			for f in n:
				r += tourne[f] * plis[f]
				g += glisse[f] * plis[f]
			if p.droite:
				r = Vector3(r.x, -r.y, -r.z)
				g.x = -g.x
			q = _tour[m[2]] * q
			ou += q * g
			var angle := r.length()
			if angle > 1e-6:
				q = q * Quaternion(r / angle, angle)
			_s.set_bone_pose_rotation(m[0], base * q)
			_s.set_bone_pose_position(m[0], _racine * ou)


## De combien chaque articulation de la patte est pliée (rien : debout), la droite vue en miroir ;
## trois nombres par trois.
func _plis(premier: int, os: int, tronc: int, droite: bool) -> PackedVector3Array:
	var plis := PackedFloat32Array()
	_tour.clear()
	_tour.append(_corps.tour[tronc].get_rotation_quaternion())
	for i in os:
		_tour.append(_corps.tour[premier + i].get_rotation_quaternion())
		var q := _tour[i].inverse() * _tour[i + 1]
		q = q if q.w >= 0.0 else -q
		if droite:
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		plis.append(q.x)
		plis.append(q.y)
		plis.append(q.z)
		plis.append(1.0 - q.w)
	var l := PackedVector3Array()
	plis.resize((plis.size() + 2) / 3 * 3)
	for i in range(0, plis.size(), 3):
		l.append(Vector3(plis[i], plis[i + 1], plis[i + 2]))
	return l


static func _part(q: Quaternion, part: float) -> Quaternion:
	return Quaternion.IDENTITY.slerp(q, part)


## La part de q qui tourne autour de l'axe.
static func _vrille(q: Quaternion, axe: Vector3) -> Quaternion:
	var t := Vector3(q.x, q.y, q.z).dot(axe)
	var n := sqrt(t * t + q.w * q.w)
	if n < 1e-6:
		return Quaternion.IDENTITY
	return Quaternion(axe.x * t / n, axe.y * t / n, axe.z * t / n, q.w / n)
