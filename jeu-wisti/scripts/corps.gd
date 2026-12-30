class_name Corps
extends RefCounted
## Transforme une posture (44 nombres, 39 vecteurs) en os : dos, pattes par deux os, queue.
## Même calcul que atelier/postures.py, mais en direct : on mélange, et chaque patte reste au sol.

# nombres : angles en degrés
const B := 0  ## bassin : lève l'avant
const BY := 1  ## bassin : tourne à gauche
const BR := 2  ## bassin : penche
const SP := 3  ## dos : 4 flexions
const SY := 7  ## dos : 4 rotations à gauche
const SR := 11  ## dos : 4 torsions
const COU := 15
const COUY := 17
const TETE := 19  ## tête, dans le repère du monde : hauteur, côté, penchée
const RT := 22  ## tout le corps roule (sur le dos)
const OMO := 23  ## omoplates : 2 par côté
const OREILLE := 27
const CHAIR := 29  ## 10 formes de peau
const APPUI := 39  ## pattes au sol : avant gauche, avant droite, arrière gauche, arrière droite
const CENTRE := 43  ## 1 : la place du corps est celle de son milieu, 0 : celle du bassin
const FACONS := 44  ## ses façons à lui de se coucher : allongé, étalé, pacha (formes de peau)
const NF := 47

# vecteurs
const BP := 0  ## déplacement du bassin
const PART := 0.55  ## patte en l'air : part de la torsion prise par l'avant-bras
const COTE := 12  ## nombre de vecteurs par côté, à partir de 1
const PAUME := 1  ## point d'appui de la patte avant
const COUDE := 2
const MAIN := 3
const MAINP := 4
const DOIGT := 5
const DOIGTP := 6
const JARRET := 7
const GENOU := 8
const PIED := 9  ## point d'appui de la patte arrière
const METAP := 10
const ORTEIL := 11
const ORTEILP := 12
const QUEUE := 25
## Par côté : direction du bras, de la cuisse et du pied dans la posture. Le coude, le genou et le
## dessus du pied sont comptés par rapport à elles : quand la patte tourne, ils tournent avec elle.
const LIGNE := 33
const NV := 39

const NOMS := [
	["racine", -1],
	["bassin", 0],
	["dos1", 1],
	["dos2", 2],
	["dos3", 3],
	["dos4", 4],
	["cou1", 5],
	["cou2", 6],
	["tete", 7],
	["queue1", 1],
	["queue2", 9],
	["queue3", 10],
	["queue4", 11],
	["queue5", 12],
	["queue6", 13],
	["queue7", 14],
	["omo.L", 5],
	["epaule.L", 16],
	["avantbras.L", 17],
	["main.L", 18],
	["doigts.L", 19],
	["cuisse.L", 1],
	["jambe.L", 21],
	["meta.L", 22],
	["pied.L", 23],
	["oreille.L", 8],
	["omo.R", 5],
	["epaule.R", 26],
	["avantbras.R", 27],
	["main.R", 28],
	["doigts.R", 29],
	["cuisse.R", 1],
	["jambe.R", 31],
	["meta.R", 32],
	["pied.R", 33],
	["oreille.R", 8],
]
const MILIEU := 4  ## dos3 : le milieu du corps
const EPAIS := [0.021, 0.021, 0.020, 0.019, 0.018, 0.016, 0.013]  ## la queue posée : rayon (m)

