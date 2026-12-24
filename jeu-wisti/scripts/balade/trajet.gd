class_name Trajet
extends RefCounted
## Le chemin que tu traces sur la carte. Le doigt glisse, le trait s'accroche aux allées ;
## revenir en arrière efface. Il garde toujours assez de souffle pour rentrer.

const PAS := 0.5  ## entre deux points d'une allée (m)
const MAISON := 0
const ACCROCHE := 2.6  ## plus loin d'une allée, le doigt ne trace rien (m)

var souffle := 60.0  ## ce qu'il peut marcher, retour compris (m)
var points := PackedInt64Array([MAISON])

var _allees := AStar2D.new()
var _retours := {}


func _init(jusque := 60.0) -> void:
	souffle = jusque
	for i in PlanQuartier.CROISEMENTS.size():
		_allees.add_point(i, PlanQuartier.CROISEMENTS[i])
	for c: Array in PlanQuartier.CHEMINS:
		var ligne := _regulier(PackedVector2Array(c[2]))
		var avant: int = c[0]
		for k in range(1, ligne.size() - 1):
			var n := _allees.get_available_point_id()
			_allees.add_point(n, ligne[k])
			_allees.connect_points(avant, n)
			avant = n
		_allees.connect_points(avant, c[1])


static func _regulier(ligne: PackedVector2Array) -> PackedVector2Array:
	var net := PackedVector2Array([ligne[0]])
	var reste := PAS
	for i in ligne.size() - 1:
		var a := ligne[i]
		var l := a.distance_to(ligne[i + 1])
		var ici := 0.0
		while l - ici >= reste:
			ici += reste
			net.append(a.lerp(ligne[i + 1], ici / l))
			reste = PAS
		reste -= l - ici
	if net[-1].distance_to(ligne[-1]) < PAS * 0.5:
		net.remove_at(net.size() - 1)
	net.append(ligne[-1])
	return net


func ou(i: int) -> Vector2:
	return _allees.get_point_position(i)


func efface() -> void:
	points = PackedInt64Array([MAISON])


func vide() -> bool:
	return points.size() < 4


## Le doigt est là : le trait le rejoint. Vrai si quelque chose a changé.
func vers(p: Vector2) -> bool:
	var but := _allees.get_closest_point(p)
	var bout := points[-1]
	if but == bout or ou(but).distance_to(p) > ACCROCHE:
		return false
	var deja := points.rfind(but)
	if deja >= 0 and points.size() - deja < 34:
		points.resize(deja + 1)
		return true
	var suite := _allees.get_id_path(bout, but)
	# le trait ne saute pas d'une allée à l'autre sous un doigt qui passe
	if _mesure(suite) > 4.0 + 1.7 * ou(bout).distance_to(p):
		return false
	var change := false
	for k in range(1, suite.size()):
		if longueur() + ou(points[-1]).distance_to(ou(suite[k])) + retour(suite[k]) > souffle:
			break
		points.append(suite[k])
		change = true
	return change


## Peut-il aller plus loin que le bout du trait ?
func a_bout() -> bool:
	return longueur() + retour(points[-1]) > souffle - 1.5


func longueur() -> float:
	return _mesure(points)


## De là jusqu'à la maison, par les allées.
func retour(i: int) -> float:
	if not _retours.has(i):
		_retours[i] = _mesure(_allees.get_id_path(i, MAISON))
	return _retours[i]


func total() -> float:
	return longueur() + retour(points[-1])


func _mesure(ids: PackedInt64Array) -> float:
	var l := 0.0
	for k in range(1, ids.size()):
		l += ou(ids[k - 1]).distance_to(ou(ids[k]))
	return l


func ligne() -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in points:
		p.append(ou(i))
	return p


## Du bout du trait jusqu'à la maison.
func fin() -> PackedVector2Array:
	return _allees.get_point_path(points[-1], MAISON)


func complet() -> PackedVector2Array:
	var p := ligne()
	p.append_array(fin().slice(1))
	return p


## Le plus court pour rentrer, d'où qu'il soit.
func pour_rentrer(de: Vector2) -> PackedVector2Array:
	return _allees.get_point_path(_allees.get_closest_point(de), MAISON)


## Les points d'allée entre un endroit et un croisement.
func entre(de: Vector2, croisement: int) -> PackedVector2Array:
	return _allees.get_point_path(_allees.get_closest_point(de), croisement)
