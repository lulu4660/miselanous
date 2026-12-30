class_name Passants
extends Node3D
## Ceux qui passent au jardin : le jour, des papillons qui vont de fleur en fleur, et un oiseau qui
## vient se poser sur la clôture ou à la mangeoire. Si un chat s'approche, il file.

enum { LOIN, VIENT, POSE, PART }

const PAPILLONS := 3
const PEUR := 1.15  ## l'oiseau s'envole quand un chat est plus près que ça (m)
const VOL := 1.5

var s: Salle
var temps := Vector4.ZERO:  ## ciel couvert, pluie, neige qui tombe, neige par terre
	set(v):
		temps = v
		visiteurs.temps = v
var visiteurs: Visiteurs

var _vols: Array[Dictionary] = []
var _oiseau: Node3D
var _etat := LOIN
var _t := 0.0
var _attend := 6.0
var _de := Vector3.ZERO
var _vers := Vector3.ZERO
var _tourne := 0.0
var _vie := 0.0
## les papillons, d'avril à octobre
var _douce: bool = Time.get_date_dict_from_system().month in range(4, 11)


func _init(salle: Salle) -> void:
	s = salle
	visiteurs = Visiteurs.new(s)
	add_child(visiteurs)


func _ready() -> void:
	for i in PAPILLONS:
		var n := Bestioles.papillon(self, i % 3)
		n.scale = Vector3.ONE * 1.35
		n.position = _au_hasard(0.8)
		_vols.append(
			{n = n, vit = Vector3.ZERO, vers = n.position, t = randf() * 4.0, k = randf() * 9.0}
		)
	_oiseau = Bestioles.oiseau(self)
	_oiseau.scale = Vector3.ONE * 1.35
	_oiseau.visible = false


func _au_hasard(haut: float) -> Vector3:
	var r := s.bornes.grow(-0.6)
	return Vector3(randf_range(r.position.x, r.end.x), haut, randf_range(r.position.y, r.end.y))


func _process(delta: float) -> void:
	_vie += delta
	var jour := Heure.nuit() < 0.4 and temps.y < 0.3 and temps.z < 0.2
	var beau := jour and temps.w < 0.3 and _douce
	for v in _vols:
		v.n.visible = beau
		if beau:
			_papillonne(v, delta)
	_oiseau_vit(delta, jour)


# ---------------------------------------------------------------- les papillons


func _papillonne(v: Dictionary, delta: float) -> void:
	v.t -= delta
	if v.t < 0.0:
		v.t = randf_range(3.0, 7.5)
		v.vers = _une_fleur()
	var n: Node3D = v.n
	var t: float = _vie + v.k
	var but: Vector3 = v.vers + Vector3(sin(t * 1.9), 0.5 * sin(t * 3.7), cos(t * 1.6)) * 0.24
	var veut: Vector3 = (but - n.position).limit_length(0.8)
	veut += Vector3(sin(t * 6.1), 1.6 * sin(t * 9.0), cos(t * 5.3)) * 0.35
	v.vit = (v.vit as Vector3).lerp(veut, 1.0 - exp(-delta * 3.4))
	n.position += v.vit * delta
	n.position.y = maxf(n.position.y, 0.16)
	var file: Vector3 = v.vit
	if Vector2(file.x, file.z).length() > 0.05:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(file.x, file.z), 1.0 - exp(-delta * 5.0))
	Bestioles.bat_des_ailes(n, t)


## Au-dessus d'un massif, d'un pot ; sinon n'importe où.
func _une_fleur() -> Vector3:
	var l := s.meubles.filter(func(m: Meuble) -> bool: return m.ce.rayon in Coins.VERTS)
	if l.is_empty() or randf() < 0.2:
		return _au_hasard(randf_range(0.4, 1.1))
	var m: Meuble = l.pick_random()
	var c := m.position
	return Vector3(c.x, m.o.get("y", 0.0) + clampf(m.ce.taille[1], 0.25, 1.3) + 0.12, c.z)


