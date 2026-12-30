class_name Gobelet
extends Node3D
## Un gobelet en fer, posé au bord d'un meuble (Coins.bord). Wisti le regarde. Wisti te regarde.
## Wisti le pousse. C'est un vrai objet : il bascule au bord, tombe, rebondit en tintant, et roule.

signal tombe

enum { RANGE, POUSSE, LIBRE, REVIENT }

const HAUT := 0.060
const LARGE := 0.030
const VERS := Vector3(-0.22, 0, 0.975)  ## vers le bord, dans le repère de ce bord
const COUPS := 3
const AU_LARGE := 0.054  ## du milieu du gobelet à ses coussinets, au plus près (m)
const MASSE := 1.0
const INERTIE := 0.00062

var chat: Chat  ## celui qui est là-haut, ou le dernier qui y est monté
var etat := RANGE

var _bord := {}  ## là où il est posé ; {} : aucun meuble ne s'y prête, et il n'est pas là
var _vers := Vector3.BACK
var _version := -1
var _vit := Vector3.ZERO
var _tourne := Vector3.ZERO
var _calme := 0.0
var _points := PackedVector3Array()
var _corps := Node3D.new()
var _ombre: MeshInstance3D
var _t := 0.0
var _coup := 0
var _chute := 0.0  ## depuis quand il tombe
var _de := Vector3.ZERO
var _t_bruit := 0.0
var _hier: Array[Vector3] = []


func _init(c: Chat) -> void:
	chat = c
	add_child(_corps)
	var creme := Color("f0dfc0")
	var rouge := Color("a92c1b")
	var h := HAUT * 0.5
	var profil := PackedVector2Array(
		[  # en émail rouge, le bord et l'intérieur crème
			Vector2(0.0, -h),
			Vector2(LARGE * 0.84, -h),
			Vector2(LARGE * 0.88, -h + 0.004),
			Vector2(LARGE * 0.97, h - 0.012),
			Vector2(LARGE * 0.98, h - 0.004),
			Vector2(LARGE * 1.04, h),
			Vector2(LARGE * 0.93, h),
			Vector2(LARGE * 0.90, h - 0.006),
			Vector2(LARGE * 0.80, -h + 0.005),
			Vector2(0.0, -h + 0.005),
		]
	)
	var teintes := [rouge, rouge, rouge, creme, creme, creme, creme.darkened(0.15)]
	teintes.append_array([creme.darkened(0.3), creme.darkened(0.45)])
	Formes.pose(_corps, Formes.tour(profil, teintes, 28), Formes.matiere(Color.WHITE, 0.14))
	for y: float in [-h, h]:
		for i in 7:
			var a := TAU * i / 7.0
			_points.append(Vector3(cos(a) * LARGE, y, sin(a) * LARGE))
	_ombre = Formes.ombre(self, 0.11)
	process_priority = 40  # après les chats : il voit leurs pattes là où elles sont
	range_le()


func range_le() -> void:
	etat = RANGE
	_version = Lieux.version
	_bord = Lieux.bords.gobelet
	visible = not _bord.is_empty()
	if not visible:
		return
	_vers = _bord.repere.basis * VERS
	_corps.transform = Transform3D(Basis.IDENTITY, _sa_place())
	_vit = Vector3.ZERO
	_tourne = Vector3.ZERO
	_pose_l_ombre()


func _sa_place() -> Vector3:
	return _bord.ou + Vector3(0, HAUT * 0.5, 0)


func _la_haut(c: Chat) -> bool:
	if not visible:
		return false
	return c.etage == _bord.id or (c.allure.saut > 0.0 and c.position.distance_to(ou()) < 1.0)


func par_terre() -> bool:
	return etat == LIBRE and _corps.position.y < 0.3


## Il vient de le faire tomber : la vue s'écarte pour qu'on le voie rouler.
func a_voir() -> bool:
	return etat == LIBRE and _chute < 2.4 and _la_haut(chat)


func ou() -> Vector3:
	return _corps.position


## On le touche : il retourne à sa place.
func ramasse() -> void:
	etat = REVIENT
	_t = 0.0
	_de = _corps.position
	Bruitages.joue("prend", 0.5, 1.2)


# ---------------------------------------------------------------- la bêtise