var tour: Array[Basis] = []  ## rotation de chaque os depuis la pose de repos
var lieu := PackedVector3Array()  ## tête de chaque os
var tension := 0.0  ## patte la plus étirée : 1 = tendue à fond
var tensions := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var libres := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## 1 : la patte ne tient pas au sol
var meta := 0.09  ## longueur du pied, du jarret aux doigts
var garde := PackedFloat32Array([0.0, 0.0])  ## 1 : cette patte levée reste devant sa poitrine
var vise_haut := 0.45  ## et ne monte pas plus haut que ça par rapport à l'axe du corps (pente)
var garrot := -1.0  ## à la réception d'un saut : ses épaules ne descendent pas plus bas (m)
var assiette := Vector3.ZERO  ## correction de la place du corps
## Patte avant en l'air : la main se plie dans le plan de la patte, elle ne peut pas se tordre.
var souplesse := PackedFloat32Array([0.0, 0.0])  ## 1 : ce pli-là, 0 : la direction de la posture
var poignet := PackedFloat32Array([0.0, 0.0])  ## la main part derrière l'avant-bras (degrés)
var doigts := PackedFloat32Array([0.0, 0.0])  ## les doigts s'ouvrent devant la main (degrés)
var dessous := 0.0  ## 1 : il est sur un sol, ses doigts ne passent pas dessous
var rase := 0.0  ## il roule sur le côté : ni coude ni genou sous le sol
var pas_de_temps := 1.0 / 60.0
## de combien le sol écarte chaque coude, chaque genou, de la place que veut la posture (radians)
var ecarts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var vrille := 0.0  ## part de la rotation de la main que l'avant-bras prend pour lui
var glisse := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])  ## les omoplates coulissent (m)
## Quand il roule d'une position couchée à l'autre : les plis de chaque patte (voir articule.gd), et
## la hauteur sous laquelle ses articulations ne descendent pas. Vide : la patte vise un endroit.
var articule := [[], [], [], []]
var pas_dessous := [[], [], [], []]
## Hauteur du sol sous chaque anneau de la queue, dans le repère du corps : elle s'y pose.
var sol_queue := PackedFloat32Array([-9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0])
var bouts := PackedVector3Array()  ## bout de chaque anneau de la queue
## Sa tête à côté du reste (1 : adulte). Une patte qui va vers son visage le trouve quand même là
## où il est ; au_visage : 1 si elle est libre d'y aller.
var tete := 1.0
var au_visage := PackedFloat32Array([0.0, 0.0])

var _s: Skeleton3D
var solide: Solide = null  ## ce que sa queue ne traverse pas
var _muscles: Muscles  ## la chair suit les articulations
var _id := PackedInt32Array()
var _parent := PackedInt32Array()
var _repos: Array[Basis] = []
var _repos_inv: Array[Basis] = []
var _depart := PackedVector3Array()  ## tête de l'os au repos
var _bras := PackedVector3Array()  ## de la tête du parent à celle de l'os, au repos
var _vise_repos: Array[Basis] = []  ## repère de repos des os orientés directement
var _pli_repos: Array[Basis] = []  ## repère de repos des os pliés par deux
var _long := PackedFloat32Array()
var _axe := Vector3.RIGHT  ## charnière de la dernière patte pliée
var _devie := 0.0  ## de combien le sol vient de faire tourner cette patte autour de sa ligne
var _ligne := Vector3.DOWN  ## cette ligne
var _tourne_hier := PackedFloat32Array([INF, INF, INF, INF])  ## voir _hors_du_sol
var _tourne_la := PackedFloat32Array([INF, INF, INF, INF])
var _voulu_hier := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## où la posture le demandait
var _voulu_la := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _etire_hier := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## la patte s'étire (0 à 1)
var _etire_la := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func _init(s: Skeleton3D) -> void:
	_s = s
	for o: Array in NOMS:
		var i := s.find_bone(o[0])
		var g := s.get_bone_global_rest(i)
		_id.append(i)
		_parent.append(o[1])
		_repos.append(g.basis.orthonormalized())
		_repos_inv.append(g.basis.orthonormalized().transposed())
		_depart.append(g.origin)
		_bras.append(g.origin - _depart[o[1]] if o[1] >= 0 else Vector3.ZERO)
		tour.append(Basis.IDENTITY)
		lieu.append(g.origin)
		_vise_repos.append(Basis.IDENTITY)
		_pli_repos.append(Basis.IDENTITY)
		_long.append(0.0)
	for c: int in [16, 26]:
		_vise_repos[c + 3] = _repere(_repos[c + 3].y, Vector3(0, 0, 1)).transposed()
		_vise_repos[c + 4] = _repere(_repos[c + 4].y, Vector3.UP).transposed()
		_vise_repos[c + 7] = _repere(_repos[c + 7].y, Vector3(0, 0, -1)).transposed()
		_vise_repos[c + 8] = _repere(_repos[c + 8].y, Vector3.UP).transposed()
		_long[c + 3] = _bras[c + 4].length()
		meta = _bras[c + 8].length()
		for a: int in [c + 1, c + 5]:
			var u := _bras[a + 1]
			var w := _bras[a + 2]
			var d := (u + w).normalized()
			var h := d.cross(u - d * u.dot(d)).normalized()
			_pli_repos[a] = _charniere(u.normalized(), h).transposed()
			_pli_repos[a + 1] = _charniere(w.normalized(), h).transposed()
			_long[a] = u.length()
			_long[a + 1] = w.length()
	_muscles = Muscles.new(self, s)


