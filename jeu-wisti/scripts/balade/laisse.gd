class_name Laisse
extends MeshInstance3D
## La laisse : une vraie corde, qui pend, se tend quand on tire,
## et glisse sur son corps sans y entrer.

const N := 48
const SERRES := 24  ## près de lui, un point tous les trois centimètres
const PAS := 0.03
const LONGUE := 3.2  ## toute déroulée (m)
const RAYON := 0.0036
const MARGE := 0.0075  ## son rayon, et l'épaisseur du poil couché dessous
const TRONC := [0, 1, 2, 3, 4, 5, 9, 10]  ## son dos et son ventre seulement
const DOS := 12  ## les premières formes : son dos et son ventre
const PRES := 0.05  ## d'ici une image, un point plus loin que ça ne peut pas le toucher
const SOL := RAYON * 1.4  ## couchée par terre
const COTES := 6
const ANNEAUX := 141

var tension := 0.0  ## 1 : tendue à fond

var _p := PackedVector3Array()
var _avant := PackedVector3Array()
var _vu := PackedVector3Array()  ## ce qu'on dessine
var _repos := PackedFloat32Array()  ## longueur de chaque bout
var _long := 1.6
var _reste := 0.0
var _place := Transform3D()  ## où il était, et où était la main, à l'image d'avant
var _main := Vector3.ZERO
var _dessous := false  ## il est couché dessus : elle sort de sous lui, au ras du sol
var _sous := false  ## elle est passée sous son ventre
var _coincee := 0.0  ## depuis quand (s)
var _touche := 0  ## le dernier point posé sur lui
var _fil := PackedVector3Array()
var _cuir := ShaderMaterial.new()
# son corps, en formes rondes (Enveloppe) : où elles sont à cette image
var _os := PackedInt32Array()
var _ecarts := PackedVector3Array()
var _echine: Array[Array] = []  ## pour chaque point du dos : [os, poids, point vu de l'os]…
var _a := PackedVector3Array()
var _ab := PackedVector3Array()
var _inv := PackedFloat32Array()
var _boules := PackedVector3Array()  ## une boule autour de chaque forme : (milieu)
var _larges := PackedFloat32Array()  ## … et son rayon, au carré
var _rayons := PackedVector2Array()  ## d'un bout à l'autre de chaque forme
var _pentes := PackedFloat32Array()  ## une forme qui s'élargit se rapproche plus vite
var _boite := AABB()  ## tout son corps
var _voisins: Array[PackedInt32Array] = []  ## les formes proches de chaque point
var _rien := PackedInt32Array()
var _pres := PackedInt32Array()  ## les points qui en ont
# Un point loin du poil ne touche rien tant qu'il n'a pas parcouru cette distance :
var _vu_en := PackedVector3Array()  ## où il était
var _jeu := PackedFloat32Array()  ## cette distance, au carré (-1 : à regarder)
var _libre := 0.0  ## la distance trouvée par le dernier _hors
# la corde ne va pas plus loin que ça de la main et de l'anneau
var _a_main := PackedFloat64Array()
var _a_anneau := PackedFloat64Array()


func _init() -> void:
	_cuir.shader = load("res://shaders/dehors/harnais.gdshader")
	_cuir.set_shader_parameter("murs", Robe.plie(load("res://decor/quartier/autour.hdr")))
	_cuir.set_shader_parameter("corde", true)
	_fil.resize(N + 2)
	_repos.resize(N - 1)
	_voisins.resize(N)
	_vu_en.resize(N)
	_jeu.resize(N)
	_a_main.resize(N)
	_a_anneau.resize(N)
	mesh = _tube()
	material_override = _cuir
	custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 8, 80))


## Un tube tout droit : x va d'un bout à l'autre, y et z font le tour. L'ombreur le courbe.
func _tube() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	for a in ANNEAUX + 1:
		var bout := float(a) * (N - 1) / ANNEAUX
		var ou := minf(bout, SERRES) * PAS + maxf(bout - SERRES, 0.0) * 0.055
		for c in COTES + 1:
			var t := TAU * c / COTES
			p.append(Vector3(float(a) / ANNEAUX, cos(t), sin(t)))
			uv.append(Vector2(ou, float(c) / COTES))
			if a < ANNEAUX and c < COTES:
				var b := a * (COTES + 1) + c
				var d := b + COTES + 1
				i.append_array([b, b + 1, d, b + 1, d + 1, d])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_NORMAL] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	var zero := PackedVector2Array()
	zero.resize(p.size())
	t[Mesh.ARRAY_TEX_UV2] = zero
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


