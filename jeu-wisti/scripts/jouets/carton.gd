class_name Carton
extends Node3D
## Un carton vide. C'est un vrai meuble : on le pose sur le tapis, Wisti en fait le tour, saute
## dedans, y dort, guette par-dessus le bord... et il reste là tant qu'on ne le range pas.

enum { PARTI, ATTEND, TOMBE, POSE, S_EN_VA }

const EPAIS := 0.006
const CLAIR := Color("cda06c")
const DEDANS := Color("a87b4b")
const TRANCHE := Color("e2c08c")
const ENCRE := Color("8a5a34")

var salon: Node3D
var ou_en_est := PARTI

var _version := -1
var _vit := 0.0
var _patience := 0.0


func _init(s: Node3D) -> void:
	salon = s
	visible = false
	Lieux.carton = false
	_fabrique()


func pose() -> bool:
	return ou_en_est in [ATTEND, TOMBE, POSE]


## Il est déjà là quand on ouvre le jeu.
func deja_la() -> void:
	ou_en_est = POSE
	_refait_sa_place()
	position.y = 0.0
	visible = true


## On le sort, ou on le range.
func bascule() -> void:
	_patience = 0.0
	if not pose() and not _choisit_sa_place():
		salon.ui.message("Il n'y a plus de place pour le carton.\nPousse un peu les meubles.")
		return
	ou_en_est = S_EN_VA if pose() else ATTEND
	salon.partie.carton = pose()


## Une place où il tient, le plus près possible de là où l'on aime le mettre : devant, à gauche.
## Faux s'il n'y en a aucune.
func _choisit_sa_place() -> bool:
	var t := Lieux.CARTON_TAILLE
	var aime := Lieux.autour(Vector3(-0.74, 0, 0.02))
	var mieux := INF
	var r := Lieux.bornes().grow(-0.5)
	var ici := Vector2(aime.x, aime.z)
	for y in range(int(r.size.y / 0.1)):
		for x in range(int(r.size.x / 0.1)):
			var p := r.position + Vector2(x, y) * 0.1
			var note := p.distance_to(ici)
			if note > mieux or not _tient_la(p, t * 0.5 + Vector2(0.09, 0.09)):
				continue
			# derrière, il prend son élan ; devant, il en ressort
			var libre := func(z: float) -> bool: return Lieux.libre(Vector3(p.x, 0, p.y + z))
			if libre.call(-0.64) and libre.call(0.73):
				mieux = note
				Lieux.boite = Rect2(p - t * 0.5, t)
	position = Vector3(Lieux.boite.get_center().x, position.y, Lieux.boite.get_center().y)
	return mieux < INF


static func _tient_la(p: Vector2, demi: Vector2) -> bool:
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
		if Lieux.chez.lit(Lieux.chez.air, p + q * demi) < 0.02:
			return false
	return true


## La pièce vient d'être réaménagée : il se glisse là où il reste de la place, ou il se range.
func _refait_sa_place() -> void:
	_version = Lieux.version
	Lieux.carton = false
	if pose() and not _choisit_sa_place():
		ou_en_est = PARTI
		visible = false
		salon.partie.carton = false
	_solide(ou_en_est in [TOMBE, POSE])


func _solide(oui: bool) -> void:
	Lieux.carton = oui
	salon.chat.lieux.releve()


func _process(delta: float) -> void:
	_patience -= delta
	if _version != Lieux.version:
		_refait_sa_place()
	match ou_en_est:
		ATTEND:  # on attend qu'il ne soit plus dessous
			for c: Chat in salon.duo.chats:
				if _gene(c, 0.30):
					return
			_solide(true)
			position.y = 0.62
			_vit = 0.0
			visible = true
			ou_en_est = TOMBE
		TOMBE:
			_vit -= 9.8 * delta
			position.y += _vit * delta
			if position.y < 0.0:
				position.y = 0.0
				Bruitages.joue("carton", clampf(-_vit * 0.28, 0.15, 0.9), randf_range(0.92, 1.06))
				if _vit < -1.2:
					salon.effets.poussiere(Vector3(position.x, 0.01, position.z + 0.29), 0.5)
					for c: Chat in salon.duo.chats:
						c.folie.surprend(centre())
				_vit = -_vit * 0.22 if _vit < -0.5 else 0.0
				if _vit == 0.0:
					ou_en_est = POSE
		S_EN_VA:
			var dedans := _qui_est_dedans()
			if dedans or not visible:
				if visible and _patience < 0.0 and dedans.allure.saut <= 0.0:
					dedans.va_vers("toi", 0.95)
					_patience = 5.0
				elif not visible:
					ou_en_est = PARTI
				return
			_solide(false)
			position.y += delta * 1.9
			if position.y > 1.5:
				visible = false
				ou_en_est = PARTI


static func centre() -> Vector3:
	var c := Lieux.boite.get_center()
	return Vector3(c.x, Lieux.CARTON_HAUT * 0.5, c.y)


