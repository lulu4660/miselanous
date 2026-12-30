class_name Pantin
extends RefCounted
## Son corps physique : dix-sept morceaux qui ont un poids, tenus par ses articulations, et une
## queue. Rien n'est joué d'avance : la main le tient, le sol le repousse, le reste suit.
##
## Un chat n'est pas une poupée molle : ses muscles tirent chaque articulation vers la posture du
## moment (tonus), et aucune ne plie plus loin que dans ses vraies positions (essais/test_folies.gd
## le vérifie). Calcul par positions, en petits pas : il ne peut ni s'étirer, ni exploser.

enum { BASSIN, VENTRE, POITRINE, COU, CRANE, BRAS, AVANT, MAIN, CUISSE, JAMBE, PIED }
const N := 17
const COTE := 6  ## d'une patte gauche à la même, à droite
const PATTES := [BRAS, AVANT, MAIN, CUISSE, JAMBE, PIED]

## Chaque morceau, debout au repos : son os, l'articulation qui le porte (os), le morceau qui le
## porte, sa masse (kg), le milieu de cette masse, et comme il est long à faire tourner (m).
const MORCEAUX := [
	[1, 1, -1, 1.15, Vector3(0, 0.262, -0.135), 0.075],
	[4, 3, BASSIN, 1.30, Vector3(0, 0.258, 0.020), 0.080],
	[5, 5, VENTRE, 1.25, Vector3(0, 0.262, 0.165), 0.075],
	[6, 6, POITRINE, 0.30, Vector3(0, 0.335, 0.235), 0.050],
	[8, 8, COU, 0.42, Vector3(0, 0.392, 0.340), 0.050],
	[17, 17, POITRINE, 0.17, Vector3(0.049, 0.222, 0.215), 0.045],
	[18, 18, BRAS, 0.09, Vector3(0.045, 0.115, 0.196), 0.050],
	[19, 19, AVANT, 0.06, Vector3(0.036, 0.024, 0.218), 0.034],
	[21, 21, BASSIN, 0.30, Vector3(0.042, 0.237, -0.092), 0.050],
	[22, 22, CUISSE, 0.12, Vector3(0.042, 0.143, -0.132), 0.050],
	[23, 23, JAMBE, 0.08, Vector3(0.032, 0.058, -0.198), 0.042],
]

## Jusqu'où tourne chaque articulation, de part et d'autre du repos (degrés, côté gauche) : le long
## de l'axe gauche-droite (elle plie), de l'axe vertical, puis de l'axe avant-arrière.
const PLIS := [
	[Vector3.ZERO, Vector3.ZERO],
	[Vector3(-14, -32, -24), Vector3(74, 32, 24)],
	[Vector3(-12, -28, -22), Vector3(42, 28, 22)],
	[Vector3(-46, -36, -20), Vector3(48, 36, 20)],
	[Vector3(-50, -44, -34), Vector3(52, 44, 34)],
	[Vector3(-95, -30, -42), Vector3(86, 32, 46)],
	[Vector3(-104, -10, -26), Vector3(35, 16, 12)],
	[Vector3(-42, -18, -15), Vector3(92, 12, 18)],
	[Vector3(-66, -22, -26), Vector3(64, 26, 56)],
	[Vector3(-70, -6, -10), Vector3(64, 6, 11)],
	[Vector3(-108, -18, -40), Vector3(38, 14, 42)],
]

## Les boules de chair qui touchent le monde : morceau, centre debout au repos, rayon (m).
const BOULES := [
	[BASSIN, Vector3(0.026, 0.288, -0.140), 0.070],
	[BASSIN, Vector3(-0.026, 0.288, -0.140), 0.070],
	[BASSIN, Vector3(0, 0.300, -0.185), 0.050],
	[VENTRE, Vector3(0, 0.296, -0.005), 0.080],
	[VENTRE, Vector3(0, 0.262, 0.040), 0.070],
	[POITRINE, Vector3(0.020, 0.282, 0.150), 0.070],
	[POITRINE, Vector3(-0.020, 0.282, 0.150), 0.070],
	[POITRINE, Vector3(0, 0.272, 0.215), 0.056],
	[COU, Vector3(0, 0.345, 0.240), 0.050],
	[CRANE, Vector3(0, 0.408, 0.330), 0.056],
	[CRANE, Vector3(0, 0.374, 0.398), 0.030],
	[AVANT, Vector3(0.051, 0.178, 0.186), 0.026],
	[MAIN, Vector3(0.037, 0.050, 0.209), 0.018],
	[MAIN, Vector3(0.036, 0.016, 0.232), 0.016],
	[JAMBE, Vector3(0.050, 0.178, -0.066), 0.032],
	[PIED, Vector3(0.033, 0.106, -0.200), 0.019],
	[PIED, Vector3(0.030, 0.016, -0.176), 0.016],
]
const PREMIERE_PATTE := 11  ## à partir de cette boule, il y en a une de chaque côté
## Ce qui ne se traverse pas : les bouts de pattes contre le tronc et la tête, et entre eux.
const TRONC := [
	[BASSIN, Vector3(0, 0.285, -0.125), 0.062],
	[VENTRE, Vector3(0, 0.285, 0.015), 0.066],
	[POITRINE, Vector3(0, 0.285, 0.150), 0.060],
	[CRANE, Vector3(0, 0.400, 0.345), 0.052],
]

