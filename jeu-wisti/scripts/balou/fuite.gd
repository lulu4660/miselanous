class_name Fuite
extends RefCounted
## Les chats ont peur de Balou. Au jardin, ils rentrent ventre à terre par la chatière ; à la
## maison, le dos rond et le poil dressé, ils vont se tapir loin de la fenêtre.

const VENTRE_A_TERRE := 2.7  ## m/s
const PASSE := 1.5  ## à cette vitesse à travers le battant

var allees: Allees
var salon: Node3D
var caches: Array[Chat] = []  ## rentrés, à l'abri de l'autre côté du mur

var _t := 0.0
var _souffle := 0.0


func _init(a: Allees) -> void:
	allees = a
	salon = a.salon


## Ceux qu'on voit encore et qui ne sont pas à l'abri.
func dehors() -> Array[Chat]:
	var l: Array[Chat] = []
	for c: Chat in salon.duo.chats:
		if c.visible and not c.porter.actif and c.etage == Lieux.SOL:
			l.append(c)
	return l


## Un aboiement : ils se figent, les yeux vers la clôture.
func dresse_l_oreille(ou: Vector3) -> void:
	for c: Chat in salon.duo.chats:
		if c.visible and not c.attention.dort():
			c.attention.guette(ou, 3.0, true)


# ---------------------------------------------------------------- au jardin


