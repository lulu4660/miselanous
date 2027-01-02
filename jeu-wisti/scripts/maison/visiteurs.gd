class_name Visiteurs
extends Node3D
## Ceux qui traversent le jardin sur leurs petites pattes : le hérisson, les nuits douces, et
## l'écureuil, le jour. Les chats les suivent des yeux ; trop près, l'un se roule en boule, l'autre
## file par-dessus la clôture.

signal arrive(qui: String)

const HERISSON := "herisson"
const ECUREUIL := "ecureuil"
const PRES := {HERISSON: 0.62, ECUREUIL: 1.5}
const BORDURE := 1.1  ## on sort des fleurs, le long des clôtures (m)
const PAS := {HERISSON: 0.19, ECUREUIL: 1.15}  ## m/s

var qui := ""  ## celui qui est là ; vide : personne
var s: Salle
var temps := Vector4.ZERO
var la: Node3D  ## lui

var _attend := randf_range(18.0, 70.0)
var _chemin := PackedVector2Array()
var _k := 0
var _pause := 0.0
var _peur := 0.0  ## en boule, ou debout à grignoter : 0 à 1
var _la := 0.0  ## depuis quand il est chez nous (s)
var _boule := 0.0  ## depuis quand il attend, en boule (s)
var _t := 0.0
var _fuit := false
var _grimpe := 0.0
var _haut := 1.0
var _corps := {}  ## les deux, faits d'avance : les sculpter en plein jeu ferait sauter des images


func _init(salle: Salle) -> void:
	s = salle
	name = "Visiteurs"


func _ready() -> void:
	for nom: String in PAS:
		var n := PetitesBetes.herisson(self) if nom == HERISSON else PetitesBetes.ecureuil(self)
		n.scale = Vector3.ONE * 1.12
		n.hide()
		_corps[nom] = n


## Lequel pourrait venir maintenant ? Vide : personne.
func attendu() -> String:
	var mois: int = Time.get_date_dict_from_system().month
	var nuit := Heure.nuit()
	if temps.y > 0.3 or temps.z > 0.1 or temps.w > 0.4:
		return ""
	if nuit > 0.5:  # l'hiver, il dort sous les feuilles
		return HERISSON if mois in range(4, 12) else ""
	return ECUREUIL


## Il entre d'un côté, s'arrête un peu, et ressort de l'autre. Faux : aucun passage.
func vient(nom: String) -> bool:
	for i in 40:
		var l := _trace(nom)
		if l.is_empty():
			continue
		qui = nom
		_chemin = l
		_k = 1
		_pause = 0.0
		_fuit = false
		_peur = 0.0
		_la = 0.0
		_boule = 0.0
		_haut = s.jardin.hauteurs(s)[0]
		_grimpe = _haut if nom == ECUREUIL else 0.0
		la = _corps[nom]
		la.position.y = 0.0
		la.show()
		_place(l[0], l[1] - l[0], 1.0)
		arrive.emit(nom)
		return true
	return false


## D'un bord à l'autre. Il sort des massifs et y retourne ; entre les deux, c'est dégagé.
func _trace(nom: String) -> PackedVector2Array:
	var r := s.bornes.grow(-0.10)
	var bords := [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y)]
	var fond: Array = [bords[0], bords[1]]
	var cotes := [fond, [bords[0], bords[2]], [bords[1], r.end]]
	var a: Array = fond
	var b: Array = fond
	if nom == HERISSON:
		cotes.shuffle()
		a = cotes[0]
		b = cotes[1]
	var l := PackedVector2Array()
	l.append((a[0] as Vector2).lerp(a[1], randf_range(0.12, 0.88)))
	for i in 2:
		var ou := Vector2.INF
		for essai in 12:
			var p := Vector2(
				randf_range(r.position.x + 0.7, r.end.x - 0.7),
				randf_range(r.position.y + 0.7, r.end.y - 0.9)
			)
			if Lieux.air(p) > 0.14:
				ou = p
				break
		if not ou.is_finite():
			return PackedVector2Array()
		l.append(ou)
	l.append((b[0] as Vector2).lerp(b[1], randf_range(0.12, 0.88)))
	for i in l.size() - 1:
		for k in 13:
			var p := l[i].lerp(l[i + 1], k / 12.0)
			var au_bord := not r.grow(-BORDURE).has_point(p) and i != 1
			if Lieux.air(p) < 0.04 and not au_bord:
				return PackedVector2Array()
	return l