const ANNEAUX := 7
const G := 9.81
const PAS := 0.0024  ## un petit pas de calcul (s)
const RETARD := 0.03  ## les bras ne tirent pas plus fort au-delà (m)
const FORCE := 60.0  ## ce que peut une main, en accélération (m/s²)
const PAS_TENU := 0.0034  ## et quand on le porte : rien ne le cogne, et cela peut durer
const VITE := 5.0  ## rien de lui ne va plus vite que ça (m/s)
const GLISSE := 0.03  ## ce que son omoplate peut glisser sur ses côtes (m)
const RAS := 0.014  ## le bout de ses pattes, posées à plat (m)
const TOUPIE := 24.0  ## ni ne tourne plus vite (radians par seconde)
const PEINE := Vector2(0.018 * 0.018, 0.30 * 0.30)  ## au-delà, il est coincé : écart², torsion²
const MARGE := 0.03  ## on cherche les obstacles d'un peu plus loin, une fois par image

var taille := 1.0  ## la sienne (voir Allure.taille) : ici, tout se calcule en mètres d'adulte
var actif := false
var poids := 0.0  ## 1 : son corps suit la physique, 0 : l'animation
var tonus := 3.0  ## la force de ses muscles : combien de fois par seconde ils le ramèneraient
var pattes := 2.0  ## la même, pour ses pattes
var nuque := 4.0  ## et pour son cou : un chat éveillé garde la tête droite
var redresse := 0.0  ## il cherche à se remettre à l'endroit (radians par seconde)
var tourne := 0.0  ## et face au bon côté
var aplomb := 0.0  ## sa tête reste droite quand son corps bascule, comme chez tous les chats
var rappel := 0.0  ## il rejoint la place que veut l'animation (1/s)
var allege := 0.0  ## la part de son poids que portent tes bras, ou ses pattes déjà posées
var serre := 4.0  ## tes mains amortissent le balancement (1/s)
var glisse := 1.0  ## ce qu'il reste d'adhérence sous lui
var affole := 0.0  ## 1 : ses quatre pattes courent dans le vide, ou sur un sol qui glisse
var aisselles := Vector3.ZERO  ## le creux de ses pattes avant, dans la posture demandée
## Ce qui le tient : {morceau, ou (dans ce morceau, depuis son milieu), la (dans la pièce), force}
var prises: Array[Dictionary] = []
var touches := 0  ## combien de ses boules touchent quelque chose
var choc := 0.0  ## la force du dernier coup reçu (m/s)
var choc_ou := Vector3.ZERO

var lieu := PackedVector3Array()  ## le milieu de chaque morceau, dans la pièce
var tour: Array[Quaternion] = []  ## sa rotation depuis le repos
var vit := PackedVector3Array()
var spin := PackedVector3Array()

var _im := PackedFloat32Array()  ## 1 / masse
var _ii := PackedFloat32Array()  ## 1 / inertie
var _os := PackedInt32Array()
var _joint := PackedInt32Array()
var _porte := PackedInt32Array()
var _centre := PackedVector3Array()  ## du bout de l'os au milieu de la masse, au repos
var _mini := PackedVector3Array()
var _maxi := PackedVector3Array()
var _mini_ici := PackedVector3Array()  ## et en ce moment (voir _s_assouplit)
var _maxi_ici := PackedVector3Array()
var _trop := PackedVector3Array()  ## de combien sa pose de départ dépassait
var _souple := 0.0
var _haut := PackedVector3Array()  ## où l'articulation s'accroche dans le morceau qui le porte
var _bas := PackedVector3Array()  ## et dans lui
var _voulu: Array[Quaternion] = []  ## l'angle que veut la posture
var _droit: Array[Quaternion] = []  ## et sa place dans la pièce
var _la := PackedVector3Array()
var _porte_a := Vector3.ZERO  ## la vitesse des bras qui le portent : il ne traîne pas derrière
var _lieu_de := PackedVector3Array()
var _tour_de: Array[Quaternion] = []
var _bm := PackedInt32Array()  ## les boules : morceau, place, rayon
var _bl := PackedVector3Array()
var _br := PackedFloat32Array()
var _plan := PackedVector4Array()  ## l'obstacle le plus proche de chacune (normale, distance)
## Tenu, et coincé derrière un meuble : son corps forcerait. Il cède un instant, et le meuble avec.
var _peine := Vector2.ZERO  ## l'écart (m²) et la torsion (rad²) de trop, au pire, à cette image
var _coince := 0.0  ## depuis combien de temps
var _cede := false
var _mu := PackedFloat32Array()
var _paires: Array = []
var _ecart := PackedFloat32Array()
## la queue : un point par anneau
var _q := PackedVector3Array()
var _q_de := PackedVector3Array()
var _q_long := PackedFloat32Array()
var _q_veut := PackedVector3Array()  ## la courbe que veut la posture
## l'image d'avant, pour savoir à quelle vitesse il allait
var _hier: Array = []  ## sa pose à l'image d'avant : [lieu, tour, place, cap, durée]
var _veille: Array = []  ## et à celle d'encore avant
var _repos := PackedVector3Array()
var _semelle: Dictionary[int, Vector3] = {}  ## le bout de chaque patte, dans son dernier morceau
var _t := 0.0