## Chaque image tant qu'il est là : celui qui n'est pas encore rentré court vers la chatière.
func rentrez(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	allees.panique = true
	var t := Sorties.la_chatiere(allees.maison.foyer.ici())
	for c: Chat in salon.duo.chats:
		if not c.visible or not _prenable(c):
			continue
		if _en_fuite(c):
			_passe_au_large(c)
			continue
		if t.is_empty():
			_se_tapit(c, allees.maison.balou.corps.position)
		else:
			_file(c, t)


## Balou lui barre la route : il file de l'autre côté.
func _passe_au_large(c: Chat) -> void:
	if c.etat != "marche" or c.etage != Lieux.SOL or c.allure.vitesse < 0.3:
		return
	var b: PackedVector3Array = allees.maison.balou.place_prise()
	var nez := c.position + c.global_basis.z * (0.25 + 0.30 * c.allure.vitesse)
	for v in b:
		if Vector2(nez.x - v.x, nez.z - v.y).length() < v.z + 0.18:
			Lieux.voisins = salon.duo.gene_pour(c)
			c.contourne()
			return


func _prenable(c: Chat) -> bool:
	return not (c.porter.actif or c.cascade.actif() or c.allure.saut > 0.0 or c == allees._qui)


static func _en_fuite(c: Chat) -> bool:
	return ([c._etape] + c._plan).any(func(e: Dictionary) -> bool: return e.has("fuite"))


func _file(c: Chat, t: Dictionary) -> void:
	var s: Salle = salon.piece.salle
	var n: Vector3 = Salle.VERS[int(t.m)]
	var haut := c.etage != Lieux.SOL
	var suite := _debout(c)
	if haut:
		suite.append_array(Envies.descend(c.etage))
	var ou := c.lieux.accessible(Sorties.devant(s, t, 0.42))
	suite.append(
		{
			fais = "va",
			vers = ou,
			allure = VENTRE_A_TERRE,
			cap = atan2(-n.x, -n.z),
			avant = 0.0,
			emoi = 1.0,
			dure = 6.0,
			queue = 0.2
		}
	)
	suite.append({fais = "farce", de = allees._traverse.bind(c, 1.0, t)})
	_decide(c, suite)


func _debout(c: Chat) -> Array[Dictionary]:
	c.attention.arriere = 1.0  # les oreilles couchées
	c.energie = 1.0
	c.allure.gestes.fait("sursaut", 0.5)
	if c.etat in Chat.PAR_COUCHE:
		return [Envies.pose("couche", 0.35, 0.05)]
	return [Envies.pose("tapi", 0.14, 0.10)]


func _decide(c: Chat, suite: Array[Dictionary]) -> void:
	c.oublie()
	for e in suite:
		e.fuite = true
	c._plan.append_array(suite)


## Il est passé : on ne le voit plus, mais il est toujours des nôtres.
func a_l_abri(c: Chat) -> void:
	c.allure.stoppe()
	c.oublie()
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED
	salon.piece.sans_lui(allees.tous.find(c))
	if c not in caches:
		caches.append(c)


## Le calme est revenu : l'un après l'autre, ils repassent le nez dehors.
func ressort() -> Chat:
	allees.panique = false
	if caches.is_empty() or allees.en_travers():
		return null
	var c: Chat = caches.pop_front()
	allees.revient(c)
	return c


## Tout de suite, sans attendre : on change de pièce, ou on range tout.
func tous_la() -> void:
	allees.panique = false
	for c in caches:
		c.visible = true
		c.process_mode = Node.PROCESS_MODE_INHERIT
	caches.clear()


# ---------------------------------------------------------------- à la maison


## Le nez contre la vitre, il les regarde : dos rond, puis chacun sa cachette.
func cachez_vous(delta: float, ou: Vector3) -> void:
	_t -= delta
	_souffle -= delta
	if _t > 0.0:
		return
	_t = 0.3
	for c: Chat in salon.duo.chats:
		if not c.visible or not _prenable(c) or c == salon.chat and salon.ui.avec:
			continue
		if c.etage != Lieux.SOL:  # là-haut, il ne risque rien : il le toise
			c._regard_libre = ou
			c._t_regard = 0.5
		elif not _en_fuite(c):
			_se_tapit(c, ou)
		if c.etat in ["tapi", "campe", "assis"]:
			c._regard_libre = ou
			c._t_regard = 0.5


func _se_tapit(c: Chat, de: Vector3) -> void:
	var suite := _debout(c)
	var vu := Chat._cap(c.position, de)
	if c.position.distance_to(de) < 3.4 and absf(angle_difference(c.rotation.y, vu)) < 1.2:
		var rond := Envies.campe(1.3)
		rond.emoi = 1.0
		rond.fondu = 0.3
		suite.append(rond)
		if _souffle <= 0.0:
			_souffle = 6.0
			Bruitages.joue("feule", 0.55, 1.15 / c.taille)
	var la := _cachette(c, de)
	if la.distance_to(c.position) > 0.5:
		suite.append(
			{
				fais = "va",
				vers = la,
				allure = 2.1,
				cap = Chat._cap(la, de),
				avant = 0.0,
				emoi = 1.0,
				dure = 3.0
			}
		)
	suite.append(Envies.pose("tapi", 0.35, randf_range(7.0, 11.0)))
	suite.append(Envies.pose("assis", 1.0, randf_range(4.0, 8.0)))
	_decide(c, suite)


## Loin de lui, et tout près d'un meuble ou d'un mur.
func _cachette(c: Chat, de: Vector3) -> Vector3:
	var r: Rect2 = salon.piece.salle.bornes.grow(-0.35)
	var mieux := c.position
	var note := -INF
	for i in 26:
		var p := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
		var air := Lieux.meubles(p)
		if air < 0.15 or not Lieux.on_y_va(p):
			continue
		var q := Vector3(p.x, 0, p.y)
		var n := q.distance_to(de) - 1.6 * absf(air - 0.2) - 0.25 * q.distance_to(c.position)
		if c.compagnon and c.compagnon.visible:
			n -= 2.0 * maxf(0.6 - q.distance_to(c.compagnon.position), 0.0)
		if n > note:
			note = n
			mieux = q
	return c.lieux.accessible(mieux)


## Il est parti : ils soufflent, et l'un va voir par la vitre si c'est bien vrai.
func respirez(vitre: Vector3) -> void:
	allees.panique = false
	var premier := true
	for c: Chat in salon.duo.chats:
		if not c.visible or not _prenable(c) or c == salon.chat and salon.ui.avec:
			continue
		if not _en_fuite(c):
			continue
		c.oublie()
		c._plan.append(Envies.pose("assis", 1.1, randf_range(2.0, 4.0)))
		if premier and vitre.is_finite():
			var ou := c.lieux.accessible(vitre)
			var cap := Chat._cap(ou, vitre + (vitre - Lieux.centre()))
			c._plan.append({fais = "va", vers = ou, allure = 0.42, cap = cap})
			c._plan.append(Envies.pose("assis", 1.0, 7.0))
		else:
			c._plan.append_array(Envies.toilette())
		premier = false
