class_name Sorties
extends Node
## Entre la maison et le jardin. On touche une porte ou une porte-fenêtre : ils y courent, et on
## passe avec eux. De temps en temps, l'un d'eux s'assoit devant et demande.

const PRES := 0.75  ## à cette distance du seuil, il est arrivé (m)
const PATIENCE := 5.0  ## au-delà, on passe quand même (s)
const REDEMANDE := 100.0

var salon: Node3D
var maison: Maisonnee

var _vers := -1  ## la pièce où l'on va
var _seuil := Vector3.ZERO
var _t := 0.0
var _dit := -60.0  ## quand il a demandé pour la dernière fois
var _vie := 0.0


func _init(m: Maisonnee) -> void:
	maison = m
	salon = m.salon


## Peut-on passer par là ? Tout ce qui descend jusqu'au sol, et où tu tiens debout.
static func s_ouvre(t: Dictionary) -> bool:
	var ce := Meubles.fiche(t.i)
	return t.get("bas", ce.get("bas", 1.0)) < 0.06 and not ce.has("battant")


## La chatière de cette pièce ; {} : elle n'en a pas.
static func la_chatiere(p: Dictionary) -> Dictionary:
	for t: Dictionary in p.trous:
		if Meubles.fiche(t.i).has("battant"):
			return t
	return {}


## La première porte qui donne dehors ; {} : cette pièce n'en a pas.
static func la_porte(p: Dictionary) -> Dictionary:
	for t: Dictionary in p.trous:
		if s_ouvre(t) and not t.has("vers"):
			return t
	return {}


## Une pièce de la maison d'où l'on peut sortir (le jardin, lui, y est déjà).
static func a_une_porte(p: Dictionary) -> bool:
	return p.genre != Foyer.JARDIN and not la_porte(p).is_empty()


## Par terre devant cette porte, à cette distance du mur.
static func devant(s: Salle, t: Dictionary, loin: float) -> Vector3:
	var p := s.sur_le_mur(int(t.m), t.u, 0.0, loin)
	return Vector3(p.x, 0, p.z)


func au_jardin() -> bool:
	return maison.foyer.ici().genre == Foyer.JARDIN


## Le doigt a-t-il touché une porte ? Alors on y va.
func touche(p: Vector2) -> bool:
	var c: Camera3D = salon.camera
	var de := c.project_ray_origin(p)
	var dir := c.project_ray_normal(p)
	if salon.duo.chats.any(func(q: Chat) -> bool: return not q.touche(de, dir).is_empty()):
		return false
	var n := Poser.new(salon.piece.salle).sous(de, dir)
	if n == null or not n.has_meta("trou"):
		return false
	if Meubles.fiche(n.get_meta("trou").i).has("battant"):
		maison.allees.touchee()
		return true
	var t: Dictionary = n.get_meta("trou")
	if not s_ouvre(t):
		return false
	passe(t)
	return true


## Tout le monde dehors, ou tout le monde à la maison ; ou bien dans la pièce d'à côté.
func passe(t := {}) -> void:
	if _vers >= 0 or maison.amenage or salon.promenade or salon.ui.occupe():
		return
	var f := maison.foyer
	_vers = f.dernier if au_jardin() else f.rang(t.get("vers", Foyer.JARDIN))
	if _vers < 0:
		return
	if t.is_empty():
		t = la_porte(f.ici())
	salon.range_objet()
	salon.farces.range_tout()
	if salon.chat.porter.actif:
		salon.chat.porter.pose()
	_t = 0.0
	if t.is_empty():
		_t = PATIENCE
		return
	Bruits.joue("ouvre")
	_seuil = devant(salon.piece.salle, t, 0.30)
	for c: Chat in salon.duo.chats:
		c.appelle(Lieux.SOL, _seuil)


func _process(delta: float) -> void:
	_vie += delta
	if _vers < 0:
		_demande()
		return
	_t += delta
	if maison.amenage or salon.promenade:
		_vers = -1
		return
	var la: bool = salon.duo.chats.any(
		func(c: Chat) -> bool: return _plat(c.global_position).distance_to(_seuil) < PRES
	)
	if (la and _t > 0.4) or _t >= PATIENCE:
		var i := _vers
		_vers = -1
		maison.va_dans(i, true)


static func _plat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z)


## Assis devant la porte, il te le fait comprendre.
func _demande() -> void:
	if _vie - _dit < REDEMANDE or salon.promenade or maison.amenage or salon.ui.occupe():
		return
	for c: Chat in salon.duo.chats:
		if c.endroit == "porte" and c.etat == "assis":
			_dit = _vie
			c.miaule(true)
			var mots := "%s aimerait %s. Touche la porte !"
			mots %= [Duo.NOMS.get(c.qui, "Wisti"), "rentrer" if au_jardin() else "sortir"]
			salon.ui.bulle(mots, "rond_rentrer" if au_jardin() else "rond_jardin", 5.0)
			return