func _init(corps: Corps) -> void:
	for i in Corps.NOMS.size():
		_repos.append(corps.repos(i))
	for k in 2:
		for j in range(BRAS if k == 1 else 0, MORCEAUX.size()):
			var m: Array = MORCEAUX[j]
			var os: int = m[0] + 10 * k
			var mi := Vector3(1.0 - 2.0 * k, 1, 1)
			_os.append(os)
			_joint.append(m[1] + 10 * k)
			_porte.append(m[2] + (COTE if k == 1 and m[2] >= BRAS else 0))
			_im.append(1.0 / m[3])
			_ii.append(1.0 / (m[3] * m[5] * m[5]))
			_centre.append((m[4] as Vector3) * mi - _repos[os])
			var a: Vector3 = PLIS[j][0] * (PI / 180.0)
			var b: Vector3 = PLIS[j][1] * (PI / 180.0)
			_mini.append(a if k == 0 else Vector3(a.x, -b.y, -b.z))
			_maxi.append(b if k == 0 else Vector3(b.x, -a.y, -a.z))
	for a: PackedVector3Array in [lieu, vit, spin, _haut, _bas, _la, _lieu_de]:
		a.resize(N)
	for a: Array[Quaternion] in [tour, _voulu, _droit, _tour_de]:
		a.resize(N)
		a.fill(Quaternion.IDENTITY)
	for k in 2:
		for i in range(PREMIERE_PATTE if k == 1 else 0, BOULES.size()):
			var b: Array = BOULES[i]
			var m := (b[0] as int) + COTE * k
			_bm.append(m)
			_bl.append(_dans(m, (b[1] as Vector3) * Vector3(1.0 - 2.0 * k, 1, 1)))
			_br.append(b[2])
	for i in _bm.size():
		if _bm[i] in [MAIN, MAIN + COTE, PIED, PIED + COTE]:
			_semelle[_bm[i]] = _bl[i]  # la dernière boule est celle du bout
	_trop.resize(N)
	_mini_ici = _mini.duplicate()
	_maxi_ici = _maxi.duplicate()
	_plan.resize(_bm.size())
	_mu.resize(_bm.size())
	_fait_paires()
	_q.resize(ANNEAUX + 1)
	_q_de.resize(ANNEAUX + 1)
	_q_veut.resize(ANNEAUX)
	for i in ANNEAUX:
		_q_long.append((_repos[10 + i] - _repos[9 + i]).length() if i < 6 else 0.05)


## Un point du corps debout au repos, compté depuis le milieu du morceau m.
func _dans(m: int, p: Vector3) -> Vector3:
	return p - _repos[_os[m]] - _centre[m]


func _fait_paires() -> void:
	var n := BOULES.size()
	var d := n - PREMIERE_PATTE
	for i in range(PREMIERE_PATTE, _bm.size()):
		for t: Array in TRONC:
			# le coude et le genou touchent déjà le flanc : la peau s'en charge
			var bout := (i - PREMIERE_PATTE) % d
			if (bout == 0 and t[0] == POITRINE) or (bout == 3 and t[0] in [BASSIN, VENTRE]):
				continue
			_paires.append([_bm[i], _bl[i], t[0], _dans(t[0], t[1]), _br[i] + (t[2] as float)])
	for i in range(PREMIERE_PATTE, n):
		_paires.append([_bm[i], _bl[i], _bm[i + d], _bl[i + d], _br[i] * 1.9])
	_ecart.resize(_paires.size())


# ---------------------------------------------------------------- entrer, sortir


## Chaque image où il bouge tout seul : on retient sa pose, pour connaître son élan.
func note(corps: Corps, place: Vector3, cap: float, dt: float) -> void:
	_veille = _hier
	_hier = [corps.lieu.duplicate(), corps.tour.duplicate(), place, cap, dt]


## La physique prend la suite, exactement là où il est, avec la vitesse qu'il avait.
## place : en mètres d'adulte (Allure._ou).
func part(corps: Corps, place: Vector3, cap: float) -> void:
	var b := Basis(Vector3.UP, cap)
	var h := _hier
	var dt := 0.0
	if not h.is_empty():
		dt = h[4]
		if h[2] == place and h[3] == cap and h[0] == corps.lieu:  # c'est déjà la pose de cette image
			h = _veille
	var connu := dt > 0.0 and not h.is_empty()
	var avant := Basis(Vector3.UP, h[3]) if connu else b
	for j in N:
		var o := _os[j]
		var r := b * corps.tour[o]
		tour[j] = r.get_rotation_quaternion()
		lieu[j] = place + b * corps.lieu[o] + r * _centre[j]
		vit[j] = Vector3.ZERO
		spin[j] = Vector3.ZERO
		if connu:
			var r1: Basis = avant * h[1][o]
			var p1: Vector3 = h[2] + avant * h[0][o] + r1 * _centre[j]
			vit[j] = ((lieu[j] - p1) / dt).limit_length(VITE)
			spin[j] = (_angle(tour[j] * r1.get_rotation_quaternion().inverse()) / dt)
			spin[j] = spin[j].limit_length(14.0)
	_q[0] = place + b * corps.lieu[9]
	for i in ANNEAUX:
		_q[i + 1] = place + b * corps.bouts[i]
	_q_de = _q.duplicate()
	for i in _paires.size():
		var p: Array = _paires[i]
		_ecart[i] = minf(p[4], _de(p[0], p[1]).distance_to(_de(p[2], p[3])))
	for j in range(1, N):
		var r := _angle(tour[_porte[j]].inverse() * tour[j])
		_trop[j] = r - r.clamp(_mini[j], _maxi[j])
	_souple = 1.0
	_s_assouplit(0.0)
	prises.clear()
	poids = 1.0
	choc = 0.0
	redresse = 0.0
	tourne = 0.0
	aplomb = 0.0
	rappel = 0.0
	affole = 0.0
	allege = 0.0
	serre = 4.0
	glisse = 1.0
	actif = true
	_porte_a = Vector3.ZERO