## Un chaton a le cou et la queue plus courts, à côté du reste. 1 : comme un adulte.
func proportions(de_tete: float, cou: float, queue: float) -> void:
	tete = de_tete
	for i: int in [7, 8, 10, 11, 12, 13, 14, 15]:
		var p := _parent[i]
		_bras[i] = (_depart[i] - _depart[p]) * (cou if i < 9 else queue)
		_s.set_bone_pose_position(_id[i], _repos_inv[p] * _bras[i])


static func _repere(d: Vector3, p: Vector3) -> Basis:
	d = d.normalized()
	var y := (p - d * p.dot(d)).normalized()
	return Basis(d, y, d.cross(y))


static func _charniere(x: Vector3, h: Vector3) -> Basis:
	return Basis(x, h, x.cross(h))


static func leve(degres: float) -> Basis:
	return Basis(Vector3.RIGHT, -deg_to_rad(degres))


static func penche(degres: float) -> Basis:
	return Basis(Vector3.BACK, -deg_to_rad(degres))


static func tourne(degres: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(degres))


func _pose(i: int, r: Basis) -> void:
	var p := _parent[i]
	tour[i] = r
	lieu[i] = lieu[p] + tour[p] * _bras[i]


func _vise(i: int, d: Vector3, pole: Vector3) -> void:
	_pose(i, _repere(d, pole) * _vise_repos[i])


## Emporte p dans la plus petite rotation qui mène de a vers b.
static func porte(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var axe := a.cross(b)
	var sinus := axe.length()
	if sinus < 1e-5:
		return p
	return p.rotated(axe / sinus, atan2(sinus, a.dot(b)))


## Quand il roule, le coude ou le genou qui passerait sous le sol tourne autour de la patte (d)
## jusqu'à se poser dessus. Il reste du côté où il était ; pour en changer il passe par le haut, en
## prenant son temps. haut : la hauteur du milieu du cercle qu'il décrit, creux : son rayon,
## mini : la hauteur en dessous de laquelle il ne descend pas.
func _hors_du_sol(
	patte: int, haut: float, creux: float, d: Vector3, p: Vector3, mini: float
) -> Vector3:
	var monte := Vector3.UP - d * d.y
	var pente := monte.length()
	if pente < 1e-3:
		return p
	monte /= pente
	var cote := d.cross(monte)
	var voulu := atan2(p.dot(cote), p.dot(monte))
	var il_faut := (mini - haut) / (creux * pente)
	var large := acos(clampf(il_faut, -1.0, 1.0))
	var but := clampf(voulu, -large, large)
	var hier: float = _tourne_hier[patte]
	if hier != INF:
		# il suit la posture sans retard ; seul l'écart que le sol impose prend son temps
		var bord := maxf(large, absf(hier))
		hier += angle_difference(_voulu_hier[patte], voulu)
		hier = clampf(hier, -bord, bord) if il_faut > -1.0 else hier
		var reste := but - hier if il_faut > -1.0 else angle_difference(hier, but)
		reste *= 1.0 - exp(-pas_de_temps * 22.0)
		but = hier + clampf(reste, -pas_de_temps * 9.0, pas_de_temps * 9.0)
	but = wrapf(but, -PI, PI)
	_tourne_la[patte] = but
	_voulu_la[patte] = voulu
	_devie = wrapf(but - voulu, -PI, PI)
	return monte * cos(but) + cote * sin(but)


## Deux os vers une cible ; pole : le côté où pointe le genou ou le coude quand la patte suit ligne.
func _plie(a: int, but: Vector3, pole: Vector3, ligne: Vector3, patte: int) -> void:
	var o := lieu[_parent[a]] + tour[_parent[a]] * _bras[a]
	var l1 := _long[a]
	var l2 := _long[a + 1]
	var v := but - o
	var lv := v.length()
	tensions[patte] = lv / (l1 + l2)
	# presque tendue, elle s'allonge de moins en moins vite : le genou ne claque pas
	var etire := lv / (l1 + l2)
	if etire > 0.95:
		etire = 0.95 + 0.047 * (1.0 - exp((0.95 - etire) / 0.047))
	var l := maxf(etire, 0.2) * (l1 + l2)
	# repliée à fond, une patte n'a plus de direction bien à elle : elle garde celle de la posture
	# (plus tôt quand elle ne tient pas au sol : en roulant, le pied passe tout près de la hanche)
	var garde := lerpf(0.27, 0.50, libres[patte])
	var d := (v + ligne * maxf(0.0, (l1 + l2) * garde - lv)).normalized()
	if rase > 0.0 and patte < 2 and _tourne_hier[patte] != INF:
		# son coude change de côté : il étire la patte devant lui, sinon le coude ferait une pointe
		var passe := smoothstep(0.0, 0.7, cos(_tourne_hier[patte])) * smoothstep(0.0, 0.3, rase)
		passe *= libres[patte] * smoothstep(0.0, 0.2, -d.y) * smoothstep(0.5, 1.3, ecarts[patte])
		passe = move_toward(_etire_hier[patte], passe, pas_de_temps * 7.0)
		_etire_la[patte] = passe
		var loin := lerpf(l, maxf(l, (l1 + l2) * 0.965), smoothstep(0.0, 1.0, passe))
		var y := d.y * l / loin
		d = Vector3(d.x, 0, d.z).normalized() * sqrt(1.0 - y * y) + Vector3.UP * y
		l = loin
	var c := clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0)
	pole = porte(ligne, d, pole)
	var p := (pole - d * pole.dot(d)).normalized()
	var creux := l1 * sqrt(1.0 - c * c)
	_devie = 0.0
	_ligne = d
	if rase > 0.0 and creux > 0.005:
		p = _hors_du_sol(patte, o.y + d.y * l1 * c, creux, d, p, lerpf(-0.10, 0.024, rase))
	ecarts[patte] = absf(_devie)
	var pli := d * l1 * c + p * creux
	var h := d.cross(p).normalized()
	_axe = h
	_pose(a, _charniere(pli.normalized(), h) * _pli_repos[a])
	_pose(a + 1, _charniere((d * l - pli).normalized(), h) * _pli_repos[a + 1])