func _qui_est_dedans() -> Chat:
	for c: Chat in salon.duo.chats:
		if c.etage == Lieux.CARTON:
			return c
	return null


## Il est là où l'on veut le poser : on l'appelle un peu plus loin.
func _gene(c: Chat, marge: float) -> bool:
	if (
		c.etage != Lieux.SOL
		or not Lieux.boite.grow(marge).has_point(Vector2(c.position.x, c.position.z))
	):
		return c.porter.actif or c.cascade.actif()
	if _patience < 0.0 and c.allure.saut <= 0.0 and not c.cascade.actif():
		_patience = 4.0
		c.appelle(Lieux.SOL, Lieux.autour(Vector3(0.25, 0, 0.15)))
	return true


func _fabrique() -> void:
	var l := Lieux.CARTON_TAILLE.x
	var p := Lieux.CARTON_TAILLE.y
	var h := Lieux.CARTON_HAUT
	var m := Formes.matiere(CLAIR, 0.0)
	var fonce := Formes.matiere(DEDANS, 0.0)
	var bord := Formes.matiere(TRANCHE, 0.0)
	var corps := Node3D.new()
	add_child(corps)
	_planche(corps, Vector3(l, EPAIS, p), Vector3(0, EPAIS * 0.5 + 0.001, 0), fonce)
	for s: float in [-1.0, 1.0]:
		var x := s * (l - EPAIS) * 0.5
		var z := s * (p - EPAIS) * 0.5
		_planche(corps, Vector3(EPAIS, h, p), Vector3(x, h * 0.5, 0), m)
		_planche(corps, Vector3(l, h, EPAIS), Vector3(0, h * 0.5, z), m)
		# dedans, il fait plus sombre
		var ox := x - s * EPAIS * 0.6
		var oz := z - s * EPAIS * 0.6
		_planche(corps, Vector3(0.001, h - 0.004, p - 0.012), Vector3(ox, h * 0.5, 0), fonce)
		_planche(corps, Vector3(l - 0.012, h - 0.004, 0.001), Vector3(0, h * 0.5, oz), fonce)
		# la tranche ondulée, puis les rabats, qui pendent chacun à leur façon
		_planche(corps, Vector3(EPAIS + 0.001, 0.002, p), Vector3(x, h, 0), bord)
		_planche(corps, Vector3(l, 0.002, EPAIS + 0.001), Vector3(0, h, z), bord)
		_rabat(corps, Vector3(x, h, 0), Vector3(0, 0, -s), p - 0.02, 0.150, 0.62 + 0.13 * s, m)
		var r := _rabat(
			corps, Vector3(0, h, z), Vector3(s, 0, 0), l - 0.02, 0.135, 1.02 - 0.16 * s, m
		)
		if s > 0.0:
			_dessin(r)
	for large: float in [0.78, 0.96]:  # une ombre au ras des bords, une autre plus large
		var o := Formes.ombre(self, large)
		o.position = Vector3(0, 0.009, 0.02)
		o.scale = Vector3(0.92, 1.0, 1.08)
	var creux := Formes.ombre(corps, 0.44)
	creux.position.y = 0.011


func _planche(ou: Node3D, taille: Vector3, la: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = taille
	return Formes.pose(ou, b, m, la)


## Un rabat articulé sur le bord ; tombe : de combien il pend (radians sous l'horizontale).
func _rabat(
	ou: Node3D, la: Vector3, axe: Vector3, long: float, large: float, tombe: float, m: Material
) -> Node3D:
	var n := Node3D.new()
	n.position = la
	var dehors := axe.cross(Vector3.UP) * -1.0
	n.basis = Basis(axe, Vector3.UP, axe.cross(Vector3.UP)).orthonormalized()
	ou.add_child(n)
	var bras := Node3D.new()
	var vers := 1.0 if n.basis.z.dot(dehors) > 0.0 else -1.0
	if la.dot(dehors) < 0.0:
		vers = -vers
	bras.rotation.x = tombe * vers
	n.add_child(bras)
	var b := _planche(bras, Vector3(long, EPAIS * 0.8, large), Vector3(0, 0, vers * large * 0.5), m)
	return b


## Une petite patte tamponnée sur le rabat de devant.
func _dessin(rabat: Node3D) -> void:
	var m := Formes.matiere(ENCRE, 0.0)
	var haut := EPAIS * 0.4 + 0.0006
	var sens := signf((rabat.global_basis if rabat.is_inside_tree() else Basis.IDENTITY).y.y)
	for t: Array in [
		[0.0, -0.015, 0.026, 0.021],
		[-0.034, 0.012, 0.0105, 0.0145],
		[-0.012, 0.028, 0.0105, 0.015],
		[0.012, 0.028, 0.0105, 0.015],
		[0.034, 0.012, 0.0105, 0.0145],
	]:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 20
		s.rings = 8
		var i := Formes.pose(rabat, s, m, Vector3(t[0], haut * sens, -t[1]))
		i.scale = Vector3(t[2], 0.0008, t[3])