## Roulé en boule, il est plié bien plus fort que quand il bouge : pris dans cette pose, il se
## déplie en un tiers de seconde, au lieu de claquer d'un coup.
func _s_assouplit(dt: float) -> void:
	if _souple <= 0.0:
		return
	_souple = maxf(_souple - dt / 0.36, 0.0)
	var k := _souple * _souple * (3.0 - 2.0 * _souple)
	for j in N:
		_mini_ici[j] = _mini[j] + _trop[j].min(Vector3.ZERO) * k
		_maxi_ici[j] = _maxi[j] + _trop[j].max(Vector3.ZERO) * k


func fini() -> void:
	actif = false
	poids = 0.0
	prises.clear()


## Un point d'un morceau, dans la pièce.
func _de(m: int, p: Vector3) -> Vector3:
	return lieu[m] + tour[m] * p


## Où est, dans la pièce, un point du corps debout au repos porté par le morceau m.
func ou(m: int, p: Vector3) -> Vector3:
	return _de(m, _dans(m, p)) * taille


## Il est tenu là (dans la pièce). p : un point du corps debout au repos ; force : à quel point
## la main serre.
func tient(m: int, p: Vector3, la: Vector3, force := 0.5) -> Dictionary:
	var prise := {m = m, p = _dans(m, p), la = la, force = force}
	prises.append(prise)
	return prise


## Tout son corps prend cet élan (m/s), et tourne sur lui-même (radians par seconde).
func pousse(elan: Vector3, tourne_de := Vector3.ZERO) -> void:
	var c := _milieu()
	for j in N:
		vit[j] = (vit[j] + elan + tourne_de.cross(lieu[j] - c)).limit_length(VITE)
		spin[j] += tourne_de


func frappe(m: int, elan: Vector3) -> void:
	vit[m] = (vit[m] + elan).limit_length(VITE)


# ---------------------------------------------------------------- mesures


func milieu() -> Vector3:
	return _milieu() * taille


func _milieu() -> Vector3:
	return (lieu[BASSIN] * 1.6 + lieu[VENTRE] * 1.4 + lieu[POITRINE] * 2.0) / 5.0


## Ce qu'il manque à son corps pour être là où les bras le veulent.
func retard() -> Vector3:
	return (_la[0] + _la[1] + _la[2] - lieu[0] - lieu[1] - lieu[2]) / 3.0


func vitesse() -> Vector3:
	return (vit[BASSIN] * 1.6 + vit[VENTRE] * 1.4 + vit[POITRINE] * 2.0) / 5.0


## 1 : le dos vers le ciel, -1 : sur le dos.
func droit() -> float:
	return ((tour[BASSIN] * Vector3.UP).y + (tour[POITRINE] * Vector3.UP).y) * 0.5


## De quel côté il regarde, une fois debout.
func cap() -> float:
	var d := lieu[POITRINE] - lieu[BASSIN]
	var plat := Vector2(d.x, d.z)
	if plat.length() < 0.08:
		var f := tour[POITRINE] * Vector3.BACK
		plat = Vector2(f.x, f.z)
	return atan2(plat.x, plat.y)


# ---------------------------------------------------------------- à chaque image


## f a été calculée : corps tient la posture que veut l'animation. La physique la reçoit comme un
## désir, avance de dt, puis rend au squelette ce qui est vraiment arrivé.
func avance(corps: Corps, place: Vector3, cap_voulu: float, dt: float) -> void:
	_t += dt
	var hier := _la[VENTRE]
	_veut(corps, place, cap_voulu)
	var va := Vector3.ZERO if prises.is_empty() else (_la[VENTRE] - hier) / dt
	_porte_a = _porte_a.lerp(va.limit_length(3.0), 1.0 - exp(-dt * 25.0))
	_s_assouplit(dt)
	if affole > 0.0:
		_court_dans_le_vide()
	var n := clampi(ceili(dt / (PAS if prises.is_empty() else PAS_TENU)), 1, 14)
	var h := minf(dt, 0.034) / n
	_cherche_les_obstacles(dt)
	_cede_ou_pas(dt)
	_peine = Vector2.ZERO
	choc = 0.0
	touches = 0
	for i in n:
		_pas(h, i == n - 1)
	_agite_la_queue(corps, cap_voulu, minf(dt, 0.034))
	_rend(corps, place, cap_voulu)