## Pour amener son poignet là, le coude du côté donné : la direction de l'avant-bras, et celle où
## regarde le dos de la main quand l'avant-bras ne tourne pas (vers le bras, comme à la marche).
func avant_bras(k: int, poignet: Vector3, coude: Vector3) -> PackedVector3Array:
	var c := 17 + 10 * k
	var v := poignet - lieu[c]
	var l1 := _long[c]
	var l2 := _long[c + 1]
	var l := clampf(v.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.997)
	var d := v.normalized()
	var a := (l1 * l1 + l * l - l2 * l2) / (2.0 * l)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var p := (coude - d * coude.dot(d)).normalized()
	return [(d * (l - a) - p * h).normalized(), (-p * (l - a) - d * h).normalized()]


## L'épaule, le coude et le poignet. Au sol, c'est le poignet qui porte : il ne se casse jamais vers
## l'arrière, la main prolonge l'avant-bras ou s'aplatit devant lui. La plante, elle, ne bouge pas.
func _bras_pose(k: int, c: int, v: PackedVector3Array, roule: Basis) -> Vector3:
	var g := COTE * k
	var voulue := v[g + MAIN].normalized()
	var coude := roule * v[g + COUDE]
	var ligne := roule * v[LIGNE + 3 * k]
	var main := voulue
	var pese := (1.0 - libres[k]) * (1.0 - souplesse[k]) * smoothstep(-0.25, 0.1, voulue.z)
	var paume := v[g + PAUME]
	_plie(c + 1, paume - main * _long[c + 3], coude, ligne, k)
	if _devie != 0.0 and libres[k] > 0.0:
		# le coude a tourné, sa main tournera avec lui : il la lève pour qu'elle ne racle pas le sol
		var bas := (lieu[c + 2] + tour[c + 2] * _bras[c + 3]).y
		bas += (_avec_le_coude(k) * main).y * _long[c + 3]
		var manque := maxf(0.024 - bas, 0.0) * libres[k]
		paume.y += manque * manque / (manque + 0.006)
		_plie(c + 1, paume - main * _long[c + 3], coude, ligne, k)
	if pese <= 0.0:
		return main
	var a_plat := maxf(rad_to_deg(asin(clampf(-voulue.y, -1.0, 1.0))) - 1.0, 0.0)
	var releve := 0.0
	for n in 5:
		var bras := (tour[c + 2] * _bras[c + 3]).normalized()
		var profil := voulue - _axe * voulue.dot(_axe)
		var casse := rad_to_deg(atan2(bras.cross(profil).dot(_axe), bras.dot(profil))) + 2.0
		if casse < 8.0:  # il commence à céder un peu avant : pas d'à-coup
			casse = maxf(casse + 8.0, 0.0) ** 2 / 32.0
		var plie := minf(casse * pese, a_plat)
		if absf(plie - releve) < 0.05:
			break
		releve = plie
		main = voulue.rotated(_axe, -deg_to_rad(releve))
		_plie(c + 1, paume - main * _long[c + 3], coude, ligne, k)
	return main


