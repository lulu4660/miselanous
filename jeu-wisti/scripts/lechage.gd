class_name Lechage
extends RefCounted
## L'un fait la toilette de l'autre : il s'installe tout contre lui, lui lèche la joue, le cou, le
## dessus du crâne ; l'autre ferme les yeux et ronronne. Souvent, il lui rend la pareille.

const COUPS := 1.55  ## coups de langue par seconde
const PRES := 0.245  ## du milieu de son corps à sa langue, assis (m)
const EPAIS := [0.056, 0.060, 0.030]  ## de cet endroit-là à sa peau (m)
const POSES := ["assis", "couche", "pain", "allonge"]

var c: Chat
var l: Chat
var duo: Duo

var _t := 0.0
var _dure := 0.0
var _t_ou := 0.0
var _ou := 0  ## quelle partie de l'autre il lèche


func _init(qui: Chat, d: Duo) -> void:
	c = qui
	l = qui.compagnon
	duo = d
	_dure = randf_range(7.0, 12.0)


## Où se mettre, et tourné vers quoi : {ou, cap}, ou vide si un meuble gêne.
static func place(c: Chat, l: Chat) -> Dictionary:
	if l.etat not in POSES or l.etage != Lieux.SOL:
		return {}
	var vise := _cible(l, 0)
	var loin := PRES * c.taille + 0.035 * l.taille
	var mieux := {}
	for a: float in [1.35, -1.35, 1.75, -1.75, 2.15, -2.15]:
		var cap := l.rotation.y + a
		var d := Vector3(sin(cap), 0, cos(cap))
		var p := Vector3(vise.x, 0, vise.z) - d * loin
		if minf(_vide(p), _vide(p - d * 0.14)) < 0.14:
			continue
		if c.allure.solide.gene(c.allure, "debout", p, cap) > 0.03:
			continue
		var note := p.distance_to(c.position) + 0.10 * absf(absf(a) - 1.35)
		if mieux.is_empty() or note < mieux.note:
			mieux = {ou = p, cap = cap, note = note}
	return mieux


static func _vide(p: Vector3) -> float:
	return Lieux.meubles(Vector2(p.x, p.z))


## La joue, le cou, entre les deux oreilles.
static func _cible(l: Chat, ou: int) -> Vector3:
	match ou:
		1:
			return l._pres("cou2", Vector3(0, 0.035, 0))
		2:
			return l._pres("tete", Vector3(0, 0.050, -0.005))
	return l._pres("tete", Vector3(0, 0.020, 0.010))


func plan(vitesse: float) -> Array[Dictionary]:
	var la := place(c, l)
	if la.is_empty():
		return [Envies.pose("assis", 1.1, 3.0)]
	if Duo.dispo(l) and not l._etape.is_empty():  # l'autre ne bouge plus : il sait ce qui l'attend
		l._etape.dure = maxf(l._etape.get("dure", 0.0), l._t_etape + 26.0)
	duo.suit_des_yeux(l, 5.0)
	duo.suit_des_yeux(c, 6.0)
	var pose := Envies.pose("assis", 1.3, 0.3)
	pose.merge({la = la.ou, cap = la.cap})
	return [
		{
			fais = "va",
			vers = la.ou,
			allure = minf(vitesse, 0.55),
			cap = la.cap,
			queue = 1.0,
			nez = true
		},
		pose,
		{fais = "scene", de = leche, objet = self},
		Envies.pose("assis", 1.0, randf_range(1.0, 2.5)),
	]


## Chaque image, tant qu'il lèche ; vrai quand c'est fini.
func leche(delta: float) -> bool:
	_t += delta
	_t_ou -= delta
	var a := c.allure
	var vise := _cible(l, _ou)
	var loin := (vise - c.position) * Vector3(1, 0, 1)
	if l.etat not in POSES or l.porter.actif or loin.length() > 0.55 * c.taille + 0.08:
		return _finit(false)
	if _t_ou <= 0.0:
		_t_ou = randf_range(2.2, 4.0)
		_ou = randi() % 3
	if not a.gestes.occupe():
		a.gestes.fait("leche", minf(_dure - _t + 0.4, 9.0))
	# sa langue se pose vraiment sur l'autre : il se rapproche, se tourne, baisse la tête
	var museau := c._pres("tete", Vector3(0, -0.032, 0.108))
	var veut := atan2(loin.x, loin.z)
	a.cap += clampf(angle_difference(a.cap, veut), -0.5, 0.5) * minf(delta * 2.0, 1.0)
	var d := Vector3(sin(a.cap), 0, cos(a.cap))
	var manque: float = (vise - museau).dot(d) - EPAIS[_ou] * l.taille
	a.place += d * clampf(manque, -0.05, 0.05) * minf(delta * 2.5, 1.0)
	var haut := clampf((museau.y - vise.y) / (0.16 * c.taille), -1.0, 1.0)
	a.prise.penche = clampf(a.prise.penche + haut * delta * 1.6, 0.0, 1.0)
	a.gestes.plus_bas = clampf(
		a.gestes.plus_bas + (haut if a.prise.penche >= 1.0 or haut < 0.0 else 0.0) * delta * 1.6,
		0.0,
		1.0
	)
	# et l'autre se laisse faire
	l.plaisir = move_toward(l.plaisir, 0.75, delta * 0.4)
	l._regard_libre = Vector3.INF
	l.vivant.pousse = l.vivant.pousse.lerp(
		Vector2(0, 0.05 * sin(_t * TAU * COUPS)), 1.0 - exp(-delta * 9.0)
	)
	if l._etape.has("dure") and Duo.dispo(l):
		l._etape.dure = maxf(l._etape.dure, l._t_etape + 1.5)
	return _finit(true) if _t > _dure else false


func _finit(bien: bool) -> bool:
	c.allure.prise.penche = 0.0
	c.allure.gestes.arrete()
	if bien:
		if Duo.dispo(l) and randf() < 0.45:  # chacun son tour
			c._plan.append(Envies.pose("assis" if randf() < 0.4 else "couche", 1.3, 18.0))
			var rend := Lechage.new(l, duo)
			l.oublie()
			l._plan = rend.plan(0.4)
		elif randf() < 0.6:  # puis il s'installe là, contre lui
			c._plan.append(Envies.pose("couche", 1.4, randf_range(2.0, 6.0)))
			c._plan.append(Envies.pose("pain", 1.7, randf_range(18, 34)))
	return true