func _veut(corps: Corps, place: Vector3, cap_voulu: float) -> void:
	var b := Basis(Vector3.UP, cap_voulu)
	aisselles = (corps.lieu[17] + corps.lieu[27]) * 0.5
	for j in N:
		var o := _os[j]
		var r := corps.tour[o]
		var c := corps.lieu[o] + r * _centre[j]
		_la[j] = place + b * c
		_droit[j] = (b * r).get_rotation_quaternion()
		if j > 0:
			var p := _porte[j]
			var la := corps.lieu[_joint[j]]
			var op := _os[p]
			var rp := corps.tour[op]
			_bas[j] = (la - c) * r
			_haut[j] = (la - corps.lieu[op] - rp * _centre[p]) * rp
			_voulu[j] = _droit[p].inverse() * _droit[j]


## Ses pattes galopent toutes seules, comme quand le parquet se dérobe.
func _court_dans_le_vide() -> void:
	for k in 2:
		var x := _t * 34.0 + 2.2 * k
		var a := affole * sin(x)
		var c := COTE * k
		_plie_plus(CUISSE + c, 0.75 * a - 0.15 * affole)
		_plie_plus(JAMBE + c, 0.55 * affole * sin(x + 1.3))
		_plie_plus(BRAS + c, -0.65 * affole * sin(x + 0.7))
		_plie_plus(AVANT + c, 0.55 * affole * (sin(x - 0.5) - 0.6))


func _plie_plus(j: int, a: float) -> void:
	_voulu[j] = _voulu[j] * Quaternion(sin(a * 0.5), 0, 0, cos(a * 0.5))


func _cherche_les_obstacles(dt: float) -> void:
	for i in _bm.size():
		var m := _bm[i]
		var r := tour[m] * _bl[i]
		var p := lieu[m] + r
		var loin := MARGE + minf(vit[m].length(), VITE) * dt
		var o := _obstacle(p, _br[i] + loin)
		# un plan : normale, et distance à l'origine, rayon compris
		if o.w > 0.0:
			var n := Vector3(o.x, o.y, o.z)
			o.w = n.dot(p) + o.w - loin
		else:
			o = Vector4(0, 0, 0, -9.0)
		_plan[i] = o
		_mu[i] = Relief.accroche(p * taille) * glisse


## Relief compte en mètres de la pièce, lui en mètres d'adulte.
func _obstacle(p: Vector3, r: float) -> Vector4:
	var o := Relief.obstacle(p * taille, r * taille)
	o.w /= taille
	return o


func _cede_ou_pas(dt: float) -> void:
	var libre := true
	for pl in _plan:
		libre = libre and pl.w <= -8.0
	if libre:
		_cede = false
		_coince = 0.0
		return
	_coince = _coince + dt if _peine.x > PEINE.x or _peine.y > PEINE.y else 0.0
	if prises.is_empty():  # en tombant : à cheval sur un écran, il passe à côté
		_cede = _cede or _coince > 0.12
	else:
		_cede = (_cede or _coince > 0.05 or _peine.x > PEINE.x * 2.0 or _peine.y > PEINE.y * 2.0)
	if _cede:
		for i in _plan.size():
			if not prises.is_empty() or _plan[i].y < 0.8:
				_plan[i] = Vector4(0, 0, 0, -9.0)


func _pas(h: float, dernier: bool) -> void:
	var ih := 1.0 / h
	var demi := h * 0.5
	var chute := G * h * (1.0 - allege)
	for i in N:
		var u := vit[i]
		u.y -= chute
		_lieu_de[i] = lieu[i]
		lieu[i] += u * h
		var t := tour[i]
		_tour_de[i] = t
		var s := spin[i] * demi
		tour[i] = (Quaternion(s.x, s.y, s.z, 0.0) * t + t).normalized()
	if redresse > 0.0 or tourne > 0.0 or rappel > 0.0:
		_se_redresse(h)
	for p in prises:
		_tenu(p, h)
	_articulations(h)
	_contacts(h, dernier)
	_se_touche()
	for i in N:
		vit[i] = ((lieu[i] - _lieu_de[i]) * ih).limit_length(VITE)
		var d := tour[i] * _tour_de[i].inverse()
		var s := (2.0 if d.w >= 0.0 else -2.0) * ih
		spin[i] = Vector3(d.x * s, d.y * s, d.z * s).limit_length(TOUPIE)
	_amortit(h)