## f, v : la posture ; paumes et pieds déjà ramenés dans le repère du corps.
func calcule(f: PackedFloat32Array, v: PackedVector3Array) -> void:
	for i in 4:
		_tourne_hier[i] = _tourne_la[i] if rase > 0.0 else INF
		_tourne_la[i] = INF
		_voulu_hier[i] = _voulu_la[i]
		_etire_hier[i] = _etire_la[i]
		_etire_la[i] = 0.0
	var roule := penche(f[RT])
	tour[0] = Basis.IDENTITY
	lieu[0] = Vector3.ZERO
	var r := roule * tourne(f[BY]) * penche(f[BR]) * leve(f[B])
	tour[1] = r
	lieu[1] = _depart[1] + v[BP]
	for i in 4:
		r = r * tourne(f[SY + i]) * penche(f[SR + i]) * leve(f[SP + i])
		_pose(2 + i, r)
	# en virage ou en l'air, c'est le milieu du corps qui suit la trajectoire, pas le bassin
	assiette = (_depart[MILIEU] + v[BP] - lieu[MILIEU]) * f[CENTRE]
	if f[CENTRE] > 0.0:
		for i in range(1, 6):
			lieu[i] += assiette
	if garrot > -1.0:  # il encaisse le choc sans que sa poitrine rentre dans le sol
		var creux := maxf(garrot - (lieu[5] + r * (_bras[16] + _bras[17])).y, 0.0)
		for i in range(1, 6):
			lieu[i].y += creux * creux / (creux + 0.015)
	var n := r
	for i in 2:
		n = n * tourne(f[COUY + i]) * leve(f[COU + i])
		_pose(6 + i, n)
	_pose(8, roule * tourne(f[TETE + 1]) * leve(f[TETE]) * penche(f[TETE + 2]))
	# chaque anneau de la queue tourne juste ce qu'il faut depuis le précédent
	var avant := tour[1]
	bouts.resize(7)
	var bas := lieu[1] + tour[1] * _bras[9]
	for i in 7:
		var d := avant * _repos[9 + i].y
		var long := _bras[10 + i].length() if i < 6 else 0.05
		var but := _pose_au_sol(v[QUEUE + i].normalized(), bas, long, sol_queue[i] + EPAIS[i])
		if solide:
			but = solide.anneau(but, bas, long, EPAIS[i])
		bas += but * long
		bouts[i] = bas
		var axe := d.cross(but)
		var sinus := axe.length()
		if sinus > 1e-5:
			avant = Basis(axe / sinus, atan2(sinus, d.dot(but))) * avant
		_pose(9 + i, avant)
	for k in 2:
		var c := 16 + 10 * k
		var g := COTE * k
		var s := 1.0 - 2.0 * k
		_pose(c, r * penche(s * f[OMO + 1 + 2 * k]) * leve(f[OMO + 2 * k]))
		lieu[c] += r * glisse[k]
		if articule[k].size() == 4:
			_tourne_patte(k)
		else:
			if tete != 1.0 and au_visage[k] > 0.0:
				v[g + PAUME] = _vers_le_visage(v[g + PAUME], au_visage[k])
			if garde[k] > 0.0:
				v[g + PAUME] = v[g + PAUME].lerp(
					lieu[c + 1] + _devant(v[g + PAUME] - lieu[c + 1], r), garde[k]
				)
			var main := _bras_pose(k, c, v, roule)
			_bout(k, c, main, porte(v[g + MAIN].normalized(), main, v[g + MAINP]), v)
		if articule[2 + k].size() == 4:
			_tourne_patte(2 + k)
		else:
			_plie(c + 5, v[g + JARRET], roule * v[g + GENOU], roule * v[LIGNE + 3 * k + 1], 2 + k)
			var pied := v[g + PIED] - lieu[c + 6] - tour[c + 6] * _bras[c + 7]
			_vise(c + 7, pied, porte(v[LIGNE + 3 * k + 2], pied, v[g + METAP]))
			_vise(c + 8, v[g + ORTEIL], v[g + ORTEILP])
		_pose(c + 9, tour[8] * leve(f[OREILLE]) * tourne(-s * f[OREILLE + 1]))
	tension = maxf(maxf(tensions[0], tensions[1]), maxf(tensions[2], tensions[3]))