func _tends(anneau: Vector3, main: Vector3, place: Transform3D) -> void:
	_place = place
	_long = anneau.distance_to(main) * 1.006 + 0.012
	_mesure()
	_p.resize(N)
	var l := 0.0
	for k in N:
		var u := l / _long
		_p[k] = anneau.lerp(main, u) + Vector3(0, 0.7 * u * (1.0 - u), 0)  # elle retombera sur son dos
		if k < N - 1:
			l += _repos[k]
	_avant = _p.duplicate()
	_vu = _p.duplicate()
	_main = main


## Partage la longueur : serrée près de lui, plus lâche ensuite.
func _mesure() -> void:
	var pas := minf(PAS, _long / (N - 1))
	var loin := (_long - pas * SERRES) / (N - 1 - SERRES)
	for k in N - 1:
		_repos[k] = pas if k < SERRES else loin
	var l := 0.0
	for k in range(N - 2, 0, -1):
		l += _repos[k]
		_a_main[k] = l
	l = 0.0
	for k in range(1, N - 1):
		l += _repos[k - 1]
		_a_anneau[k] = l


func vit(delta: float, anneau: Vector3, poignet: Vector3, chat: Chat) -> void:
	# quand le doigt se pose ailleurs, la main y va, elle n'y saute pas
	var main := _main.lerp(poignet, 1.0 - exp(-delta * 6.0))
	if _p.is_empty() or _p[0].distance_to(anneau) > 1.0:
		main = poignet
		_tends(anneau, main, chat.global_transform)
	_corps(chat)
	_dessous = anneau.y < 0.07
	_accompagne(chat.global_transform, main)
	# elle s'enroule dans la main : jamais un tas de corde par terre ;
	# passée autour de lui, il en faut un peu plus : jusqu'au dernier point posé sur lui, puis droit
	var loin := anneau.distance_to(main)
	var veut := loin
	if _touche > 0:
		veut = _p[_touche].distance_to(anneau) * 1.03 + _p[_touche].distance_to(main)
	_long = lerpf(_long, clampf(veut * 1.006 + 0.012, 0.4, LONGUE), 1.0 - exp(-delta * 6.0))
	_mesure()
	tension = clampf(loin / LONGUE, 0.0, 1.0)
	_proches()
	_reste = minf(_reste + delta, 0.05)
	while _reste >= 1.0 / 120.0:
		_reste -= 1.0 / 120.0
		_pas(1.0 / 120.0, anneau, main)
	_p[0] = anneau
	_p[N - 1] = main
	_proches()
	_touche = 0
	for tour in 2:
		for k in _pres:
			_ecarte(k)
	_degage(delta)
	_apaise(delta)
	_dessine()


## Posée sur lui, elle avance et tourne avec lui ; au bout, elle suit la main.
## Entre les deux, un peu des deux.
func _accompagne(place: Transform3D, main: Vector3) -> void:
	var bouge := place * _place.affine_inverse()
	var dm := main - _main
	_place = place
	_main = main
	var pose := maxi(_touche, 1)
	for k in N:
		var w := clampf(1.0 - float(k - pose) / (N - 1 - pose), 0.0, 1.0)
		var d := (bouge * _p[k] - _p[k]) * w + dm * (1.0 - w)
		_p[k] += d
		_avant[k] += d
		_vu[k] += (bouge * _vu[k] - _vu[k]) * w + dm * (1.0 - w)


## Quand il s'est roulé, elle peut rester prise sous son ventre :
## d'un geste, on la repasse par-dessus.
func _degage(delta: float) -> void:
	_coincee = _coincee + delta if _sous and not _dessous else 0.0
	_sous = false
	if _coincee < 0.12:
		return
	_coincee = 0.0
	var fin := mini(_touche + 5, N - 1)
	var l := 0.0
	var tout := 0.0
	for k in fin:
		tout += _repos[k]
	for k in range(1, fin):
		l += _repos[k - 1]
		var u := l / tout
		_p[k] = _p[0].lerp(_p[fin], u) + Vector3(0, 0.8 * u * (1.0 - u), 0)
		_avant[k] = _p[k]


## Ce qu'on voit suit le calcul sans ses petits tremblements, et reste posé sur son poil.
func _apaise(delta: float) -> void:
	var calcul := _p
	var avant := _avant
	var touche := _touche
	var sous := _sous
	var k0 := 1.0 - exp(-delta * 13.0)
	for k in range(1, N - 1):
		_vu[k] = _vu[k].lerp(calcul[k], k0)
	_vu[0] = calcul[0]
	_vu[N - 1] = calcul[N - 1]
	_p = _vu
	_proches()
	for tour in 3:
		for k in _pres:
			_ecarte_milieu(k)
		for k in _pres:
			_ecarte(k)
	_vu = _p
	_p = calcul
	_avant = avant
	_touche = touche
	_sous = sous