func _articulations(h: float) -> void:
	var c := h * TAU
	var k := [tonus * c, pattes * c, nuque * c]
	for i in 3:
		k[i] = k[i] * k[i] / (1.0 + k[i] * k[i])
	for j in range(1, N):
		var p := _porte[j]
		var ip := _ii[p]
		var ij := _ii[j]
		var s := 0.5 / (ip + ij)
		var qp := tour[p]
		var qj := tour[j]
		var rel := qp.inverse() * qj
		# les muscles tirent vers la posture ; la tête, vers le regard, où que soit le corps
		var force: float = k[0] if j < COU else (k[2] if j <= CRANE else k[1])
		var but := _voulu[j]
		if j == CRANE:
			but = qp.inverse() * _droit[CRANE]
		var e := but * rel.inverse()
		var se := 2.0 * force if e.w >= 0.0 else -2.0 * force
		var d := Vector3(e.x * se, e.y * se, e.z * se)
		# et l'os bute là où l'articulation s'arrête
		if rel.w < 0.0:
			rel = -rel
		var a := Vector3(rel.x, rel.y, rel.z)
		var sinus := a.length()
		if sinus > 0.01:
			var r := a * (2.0 * atan2(sinus, rel.w) / sinus)
			var b := r.clamp(_mini_ici[j], _maxi_ici[j]) - r
			if b != Vector3.ZERO:
				_peine.y = maxf(_peine.y, b.length_squared())
				var ca := cos(r.length() * 0.25)
				# à mi-chemin des deux os : c'est là que les trois axes se mesurent
				var l := sqrt(maxf(1.0 - ca * ca, 0.0)) / maxf(r.length(), 1e-5)
				d += Quaternion(r.x * l, r.y * l, r.z * l, ca) * (b * 0.5)
		d = qp * d
		var da := d * (ij * s)
		qj = (Quaternion(da.x, da.y, da.z, 0.0) * qj + qj).normalized()
		da = d * (-ip * s)
		qp = (Quaternion(da.x, da.y, da.z, 0.0) * qp + qp).normalized()
		# les deux os restent joints
		var ra := qp * _haut[j]
		var rb := qj * _bas[j]
		var v := lieu[j] + rb - lieu[p] - ra
		var l2 := v.length_squared()
		if l2 > 1e-14:
			_peine.x = maxf(_peine.x, l2)
			var mp := _im[p]
			var mj := _im[j]
			var ca := ra.cross(v)
			var cb := rb.cross(v)
			v /= mp + mj + (ip * ca.length_squared() + ij * cb.length_squared()) / l2
			lieu[p] += v * mp
			lieu[j] -= v * mj
			da = ra.cross(v) * (ip * 0.5)
			qp = (Quaternion(da.x, da.y, da.z, 0.0) * qp + qp).normalized()
			da = rb.cross(v) * (-ij * 0.5)
			qj = (Quaternion(da.x, da.y, da.z, 0.0) * qj + qj).normalized()
		tour[p] = qp
		tour[j] = qj


## Pousse un point du morceau m : tout le morceau se déplace et tourne.
func _tire(m: int, r: Vector3, v: Vector3) -> void:
	var l2 := v.length_squared()
	if l2 < 1e-14:
		return
	var c := r.cross(v)
	v /= _im[m] + _ii[m] * c.length_squared() / l2
	lieu[m] += v * _im[m]
	c = r.cross(v) * (_ii[m] * 0.5)
	var t := tour[m]
	tour[m] = (Quaternion(c.x, c.y, c.z, 0.0) * t + t).normalized()


func _tenu(p: Dictionary, h: float) -> void:
	var m: int = p.m
	var r: Vector3 = tour[m] * p.p
	# des bras, pas un étau : coincé contre un meuble, il leur résiste
	var fort: float = p.get("fort", FORCE)
	_tire(m, r, ((p.la / taille - lieu[m] - r) * (p.force as float)).limit_length(fort * h * h))


func _contacts(h: float, dernier: bool) -> void:
	for i in _bm.size():
		var m := _bm[i]
		var r := tour[m] * _bl[i]
		var p := lieu[m] + r
		var pl := _plan[i]
		var n := Vector3.UP
		var creux := _br[i] - p.y
		if pl.w > -9.0:
			var autre := pl.w - pl.x * p.x - pl.y * p.y - pl.z * p.z
			if autre > creux:
				creux = autre
				n = Vector3(pl.x, pl.y, pl.z)
		if creux <= 0.0:
			continue
		var bouge := p - _lieu_de[m] - _tour_de[m] * _bl[i]
		var vers := -bouge.dot(n)
		if vers > choc * h:
			choc = vers / h
			choc_ou = p * taille
		# s'il était déjà enfoncé, il ressort en douceur
		var pousse_de := minf(creux, maxf(vers, 0.0) + 0.0008)
		var cale := bouge + n * vers
		var l := cale.length()
		var tient_a := _mu[i] * pousse_de
		if l > 1e-7:
			cale *= minf(1.0, tient_a / l)
		_tire(m, r, n * pousse_de - cale)
		if dernier:
			touches += 1


func _se_touche() -> void:
	for i in _paires.size():
		var c: Array = _paires[i]
		var a: int = c[0]
		var b: int = c[2]
		var ra: Vector3 = tour[a] * c[1]
		var rb: Vector3 = tour[b] * c[3]
		var v := lieu[a] + ra - lieu[b] - rb
		var l := v.length()
		var manque := _ecart[i] - l
		if manque <= 0.0:
			if _ecart[i] < c[4]:  # il était replié : la place revient dès qu'il se déplie
				_ecart[i] = minf(c[4], l)
			continue
		v *= minf(manque, 0.003) / maxf(l, 1e-4)
		var part_a := _im[a] / (_im[a] + _im[b])
		_tire(a, ra, v * part_a)
		_tire(b, rb, v * (part_a - 1.0))