## Une étape de ce que fait Wisti ; vrai quand il a fini.
func pousse(delta: float) -> bool:
	if visible and not _la_haut(chat) and chat.compagnon:
		chat = chat.compagnon
	var e := chat._etape
	if not e.has("parti"):
		if (
			not visible
			or etat != RANGE
			or chat.etat != "assis"
			or chat.position.distance_to(_bord.ou) > 0.36
		):
			return true
		e.parti = true
		etat = POUSSE
		_t = 0.0
		_coup = 0
	_t += delta
	var p := chat.allure.prise
	var k := 1
	if _coup >= COUPS:  # il se penche pour regarder où c'est tombé
		p.lache(k)
		_montre(_corps.position)
		p.penche = 0.42 * smoothstep(0.0, 0.4, _t) * (1.0 - smoothstep(2.0, 2.6, _t))
		return _t > 2.6
	p.penche = 0.30 * smoothstep(0.1, 0.5, _t) * (1.0 - smoothstep(0.9, 1.3, _t))
	if _t < 1.1:  # le gobelet
		_montre(_corps.position)
		return false
	if _t < (2.5 if _coup == 0 else 1.9):  # puis toi, longuement
		chat._regard_libre = Vector3.INF
		chat._t_regard = 1.0
		return false
	var u := _t - (2.5 if _coup == 0 else 1.9)
	var fort := _coup == COUPS - 1
	var va: float = 0.052 if fort else 0.016
	var avance := va * smoothstep(0.34, 0.52, u)
	if u < 0.02:
		_de = _corps.position
	var a_cote := LARGE * 0.95 + Prise.COUSSIN * chat.taille + 0.006
	var contre := _de - _vers * a_cote + Vector3(0, 0.012, 0)
	contre += Vector3(0, 0.055 * (1.0 - smoothstep(0.05, 0.30, u)), 0)
	p.vise(k, contre + _vers * avance, (Vector3(0, 0.75, 0) - _vers * 0.4).normalized(), 22.0)
	if etat == POUSSE and u > 0.34:
		_corps.position = _de + _vers * avance
		if u - delta <= 0.34:
			Bruitages.joue("racle", 0.5 if fort else 0.35, randf_range(0.95, 1.1))
	if u > 0.50 and fort and etat == POUSSE:
		_vit = _vers * 0.42
		_tourne = Vector3(_vers.z, 0, -_vers.x) * 1.5
		_calme = 0.0
		_chute = 0.0
		etat = LIBRE
	if u < 0.62:
		return false
	p.lache(k)
	_coup += 1
	_t = 0.35 if _coup < COUPS else 0.0
	if _coup == COUPS:
		tombe.emit()
	return false


func _montre(quoi: Vector3) -> void:
	chat._regard_libre = quoi
	chat._t_regard = 0.4


## On l'a interrompu.
func laisse() -> void:
	if etat == POUSSE:
		chat.allure.prise.lache(1)
		chat.allure.prise.penche = 0.0
		etat = RANGE


# ---------------------------------------------------------------- la chute


func _process(delta: float) -> void:
	_t_bruit -= delta
	if _version != Lieux.version:  # la pièce a changé autour de lui
		range_le()
	if not visible:
		return
	match etat:
		RANGE:
			if chat.compagnon and _la_haut(chat.compagnon):
				chat = chat.compagnon
			_s_ecarte(delta)
		POUSSE:
			if chat._etape.get("fais", "") != "farce":
				laisse()
		LIBRE:
			_chute += delta
			_ses_pattes(delta)
			if _calme < 0.6:
				var n := 5
				for i in n:
					_avance(minf(delta, 0.034) / n)
		REVIENT:
			_t += delta
			var k := smoothstep(0.0, 0.7, _t)
			var la := _sa_place()
			_corps.position = _de.lerp(la, k) + Vector3(0, 0.25 * sin(PI * k), 0)
			_corps.basis = _corps.basis.orthonormalized().slerp(
				Basis.IDENTITY, minf(delta * 9.0, 1.0)
			)
			if _t > 0.75:
				range_le()
				Bruitages.joue("gobelet", 0.35, 1.15)
	_pose_l_ombre()


func _pose_l_ombre() -> void:
	var p := _corps.position
	var q: Vector3 = _bord.repere.affine_inverse() * p
	var dessus: bool = q.y > -0.05 and q.z < 0.0 and q.x > _bord.de and q.x < _bord.fin
	var sol: float = _bord.y if dessus else 0.0
	_ombre.position = Vector3(p.x, sol + 0.008, p.z)
	_ombre.visible = p.y - sol < 0.25