## Où est chaque forme de son corps.
func _corps(chat: Chat) -> void:
	var s := chat.squelette
	if _os.is_empty():
		for q: Array in Enveloppe.NOEUDS:
			var os := s.find_bone(q[0])
			_os.append(os)
			_ecarts.append(s.get_bone_global_rest(os).affine_inverse() * q[1])
		for q: Array in Enveloppe.ECHINE:
			var l: Array = []
			for i in q[1].size():
				var os := s.find_bone(q[1][i])
				l.append([os, q[2][i], s.get_bone_global_rest(os).affine_inverse()])
			_echine.append(l)
		_a.resize(Enveloppe.LIENS.size())
		_ab.resize(_a.size())
		_inv.resize(_a.size())
		_boules.resize(_a.size())
		_larges.resize(_a.size())
		_rayons = PackedVector2Array(Enveloppe.RAYONS)
		_pentes.resize(_a.size())
	var c := PackedVector3Array()
	var monde := s.global_transform
	for i in _os.size():
		c.append(monde * (s.get_bone_global_pose(_os[i]) * _ecarts[i]))
	var formes := PackedFloat32Array()
	for k in Enveloppe.ECHINE[0][3].size():
		formes.append(chat._maille.get_blend_shape_value(k))
	for i in _echine.size():
		var q: Array = Enveloppe.ECHINE[i]
		var p: Vector3 = q[0]
		for k in formes.size():
			p += q[3][k] * formes[k]
		var ou := Vector3.ZERO
		for l: Array in _echine[i]:
			ou += (s.get_bone_global_pose(l[0]) * (l[2] * p)) * float(l[1])
		c.append(monde * ou)
	for i in _a.size():
		var l := Enveloppe.LIENS[i]
		_a[i] = c[l.x]
		_ab[i] = c[l.y] - c[l.x]
		_inv[i] = 1.0 / maxf(_ab[i].length_squared(), 1e-6)
		var r := _rayons[i]
		var long := _ab[i].length()
		var gros := maxf(r.x, r.y) + PRES
		_pentes[i] = 1.0 / (1.0 + absf(r.y - r.x) / maxf(long, 1e-3))
		_boules[i] = _a[i] + _ab[i] * 0.5
		_larges[i] = (0.5 * long + gros) * (0.5 * long + gros)
		var boite := AABB(_a[i], Vector3.ZERO).expand(c[l.y]).grow(gros)
		_boite = boite if i == 0 else _boite.merge(boite)


## Les formes de son corps près de chaque point : ensuite, on ne regarde qu'elles.
func _proches() -> void:
	_pres.clear()
	_jeu.fill(-1.0)
	for k in range(1, N - 1):
		var p := _p[k]
		if not _boite.has_point(p):
			_voisins[k] = _rien
			continue
		var l := PackedInt32Array()
		for i in _larges.size():
			if p.distance_squared_to(_boules[i]) > _larges[i]:
				continue
			var v := p - _a[i]
			var t := clampf(v.dot(_ab[i]) * _inv[i], 0.0, 1.0)
			var r := _rayons[i]
			var large := lerpf(r.x, r.y, t) + PRES
			if (v - _ab[i] * t).length_squared() < large * large:
				l.append(i)
		_voisins[k] = l
		if not l.is_empty():
			_pres.append(k)


## Un point entré dans son corps en ressort par le plus court.
func _hors(k: int, p: Vector3) -> Vector3:
	var libre := 1.0
	for i in _voisins[k]:
		var ab := _ab[i]
		var v := p - _a[i]
		var t := clampf(v.dot(ab) * _inv[i], 0.0, 1.0)
		v -= ab * t
		var rayons := _rayons[i]
		var r := lerpf(rayons.x, rayons.y, t) + MARGE
		var loin := v.length_squared()
		if loin >= r * r:
			libre = minf(libre, (sqrt(loin) - r) * _pentes[i])
			continue
		libre = -1.0
		var axe := p - v
		if _dessous and k < 10:
			var h := v.y
			v = Vector3(v.x, 0, v.z) if absf(v.x) + absf(v.z) > 1e-3 else Vector3(1, 0, 0)
			p = axe + v.normalized() * sqrt(maxf(r * r - h * h, 0.0)) + Vector3(0, h, 0)
			continue
		_sous = _sous or (i in TRONC and v.y < -0.6 * r)
		if i < DOS and v.y < 0.8 * r:  # tenue en main, elle remonte sur son dos, jamais dessous
			v.y += (0.002 if v.y > 0.0 else 0.012) * r
		p = axe + v * (r / maxf(v.length(), 1e-4))
	p.y = maxf(p.y, SOL)
	_libre = libre - 1e-5
	return p