## Le réflexe du chat : quoi qu'il arrive, il cherche à remettre ses pattes en bas.
func _se_redresse(h: float) -> void:
	var a := redresse * h
	a = a * a / (1.0 + a * a)
	var t := tourne * h
	t = t * t / (1.0 + t * t)
	for j in 3:
		var q := tour[j]
		var e := _droit[j] * q.inverse()
		var s := 1.0 if e.w >= 0.0 else -1.0
		var d := Vector3(e.x * s * a, e.y * s * t, e.z * s * a)
		tour[j] = (Quaternion(d.x, d.y, d.z, 0.0) * q + q).normalized()
	if aplomb > 0.0:
		var c := aplomb * h
		c = c * c / (1.0 + c * c)
		_oriente(COU, 0.35 * c)
		_oriente(CRANE, c)
	if rappel > 0.0:
		var r := rappel * h
		r = r * r / (1.0 + r * r)
		var trop := Vector3.ZERO
		var fort := INF
		if not prises.is_empty():  # si un meuble le retient, on ne tire pas plus fort
			trop = retard()
			trop -= trop.limit_length(RETARD)
			fort = FORCE * h * h
		for j in 3:
			lieu[j] += ((_la[j] - lieu[j] - trop) * r).limit_length(fort)


## Un morceau revient, d'une part k, dans le sens que veut la posture.
func _oriente(j: int, k: float) -> void:
	var q := tour[j]
	var e := _droit[j] * q.inverse()
	var s := k if e.w >= 0.0 else -k
	tour[j] = (Quaternion(e.x * s, e.y * s, e.z * s, 0.0) * q + q).normalized()


## Les muscles et la peau freinent : un corps vivant ne vibre pas.
func _amortit(h: float) -> void:
	var raide := [tonus, pattes, nuque]
	for i in 3:
		raide[i] = 1.0 - exp(-h * (3.0 + 5.5 * (raide[i] as float)))
	for j in range(1, N):
		var p := _porte[j]
		var f: float = raide[0] if j < COU else (raide[2] if j <= CRANE else raide[1])
		var d := (spin[j] - spin[p]) * (f / (_ii[p] + _ii[j]))
		spin[j] -= d * _ii[j]
		spin[p] += d * _ii[p]
	var air := 1.0 - 0.25 * h
	var frein := redresse * 1.4 * h
	for j in 3:
		spin[j] *= 1.0 - minf(frein, 0.5)
	if rappel > 0.0:
		var f := minf(rappel * 1.6 * h, 0.5)
		for j in 3:
			vit[j] = vit[j].lerp(_porte_a, f)
	for p in prises:
		var m: int = p.m
		spin[m] *= 1.0 - minf(serre * h, 0.5)
	for j in N:
		vit[j] *= air


# ---------------------------------------------------------------- la queue


## Une corde de sept anneaux : elle pend, traîne, se pose, et garde un peu de sa courbe.
func _agite_la_queue(corps: Corps, cap_voulu: float, dt: float) -> void:
	var b := Basis(Vector3.UP, cap_voulu)
	var hanche := Basis(tour[BASSIN]) * (b * corps.tour[1]).transposed()
	var racine := (corps.lieu[9] - corps.lieu[1]) * corps.tour[1]
	var de := lieu[BASSIN] + tour[BASSIN] * (racine - _centre[BASSIN])
	var bute := _obstacle(_q[4], 0.24).w > 0.0
	for i in ANNEAUX:
		_q_veut[i] = (
			(corps.bouts[i] - (corps.bouts[i - 1] if i > 0 else corps.lieu[9])).normalized()
		)
	for sous in 2:
		var h := dt * 0.5
		var ici := _q[0].lerp(de, 0.5 * (sous + 1))
		var frein := exp(-h * 3.0)
		_q[0] = ici
		for i in range(1, ANNEAUX + 1):
			var p := _q[i]
			var va := ((p - _q_de[i]) * frein).limit_length(VITE * h)
			_q_de[i] = p
			p += va + Vector3(0, -G * h * h, 0)
			var veut := hanche * (b * _q_veut[i - 1])
			if i > 1:  # chaque anneau prolonge un peu celui d'avant
				var d1 := (_q[i - 1] - _q[i - 2]).normalized()
				veut = (veut + d1 * 0.9).normalized()
			var raide := lerpf(0.20, 0.035, (i - 1) / 6.0) * (0.35 + 0.22 * tonus)
			var long := _q_long[i - 1]
			p = p.lerp(_q[i - 1] + veut * long, minf(raide, 0.6))
			p = _q[i - 1] + (p - _q[i - 1]).normalized() * long
			var r: float = Corps.EPAIS[i - 1]
			if p.y < r:
				p.y = r
				_q_de[i] = _q_de[i].lerp(p, 0.35)
			if bute:
				var o := _obstacle(p, r)
				if o.w > 0.0:
					p += Vector3(o.x, o.y, o.z) * o.w
			_q[i] = p


# ---------------------------------------------------------------- rendre au squelette


static func _angle(q: Quaternion) -> Vector3:
	var s := 1.0 if q.w >= 0.0 else -1.0
	var v := Vector3(q.x, q.y, q.z) * s
	var l := v.length()
	if l < 1e-6:
		return v * 2.0
	return v * (2.0 * atan2(l, q.w * s) / l)