func _process(delta: float) -> void:
	if qui == "":
		_attend -= delta
		if _attend < 0.0:
			_attend = randf_range(60.0, 170.0)
			var nom := attendu()
			if nom != "":
				vient(nom)
		return
	_t += delta
	var chat := _le_plus_pres()
	if qui == HERISSON:
		_trottine(delta, chat < PRES[HERISSON])
	else:
		_bondit(delta, chat < PRES[ECUREUIL])


func _le_plus_pres() -> float:
	var d := INF
	for c: Node3D in get_tree().get_nodes_in_group("chats"):
		if c.is_visible_in_tree():
			d = minf(d, c.global_position.distance_to(la.global_position))
	return d


func _trottine(delta: float, inquiet: bool) -> void:
	# un chat qui fait la sieste juste à côté : au bout d'un moment il ose, et s'en va
	_la += delta
	_boule = _boule + delta if inquiet else maxf(_boule - delta, 0.0)
	if _boule > 32.0:
		_boule = 0.0
	inquiet = inquiet and _boule < 14.0
	if inquiet:
		_pause = 4.5
	_peur = move_toward(_peur, 1.0 if inquiet or _pause > 2.0 and _peur > 0.5 else 0.0, delta * 3.2)
	_pause -= delta
	var marche := _pause <= 0.0 and _peur < 0.05
	if marche:
		# la visite a duré : il presse le pas et ne renifle plus
		var presse := smoothstep(35.0, 50.0, _la)
		_avance(delta, PAS[HERISSON] * (1.0 + 0.8 * presse))
		if randf() < delta * 0.16 * (1.0 - presse):  # il renifle quelque chose
			_pause = randf_range(0.8, 2.0)
	if la:
		PetitesBetes.marche_herisson(la, _t * (17.0 if marche else 2.5), _peur)


func _bondit(delta: float, inquiet: bool) -> void:
	if inquiet and not _fuit:
		_fuit = true
		_pause = 0.0
		var ici := Vector2(la.position.x, la.position.z)  # au plus court vers la clôture
		_chemin = PackedVector2Array([ici, Vector2(ici.x, s.bornes.position.y + 0.10)])
		_k = 1
	_pause -= delta
	var assis := _pause > 0.25
	_peur = move_toward(_peur, 1.0 if assis else 0.0, delta * 4.0)
	var bout := _k >= _chemin.size()
	if _k == 1 and not _fuit and _grimpe > 0.0:  # il descend de la clôture
		_grimpe = maxf(_grimpe - delta * 1.5, 0.0)
		_sur_la_cloture(-1.0)
	elif bout:
		_grimpe += delta * 1.7
		_sur_la_cloture(1.0)
		if _grimpe > _haut + 0.25:
			_part()
			return
	elif _pause <= 0.0 and _peur < 0.1:
		var avant := _k
		_avance(delta, PAS[ECUREUIL] * (1.7 if _fuit else 1.0), true)
		if qui == "":
			return
		if _k != avant and _k < _chemin.size() and not _fuit:
			_pause = randf_range(5.0, 11.0)
	var bond := fposmod(_t * (4.2 if _fuit else 3.2), 1.0)
	if _grimpe <= 0.0:
		la.position.y = 0.05 * sin(bond * PI) * (1.0 - _peur) if _pause <= 0.0 else 0.0
	PetitesBetes.bouge_ecureuil(la, bond, _peur, _t)


func _sur_la_cloture(sens: float) -> void:
	la.position.y = _grimpe
	la.rotation = Vector3(-PI * 0.5 * sens, PI if sens > 0.0 else 0.0, 0.0)
	la.position.z = s.bornes.position.y + 0.07
	if _grimpe <= 0.0:
		la.rotation.x = 0.0


## Vers l'étape suivante ; au bout, il est parti. attend : c'est l'appelant qui le fait partir.
func _avance(delta: float, vite: float, attend := false) -> void:
	var ici := Vector2(la.position.x, la.position.z)
	var va := _chemin[_k] - ici
	if va.length() < maxf(vite * delta * 1.5, 0.05):
		_k += 1
		if _k >= _chemin.size() and not attend:
			_part()
		return
	_place(ici + va.normalized() * vite * delta, va, 1.0 - exp(-delta * 5.0))


func _place(p: Vector2, va: Vector2, k: float) -> void:
	la.position = Vector3(p.x, la.position.y, p.y)
	la.rotation.x = 0.0
	la.rotation.y = lerp_angle(la.rotation.y, atan2(va.x, va.y), k)


func _part() -> void:
	la.hide()
	la = null
	qui = ""
	_grimpe = 0.0


## Ce qu'un chat regarde quand il est là ; INF : personne.
func a_voir() -> Vector3:
	return la.global_position + Vector3(0, 0.06, 0) if la else Vector3.INF