func _ecarte(k: int) -> void:
	var ici := _p[k]
	if ici.y >= SOL and ici.distance_squared_to(_vu_en[k]) < _jeu[k]:
		return
	var p := _hors(k, ici)
	if p != ici:
		_p[k] = p
		_avant[k] = p  # le poil la freine
		_touche = maxi(_touche, k)
	_vu_en[k] = p
	_jeu[k] = _libre * _libre if _libre > 0.0 else -1.0


## Entre deux points, elle ne coupe pas à travers non plus.
func _ecarte_milieu(k: int) -> void:
	var m := (_p[k] + _p[k + 1]) * 0.5
	var d := _hors(k, m) - m
	if d != Vector3.ZERO and k + 1 < N - 1:
		_p[k] += d
		_p[k + 1] += d


func _pas(dt: float, anneau: Vector3, main: Vector3) -> void:
	var chute := Vector3(0, -7.0 * dt * dt, 0)
	for k in range(1, N - 1):
		# posée sur lui, elle n'a pas d'élan ; dans l'air, elle balance un peu
		var ici := _p[k]
		var v := (ici - _avant[k]) * clampf((k - _touche - 2) * 0.12, 0.0, 0.92)
		_avant[k] = ici
		v = ici + v + chute
		v.y = maxf(v.y, SOL)
		_p[k] = v
	# tenue en main, elle est toujours un peu tendue : chaque point va vers le milieu de ses voisins
	var avant := _p[0]
	var point := _p[1]
	for k in range(1, N - 1):
		var a := _repos[k - 1]
		var b := _repos[k]
		var apres := _p[k + 1]
		avant = point.lerp((avant * b + apres * a) / (a + b), 0.3)
		_p[k] = avant
		point = apres
	_p[0] = anneau
	_p[N - 1] = main
	for tour in 5:
		if tour % 2 == 0:  # dans un sens, puis dans l'autre
			_tire_vers_la_main()
			_retient(anneau, main)
		else:
			_tire_vers_lui()
		for k in _pres:
			_ecarte(k)


## Chaque bout retrouve sa longueur : une corde tire, mais ne pousse presque pas.
func _tire_vers_la_main() -> void:
	var a := _p[0]
	for k in N - 1:
		var b := _p[k + 1]
		var d := b - a
		var e := d.length()
		if e >= 1e-5:
			var r := _repos[k]
			var pousse := d * ((0.5 if e > r else 0.04) * (e - r) / e)
			if k == 0:
				b -= pousse * 2.0
			elif k == N - 2:
				a += pousse * 2.0
			else:
				a += pousse
				b -= pousse
		_p[k] = a
		a = b


func _tire_vers_lui() -> void:
	var b := _p[N - 1]
	for k in range(N - 2, -1, -1):
		var a := _p[k]
		var d := b - a
		var e := d.length()
		if e >= 1e-5:
			var r := _repos[k]
			var pousse := d * ((0.5 if e > r else 0.04) * (e - r) / e)
			if k == 0:
				b -= pousse * 2.0
			elif k == N - 2:
				a += pousse * 2.0
			else:
				a += pousse
				b -= pousse
		_p[k + 1] = b
		b = a


## Aucun point n'est plus loin de la main, ni de l'attache, que la corde ne le permet.
func _retient(anneau: Vector3, main: Vector3) -> void:
	for k in range(1, N - 1):
		var p := _p[k]
		var l := _a_main[k]
		if p.distance_squared_to(main) > l * l:
			p = main + (p - main).normalized() * l
			_p[k] = p
		l = _a_anneau[k]
		if p.distance_squared_to(anneau) > l * l:
			_p[k] = anneau + (p - anneau).normalized() * l


func _dessine() -> void:
	for k in N:
		_fil[k + 1] = _vu[k]
	_fil[0] = _vu[0] * 2.0 - _vu[1]
	_fil[N + 1] = _vu[N - 1] * 2.0 - _vu[N - 2]
	_cuir.set_shader_parameter("fil", _fil)