## Ce que la physique change à la posture, réparti sur tous ses os : ils gardent leur longueur.
func _rend(corps: Corps, place: Vector3, cap_voulu: float) -> void:
	var inv := Quaternion(Vector3.UP, -cap_voulu)
	var e: Array[Quaternion] = []
	for j in N:
		var d := inv * (tour[j] * _droit[j].inverse()) * inv.inverse()
		e.append(d if d.w >= 0.0 else -d)
	var tout := poids >= 1.0
	var t := corps.tour
	var par := [
		[1, e[0], e[0], 0.0],
		[2, e[0], e[1], 0.4],
		[3, e[0], e[1], 0.8],
		[4, e[1], e[2], 0.15],
		[5, e[1], e[2], 0.95],
		[6, e[2], e[3], 0.7],
		[7, e[3], e[4], 0.35],
		[8, e[4], e[4], 0.0],
		[25, e[4], e[4], 0.0],
		[35, e[4], e[4], 0.0],
		[16, e[2], e[2], 0.0],
		[26, e[2], e[2], 0.0],
	]
	for i in 6:
		par.append([_os[BRAS + i], e[BRAS + i], e[BRAS + i], 0.0])
		par.append([_os[BRAS + COTE + i], e[BRAS + COTE + i], e[BRAS + COTE + i], 0.0])
	for k in 2:  # les doigts suivent la main
		par.append([20 + 10 * k, e[MAIN + COTE * k], e[MAIN + COTE * k], 0.0])
		par.append([24 + 10 * k, e[PIED + COTE * k], e[PIED + COTE * k], 0.0])
	for c: Array in par:
		var q: Quaternion = c[1] if c[3] <= 0.0 else (c[1] as Quaternion).slerp(c[2], c[3])
		if not tout:
			q = Quaternion.IDENTITY.slerp(q, poids)
		t[c[0]] = Basis(q) * t[c[0]]
	# le milieu de son tronc est exactement là où la physique le met
	var la := Basis(inv)
	for k in 2:
		corps.glisse[k] *= 1.0 - poids
	corps.deroule()
	var ecart := Vector3.ZERO
	var points := [BASSIN, POITRINE] if prises.is_empty() else [prises[0].m]
	for m: int in points:
		var o := _os[m]
		ecart += la * (lieu[m] - place) - corps.lieu[o] - t[o] * _centre[m]
	ecart /= points.size()
	corps.deplace(ecart * poids)
	for k in 2:
		_pose_la_patte(corps, la, place, MAIN + COTE * k, 17 + 10 * k)
		_pose_la_patte(corps, la, place, PIED + COTE * k, 21 + 10 * k)
	var queue := PackedVector3Array()
	for i in ANNEAUX:
		var d := (la * (_q[i + 1] - _q[i])).normalized()
		queue.append(d if tout else _q_veut[i].slerp(d, poids).normalized())
	corps.queue(queue)


## Son dos se courbe un peu autrement que ses gros morceaux : ses pattes, elles, vont exactement là
## où la physique les pose, sinon elles entreraient dans le tapis.
func _pose_la_patte(corps: Corps, la: Basis, place: Vector3, bout: int, haut: int) -> void:
	var t := corps.tour
	var l := corps.lieu
	var coude := haut + 1
	var main := haut + 2
	var veut := la * (_de(bout, _bas[bout]) - place)
	var attache := la * (_de(bout - 2, _bas[bout - 2]) - place)
	if poids < 1.0:
		veut = l[main].lerp(veut, poids)
		attache = l[haut].lerp(attache, poids)
		# entre la physique et la posture où il se relève, ses pattes restent sur le tapis
		veut.y += maxf(RAS - veut.y - minf(l[main + 1].y - l[main].y, 0.0), 0.0)
	# l'omoplate vise l'épaule, et glisse un peu : chez le chat, elle ne tient que par les muscles
	if bout == MAIN or bout == MAIN + COTE:
		var a := (l[haut] - l[haut - 1]).normalized()
		var b := (attache - l[haut - 1]).normalized()
		if a.dot(b) > 0.2 and a.dot(b) < 0.999999:
			var q := Quaternion(a, b)
			t[haut - 1] = Basis(q) * t[haut - 1]
			_bouge(l, haut, q * (l[haut] - l[haut - 1]) + l[haut - 1] - l[haut])
		var de := (attache - l[haut]).limit_length(GLISSE)
		l[haut - 1] += de
		_bouge(l, haut, de)
		corps.glisse[0 if haut == 17 else 1] = corps.ou_glisse(haut - 1)
	var doigts := l[main + 1] - l[main]
	# d'abord la bonne longueur...
	var u := l[haut] - l[coude]
	var v := l[main] - l[coude]
	var axe := u.cross(v)
	var uv := u.length() * v.length()
	if axe.length() > uv * 0.05:
		var loin := (veut - l[haut]).length_squared()
		var angle := acos(clampf(u.dot(v) / uv, -1.0, 1.0))
		var c := (u.length_squared() + v.length_squared() - loin) / (2.0 * uv)
		var r := Basis(axe.normalized(), clampf(acos(clampf(c, -0.99, 0.95)) - angle, -1.0, 1.0))
		t[coude] = r * t[coude]
		l[main] = l[coude] + r * v
	# ... puis la bonne direction
	var x := (l[main] - l[haut]).normalized()
	var y := (veut - l[haut]).normalized()
	if x.dot(y) > 0.2 and x.dot(y) < 0.999999:
		var r := Basis(Quaternion(x, y))
		for i in [haut, coude]:
			t[i] = r * t[i]
		for i in [coude, main]:
			l[i] = l[haut] + r * (l[i] - l[haut])
	l[main + 1] = l[main] + doigts


## Toute une patte, de l'épaule aux doigts.
func _bouge(l: PackedVector3Array, haut: int, de: Vector3) -> void:
	for i in range(haut, haut + 4):
		l[i] += de