## Les gestes sont réglés sur une tête d'adulte : le même endroit, sur la sienne.
func _vers_le_visage(p: Vector3, force: float) -> Vector3:
	var cou := lieu[6] + tour[6] * (_depart[7] - _depart[6])
	var adulte := cou + tour[7] * (_depart[8] - _depart[7])
	var d := p - adulte
	force *= 1.0 - smoothstep(0.15, 0.26, d.length())
	d = tour[8].transposed() * d * Vector3(tete, tete, lerpf(1.0, tete, 0.72))
	var la := lieu[8] + tour[8] * d
	la.y = maxf(la.y, minf(p.y, 0.05))
	return p.lerp(la, force)


## Les quatre os d'une patte (avant gauche, avant droite, arrière gauche, arrière droite).
static func _premier(patte: int) -> int:
	return (17 if patte < 2 else 21) + 10 * (patte % 2)


## De combien chaque articulation d'une patte est pliée, à partir de l'os qui la porte.
func articulations(patte: int) -> Array:
	var c := _premier(patte)
	var l := []
	var t := tour[_parent[c]]
	for i in 4:
		l.append((t.transposed() * tour[c + i]).get_rotation_quaternion())
		t = tour[c + i]
	return l


## La hauteur du genou, du jarret, du pied et du bout des orteils (coude, poignet, main, doigts).
func hauteurs(patte: int) -> Array:
	var c := _premier(patte)
	return [lieu[c + 1].y, lieu[c + 2].y, lieu[c + 3].y, (lieu[c + 3] + _orteils(c)).y]


func _orteils(c: int) -> Vector3:
	return tour[c + 3] * _repos[c + 3].y * 0.035


## La patte suit ses articulations ; ce qui passerait sous le sol se relève, sans changer de côté.
func _tourne_patte(patte: int) -> void:
	var c := _premier(patte)
	var t := tour[_parent[c]]
	for i in 4:
		t = t * Basis(articule[patte][i] as Quaternion)
		_pose(c + i, t)
	# la cuisse du dessous se rabat contre lui, elle ne le soulève pas
	_releve(c, 1, pas_dessous[patte][0], c + 3)
	_releve(c, 2, pas_dessous[patte][1], c + 3)
	_releve(c + 2, 1, pas_dessous[patte][2], c + 3)
	_releve(c + 3, 0, pas_dessous[patte][3], c + 3)
	tensions[patte] = 0.5
	ecarts[patte] = 0.0


## Tourne les os de a jusqu'au dernier pour que l'articulation suivante ne descende pas sous mini.
func _releve(a: int, loin: int, mini: float, dernier: int) -> void:
	var u := (lieu[a + loin] - lieu[a]) if loin > 0 else _orteils(a - 3)
	var creux := mini - lieu[a].y - u.y
	if creux <= 0.0:
		return
	var l := u.length()
	var plat := Vector3(u.x, 0, u.z)
	# elle pendait tout droit : elle part vers l'avant de son corps
	var devant := tour[_parent[a]].z
	plat += Vector3(devant.x, 0, devant.z) * maxf(0.5 - plat.length() / l, 0.0) * l
	if plat.length() < 1e-4:
		return
	var y := clampf((u.y + creux * creux / (creux + 0.004)) / l, -1.0, 1.0)
	var vers := plat.normalized() * sqrt(1.0 - y * y) + Vector3.UP * y
	var r := Basis(Quaternion(u / l, vers))
	for i in range(a, dernier + 1):
		_pose(i, r * tour[i])


## Une patte levée ne part pas vers la queue et ne rentre pas dans l'épaule : elle pend devant lui.
func _devant(d: Vector3, buste: Basis) -> Vector3:
	d -= buste.z * minf(d.dot(buste.z) - 0.010, 0.0)
	d -= buste.y * maxf(d.dot(buste.y) - vise_haut * absf(d.dot(buste.z)), 0.0)
	var manque := 0.125 - d.length()
	return d + (buste.z * 0.5 - buste.y).normalized() * maxf(manque, 0.0)