## Il passe tout contre, sur le buffet : le gobelet glisse un peu, sans jamais tomber. Quand Wisti
## est redescendu, il reprend sa place, si lentement qu'on ne le voit pas.
func _s_ecarte(delta: float) -> void:
	var p := _corps.position
	var eux: Array[Chat] = []
	for c: Chat in [chat, chat.compagnon]:
		if c and _la_haut(c):
			eux.append(c)
	if eux.is_empty():
		var la := _sa_place()
		if p != la and chat.position.y < 0.3:
			_corps.position = p.move_toward(la, delta * 0.02)
		return
	var pres: Array[Vector3] = []  # où est la patte, et à combien il s'en tient
	for c in eux:
		for o: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
			var ici := c._pres(o, Toucher.PATTE)
			var haut := absf(ici.y - (_bord.y as float))
			if haut < HAUT + 0.05:  # elle descend sur lui : il glisse à mesure
				var q: Vector3 = _bord.repere.affine_inverse() * ici
				pres.append(Vector3(q.x, q.z, 1.0 - smoothstep(HAUT, HAUT + 0.05, haut)))
	var r: Vector3 = _bord.repere.affine_inverse() * p
	var la := _ou_filer(Vector2(r.x, r.z), pres)
	if la.distance_to(Vector2(r.x, r.z)) > 0.001:
		_tinte(0.4)
	_corps.position = _bord.repere * Vector3(la.x, r.y, la.y)


## La place libre la plus proche : même pris entre deux pattes, il file devant ou derrière.
func _ou_filer(p: Vector2, pattes: Array[Vector3]) -> Vector2:
	var mieux := p
	var note := _a_l_etroit(p, pattes)
	if note <= 0.0:
		return p
	for k in 9:
		for i in 16:
			var la := p + Vector2.from_angle(TAU * i / 16.0) * 0.008 * (k + 1)
			la.x = clampf(la.x, maxf(-0.30, _bord.de + LARGE), minf(0.26, _bord.fin - LARGE))
			la.y = minf(la.y, -LARGE * 0.8)
			var n := _a_l_etroit(la, pattes)
			if n < note - 0.0005:
				note = n
				mieux = la
		if note <= 0.002:
			break
	return mieux


func _a_l_etroit(p: Vector2, pattes: Array[Vector3]) -> float:
	var trop := 0.0
	for o in pattes:
		trop = maxf(trop, AU_LARGE * o.z - p.distance_to(Vector2(o.x, o.y)))
	return trop


## Ses pattes l'envoient rouler quand il passe.
func _ses_pattes(delta: float) -> void:
	var ici: Array[Vector3] = []
	for o: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		ici.append(chat._pres(o, Toucher.PATTE))
	if _hier.size() == 4:
		for i in 4:
			var d := (_corps.position - ici[i]) * Vector3(1, 0.2, 1)
			if d.length() > 0.048 or _corps.position.y > 0.3:
				continue
			var n := d.normalized()
			var elan := ((ici[i] - _hier[i]) / delta - _vit).dot(n)
			if elan > 0.05:
				_vit += n * minf(elan * 1.1, 1.4)
				_calme = 0.0
				_tinte(elan * 0.4)
	_hier = ici


func _tinte(choc: float) -> void:
	if _t_bruit < 0.0 and choc > 0.10:
		_t_bruit = 0.05
		var fort := clampf(choc * 0.34, 0.06, 0.85)
		Bruitages.joue("gobelet", fort, randf_range(0.94, 1.10), _corps.position)


func _avance(dt: float) -> void:
	_vit.y -= 9.8 * dt
	_corps.position += _vit * dt
	var w := _tourne.length()
	if w > 0.001:
		_corps.basis = (Basis(_tourne / w, w * dt) * _corps.basis).orthonormalized()
	var sort := Vector3.ZERO
	var choc := 0.0
	for q in _points:
		var r := _corps.basis * q
		var p := _corps.position + r
		var n := Vector3.UP
		var trop := -p.y
		var o := Relief.obstacle(p, 0.0)
		if o.w > maxf(trop, 0.0):
			n = Vector3(o.x, o.y, o.z)
			trop = o.w
		if trop <= 0.0:
			continue
		if trop > sort.length():
			sort = n * trop
		var v := _vit + _tourne.cross(r)
		var vn := v.dot(n)
		if vn >= 0.0:
			continue
		var c := r.cross(n)
		var j := -(1.0 + (0.38 if vn < -0.35 else 0.0)) * vn / (1.0 / MASSE + c.dot(c) / INERTIE)
		choc = maxf(choc, -vn)
		var plat := v - n * vn
		var g := plat.length()
		var f := Vector3.ZERO
		if g > 1e-4:
			var u := plat / g
			var cu := r.cross(u)
			f = -u * minf(g / (1.0 / MASSE + cu.dot(cu) / INERTIE), j * 0.34)
		_vit += (n * j + f) / MASSE
		_tourne += r.cross(n * j + f) / INERTIE
	_corps.position += sort * 0.8
	if sort != Vector3.ZERO:
		_tourne *= exp(-dt * 1.6)
		_vit *= Vector3(exp(-dt * 0.5), 1.0, exp(-dt * 0.5))
	_tinte(choc)
	var bouge := _vit.length() + _tourne.length() * LARGE
	_calme = _calme + dt if bouge < 0.06 else 0.0