# ---------------------------------------------------------------- l'oiseau


func _oiseau_vit(delta: float, jour: bool) -> void:
	_t += delta
	match _etat:
		LOIN:
			_attend -= delta
			if _attend < 0.0 and jour:
				_arrive()
		VIENT:
			var k := minf(_t / VOL, 1.0)
			_vole(_de, _vers, 1.0 - (1.0 - k) * (1.0 - k), 0.5)
			if k >= 1.0:
				_passe(POSE)
				_attend = randf_range(9.0, 26.0)
		POSE:
			Bestioles.ailes(_oiseau, _vie, 1.0)
			_tourne -= delta
			if _tourne < 0.0:  # il tourne la tête et le corps d'un coup sec
				_tourne = randf_range(0.7, 2.6)
				_oiseau.rotation.y += randf_range(-0.9, 0.9)
			_attend -= delta
			if _attend < 0.0 or not jour or _un_chat_est_la():
				_de = _oiseau.position
				var loin := (_de - Vector3(s.bornes.get_center().x, 0, 1.5)).normalized()
				_vers = _de + loin * 9.0 + Vector3(randf_range(-3, 3), 4.5, 0)
				_passe(PART)
		PART:
			var k := _t / (VOL * 1.3)
			_vole(_de, _vers, k * k * 0.5 + k * 0.5, 0.0)
			if k >= 1.0:
				_oiseau.visible = false
				_attend = randf_range(14.0, 40.0)
				_passe(LOIN)


func _passe(quoi: int) -> void:
	_etat = quoi
	_t = 0.0


func _arrive() -> void:
	_vers = _perchoir()
	_de = _vers + Vector3(randf_range(-4, 4), 3.4, -6.0)
	_oiseau.visible = true
	_passe(VIENT)


## Une mangeoire, un bain d'oiseaux ; sinon le dessus d'une clôture.
func _perchoir() -> Vector3:
	var l := s.meubles.filter(
		func(m: Meuble) -> bool:
			return m.visible and (m.ce.has("oiseau") or m.o.i == "bain_oiseaux")
	)
	if not l.is_empty() and randf() < 0.65:
		var m: Meuble = l.pick_random()
		return m.vers(Vector3(0, m.ce.coin[1] + m.ce.taille[1], 0))
	var k := randi() % 3
	var b := s.bouts(k)
	var haut: float = s.jardin.hauteurs(s)[k]
	return s.sur_le_mur(k, lerpf(b.x, b.y, randf_range(0.15, 0.85)), haut)


func _vole(de: Vector3, a: Vector3, k: float, creux: float) -> void:
	var avant := _oiseau.position
	_oiseau.position = de.lerp(a, k) - Vector3(0, sin(k * PI) * creux, 0)
	var d := _oiseau.position - avant
	if Vector2(d.x, d.z).length() > 0.001:
		_oiseau.rotation.y = atan2(d.x, d.z)
	Bestioles.ailes(_oiseau, _vie, 0.0)


func _un_chat_est_la() -> bool:
	for c in get_tree().get_nodes_in_group("chats"):
		var n := c as Node3D
		if n.is_visible_in_tree() and n.global_position.distance_to(_oiseau.position) < PEUR:
			return true
	return false


## Ce qu'un chat regarderait d'ici ; INF : rien ne bouge.
func a_voir(ici: Vector3) -> Vector3:
	if visiteurs.la and randf() < 0.8:
		return visiteurs.a_voir()
	if _etat in [VIENT, POSE] and ici.distance_to(_oiseau.position) < 5.0:
		return _oiseau.position
	var pres := 2.6
	var la := Vector3.INF
	for v in _vols:
		var n: Node3D = v.n
		if n.visible and ici.distance_to(n.position) < pres:
			pres = ici.distance_to(n.position)
			la = n.position
	return la