## La queue ne traverse jamais le sol : l'anneau qui passerait dessous se couche dessus.
static func _pose_au_sol(d: Vector3, de: Vector3, long: float, sol: float) -> Vector3:
	var manque := sol - de.y - d.y * long
	if manque <= -0.004:
		return d
	# un peu avant de toucher, elle commence déjà à s'arrondir
	var y := clampf(
		d.y + (manque + 0.004) ** 2 / (0.016 * long) if manque < 0.004 else d.y + manque / long,
		-0.97,
		0.97
	)
	var plat := Vector2(d.x, d.z)
	plat = Vector2(0, -1) if plat.length() < 0.05 else plat.normalized()
	plat *= sqrt(1.0 - y * y)
	return Vector3(plat.x, y, plat.y)


## De combien la main est tournée autour de l'avant-bras (radians), sans compter le pli du poignet.
static func _torsion(bras: Basis, main: Basis, axe: Vector3) -> float:
	var q := (bras.transposed() * main).get_rotation_quaternion()
	return wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axe), q.w), -PI, PI)


## Le sol a fait tourner le coude : sa main tourne d'autant. Une patte qui se pose reprend peu à peu
## sa place, sauf en plein demi-tour : elle ne sauterait pas d'un côté à l'autre.
func _avec_le_coude(k: int) -> Basis:
	return Basis(_ligne, _devie * lerpf(libres[k], 1.0, smoothstep(1.2, 2.8, absf(_devie))))


## La main et les doigts, au bout de l'avant-bras qui vient d'être placé.
func _bout(k: int, c: int, main: Vector3, dessus: Vector3, v: PackedVector3Array) -> void:
	var g := COTE * k
	var doigt := v[g + DOIGT].normalized()
	var dessus_doigt := v[g + DOIGTP]
	if _devie != 0.0 and libres[k] > 0.0:  # le coude a tourné, sa main tourne avec lui
		var suit := _avec_le_coude(k)
		main = suit * main
		dessus = suit * dessus
		doigt = suit * doigt
		dessus_doigt = suit * dessus_doigt
	var bras := (tour[c + 2] * _bras[c + 3]).normalized()
	var w := souplesse[k]
	if w > 0.0:
		var m := bras.rotated(_axe, deg_to_rad(poignet[k]))
		var d := m.rotated(_axe, -deg_to_rad(doigts[k]))
		var q := _repere(main, dessus).get_rotation_quaternion()
		var qd := _repere(doigt, dessus_doigt).get_rotation_quaternion()
		# les doigts se replient par rapport à la main : pas de demi-tour par l'autre côté
		var qm := _repere(m, m.cross(_axe)).get_rotation_quaternion()
		var plie := qm.inverse() * _repere(d, d.cross(_axe)).get_rotation_quaternion()
		var reste := q.inverse() * qd
		q = q.slerp(qm, w)
		qd = q * reste.slerp(plie, w)
		main = q * Vector3.RIGHT
		dessus = q * Vector3.UP
		doigt = qd * Vector3.RIGHT
		dessus_doigt = qd * Vector3.UP
	if vrille > 0.0:
		# comme chez un vrai chat, c'est l'avant-bras qui tourne sur lui-même, pas le poignet
		var a := main.cross(_axe)
		a = (a - main * a.dot(main)).normalized()
		var b := (dessus - main * dessus.dot(main)).normalized()
		var angle := atan2(a.cross(b).dot(main), a.dot(b))
		# au-delà de ce qu'un avant-bras peut tourner, il revient peu à peu : jamais de volte-face
		if absf(angle) > 0.9:
			angle = signf(angle) * 0.9 * (PI - absf(angle)) / (PI - 0.9)
		tour[c + 2] = Basis(bras, angle * vrille) * tour[c + 2]
	_vise(c + 3, main, dessus)
	if libres[k] > 0.0:
		# patte en l'air : l'avant-bras prend sa part, le poignet ne fait que plier
		var tors := _torsion(tour[c + 2], tour[c + 3], _bras[c + 3].normalized())
		if absf(tors) > 1.6:
			tors = signf(tors) * 1.6 * (PI - absf(tors)) / (PI - 1.6)
		tour[c + 2] = Basis(bras, tors * PART * libres[k] * (1.0 - w)) * tour[c + 2]
	if dessous > 0.0:
		var haut := lieu[c + 3].y + (tour[c + 3] * _bras[c + 4]).y
		var tourne_doigt := _au_dessus(haut, doigt, dessus_doigt) * dessous
		if tourne_doigt > 0.0:
			var axe := doigt.cross(dessus_doigt).normalized()
			doigt = doigt.rotated(axe, tourne_doigt)
			dessus_doigt = dessus_doigt.rotated(axe, tourne_doigt)
	_vise(c + 4, doigt, dessus_doigt)


## De combien relever les doigts pour qu'ils frôlent le sol au lieu d'y entrer (radians). haut : la
## hauteur de leur base ; l'épaisseur de la patte selon leur pente est relevée sur le modèle.
static func _au_dessus(haut: float, doigt: Vector3, dessus: Vector3) -> float:
	var avant := Vector3(dessus.x, 0, dessus.z)
	if doigt.y >= 0.0 or avant.length() < 0.15:
		return 0.0
	var vers := doigt.dot(avant.normalized())
	var mini := 0.638 - acos(clampf((0.0306 - haut) / 0.0299, -1.0, 1.0))
	# repliés sous la main, ou la main debout : rien à relever
	var part := smoothstep(0.15, 0.40, avant.length()) * smoothstep(-0.95, 0.35, vers)
	part *= lerpf(smoothstep(0.0, 0.3, -doigt.y), 1.0, smoothstep(-0.1, 0.35, vers))
	return maxf(mini - atan2(doigt.y, vers), 0.0) * part


## Pour une posture de poses.gd : la ligne de chaque patte, et le côté du coude, du genou, du pied.
func complete(f: PackedFloat32Array, v: PackedVector3Array) -> void:
	calcule(f, v)
	var droit := penche(f[RT]).transposed()
	for k in 2:
		var c := 16 + 10 * k
		var g := COTE * k
		var l := [
			[droit * (lieu[c + 3] - lieu[c + 1]), g + COUDE],
			[droit * (lieu[c + 7] - lieu[c + 5]), g + GENOU],
			[v[g + PIED] - lieu[c + 7], g + METAP],
		]
		for i in 3:
			var r := _repere(l[i][0], v[l[i][1]])
			v[LIGNE + 3 * k + i] = r.x
			v[l[i][1]] = r.y


## La physique a changé l'angle des os : chacun repart du bout de celui qui le porte.
func deroule() -> void:
	for i in range(2, NOMS.size()):
		var p := _parent[i]
		lieu[i] = lieu[p] + tour[p] * _bras[i]
	for k in 2:
		var c := 16 + 10 * k
		var g := tour[5] * glisse[k]
		for i in range(c, c + 5):
			lieu[i] += g


## De combien cette omoplate a coulissé, là où elle est.
func ou_glisse(o: int) -> Vector3:
	var p := _parent[o]
	return tour[p].transposed() * (lieu[o] - lieu[p]) - _bras[o]


func deplace(d: Vector3) -> void:
	for i in range(1, NOMS.size()):
		lieu[i] += d


## La direction de chaque anneau de la queue, dans le repère du corps.
func queue(sens: PackedVector3Array) -> void:
	var avant := tour[1]
	var bas := lieu[9]
	for i in 7:
		var de := avant * _repos[9 + i].y
		var axe := de.cross(sens[i])
		var sinus := axe.length()
		if sinus > 1e-5:
			avant = Basis(axe / sinus, atan2(sinus, de.dot(sens[i]))) * avant
		_pose(9 + i, avant)
		bas += sens[i] * (_bras[10 + i].length() if i < 6 else 0.05)
		bouts[i] = bas


## Où est l'articulation i, debout au repos.
func repos(i: int) -> Vector3:
	return _depart[i]


## Donne la pose au squelette.
func applique() -> void:
	for i in range(1, NOMS.size()):
		var p := _parent[i]
		var local := (_repos_inv[p] * tour[p].transposed()) * (tour[i] * _repos[i])
		_s.set_bone_pose_rotation(_id[i], local.get_rotation_quaternion())
	_s.set_bone_pose_position(_id[1], _repos_inv[0] * (lieu[1] - _depart[0]))
	for k in 2:
		var o := 16 + 10 * k
		_s.set_bone_pose_position(_id[o], _repos_inv[_parent[o]] * (_bras[o] + glisse[k]))
	_muscles.applique()
