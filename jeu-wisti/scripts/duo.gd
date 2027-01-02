# gdlint: disable=max-public-methods
class_name Duo
extends Node
## Wisti et Bibou dans la même pièce. On s'occupe de l'un ; l'autre vit sa vie à côté. Ils se
## contournent, se laissent la place et se suivent des yeux. Ce qu'ils font ensemble : Copains.

signal change  ## on s'occupe maintenant de l'autre

const NOMS := {wisti = "Wisti", bibou = "Bibou"}
## Sa robe vient de ses vraies photos : hors du dépôt. Sans elle, Wisti vit seul, comme avant.
const ROBE := "res://prive/bibou_robe.png"
const PRES := 0.42  ## deux endroits plus proches que ça n'en font qu'un
const ATTEND := 6.0  ## il attend que l'autre lui laisse la place, puis il renonce (s)

static var ages := {}  ## leur âge, en mois
static var nom := "Wisti"  ## celui dont on s'occupe
static var seul := false  ## pour les essais qui ne regardent qu'un chat

var salon: Node3D
var chats: Array[Chat] = []
var copains := Copains.new(self)  ## ce qu'ils font ensemble

var _t_pousse := 0.0
var _t_detour := 0.0
var _t_place := 0.0
var _t_vue := 0.0  ## depuis quand il est assis entre toi et l'autre
var _avec_lui := 1.0  ## la vue de loin les garde tous les deux
var _regarde := [0.0, 0.0]  ## combien de temps chacun suit encore l'autre des yeux
var _t_oeil := [3.0, 5.0]
var _t_coince := [0.0, 0.0]  ## depuis quand chacun marche sans avancer
var _ou := [Vector3.ZERO, Vector3.ZERO]
var _reste := [Vector2.ZERO, Vector2.ZERO]  ## ce qu'il lui restait à faire, et depuis quand


func _init(s: Node3D) -> void:
	salon = s


static func possible() -> bool:
	return not seul and ResourceLoader.exists(ROBE)


## Un texte écrit pour Wisti, dit pour celui dont on s'occupe.
static func dit(mots: String) -> String:
	return mots.replace("Wisti", nom)


static func portrait(c: Chat) -> String:
	return portrait_de(c.qui)


## Sa tête à l'âge qu'il a.
static func portrait_de(qui: String) -> String:
	var nu := "portrait" if qui == "wisti" else "portrait_" + qui
	var a := nu + Croissance.portrait(ages.get(qui, Croissance.ADULTE))
	return a if ResourceLoader.exists("res://prive/%s.png" % a) else nu


## Ce qu'on écrira sous la photo.
func legende() -> String:
	var l := autre()
	if l and l.visible and l.position.distance_to(salon.chat.position) < 0.50:
		return "Wisti et Bibou, inséparables."
	return dit(Album.legende(salon.chat))


## Bibou arrive dans la pièce ; qui : celui dont on s'occupait la dernière fois.
func installe(qui: String) -> void:
	chats = [salon.chat]
	if possible():
		var b := Chat.new(salon.chat.lieux)
		b.qui = "bibou"
		salon.add_child(b)
		chats.append(b)
		for i in 2:
			chats[i].compagnon = chats[1 - i]
			chats[i].duo = self
		if qui == "bibou":
			salon.chat = b
		met(b, "couche", b.lieux.accessible(Lieux.autour(Vector3(0.62, 0, -0.50))), -0.35)
	grandit()
	nom = NOMS[salon.chat.qui]
	salon.add_child(self)


## Ils ont l'âge de cette partie : petits au début, un peu plus grands chaque jour.
func grandit() -> void:
	for c in chats:
		var mois: float = salon.partie.mois(c.qui)
		ages[c.qui] = mois
		if absf(mois - c.mois) > 0.001:
			Croissance.grandit(c, mois)


## Un jour de plus : ils ont un peu grandi. Un mois de plus, ça se fête.
func prend_un_jour() -> void:
	for c in chats:
		var avant := c.mois
		var apres: float = salon.partie.mois(c.qui)
		if int(apres + 0.001) == int(avant + 0.001) or avant >= Croissance.ADULTE:
			continue
		var mots := Croissance.fete(NOMS[c.qui], apres)
		salon.partie.note(mots.replace("\n", " "), "coeur", c.qui)
		salon.ui.message(mots)
	grandit()
	salon.piece.sans_personne()  # leur ombre aussi a grandi


func deux() -> bool:
	return chats.size() > 1


## Celui dont on ne s'occupe pas, ou rien.
func autre() -> Chat:
	return salon.chat.compagnon


## On s'occupe de celui-là maintenant.
func prend(c: Chat) -> void:
	var avant: Chat = salon.chat
	if c == null or c == avant:
		return
	avant.main_dessus = false
	if avant.ralenti.actif:
		avant.ralenti.arrete()
	salon.chat = c
	nom = NOMS[c.qui]
	salon.partie.qui = c.qui
	salon.objets.lie(c)
	salon.farces.reprend()
	change.emit()


## Le doigt se pose sur l'autre : c'est de lui qu'on veut s'occuper. S'ils sont l'un devant
## l'autre, c'est celui qu'on voit qui compte.
func vise(o: Vector3, d: Vector3) -> bool:
	var l := autre()
	if l == null or l.porter.actif or not l.visible:
		return false
	var lui := l.touche(o, d)
	if lui.is_empty():
		return false
	var ici: Dictionary = salon.chat.touche(o, d)
	return ici.is_empty() or o.distance_to(lui.point) < o.distance_to(ici.point)


# ---------------------------------------------------------------- chacun sa place


## Le sol qu'il occupe : des ronds (x, z, rayon). Rien s'il est sur un meuble ou dans tes mains.
static func place_prise(c: Chat) -> PackedVector3Array:
	var r := PackedVector3Array()
	if c.etage != Lieux.SOL or c.porter.actif or not c.visible:
		return r
	if c.allure.saut > 0.0:
		var la := c.allure.cible_du_saut()
		if la.is_finite():
			r.append(Vector3(la.x, la.z, 0.16))
		return r
	var large := 0.12 if c.etat in Chat.COUCHEES else 0.09
	for p: Vector3 in [c.position, c.croupe(), c.visage()]:
		r.append(Vector3(p.x, p.z, large))
	return r


## Ce qu'il doit contourner : l'autre, et ta vue, quand tu regardes l'autre de près.
func gene_pour(c: Chat) -> PackedVector3Array:
	if salon.promenade or c.compagnon == null:
		return PackedVector3Array()
	var r := place_prise(c.compagnon)
	if c != salon.chat and salon.ui.avec and not c.compagnon.porter.actif:
		r.append_array(_ta_vue())
	if salon.maison.balou:
		r.append_array(salon.maison.balou.place_prise())
	return r


## Le sol sous ton regard, de tes yeux jusqu'à celui que tu regardes.
func _ta_vue() -> PackedVector3Array:
	var r := PackedVector3Array()
	var oeil: Vector3 = salon.camera.global_position
	var lui: Vector3 = salon.chat.position
	for i in 5:
		var p := lui.lerp(oeil, 0.30 + 0.16 * i)
		r.append(Vector3(p.x, p.z, 0.09))
	return r


## Où il va, au bout de ce qu'il a décidé : {ou, etage}.
static func cible(c: Chat) -> Dictionary:
	var r := {ou = c.position, etage = c.etage}
	for e: Dictionary in [c._etape] + c._plan:
		if e.has("vers"):
			r.ou = e.vers
			r.etage = e.get("monte", e.get("etage", r.etage if e.fais == "va" else Lieux.SOL))
			if e.has("descend"):
				r.etage = Lieux.SOL
	return r


## Il n'a rien de mieux à faire, et toi non plus tu ne t'occupes pas de lui.
static func dispo(c: Chat) -> bool:
	return (
		c.automatique
		and not (c.porter.actif or c.cascade.actif() or c.folie.actif() or c.ralenti.actif)
		and not (c._attendu or c._joue() or c.va_au_bol() or c.mange() or c.main_dessus)
		and c._caresse < 0.05
		and c.allure.saut <= 0.0
		and c._etape.get("fais", "") not in ["farce", "saute", "scene"]
		and not Litiere.occupe(c)
	)


## Avant de se mettre en route : la place est-elle libre ? Sinon il attend, ou il va à côté.
func peut_aller(c: Chat) -> bool:
	var e := c._etape
	var l := c.compagnon
	if l and e.has("monte"):
		return l.etage != e.monte or _attend(c)
	if l == null or not e.has("vers") or e.has("nez") or c.etage != Lieux.SOL or salon.promenade:
		return true
	var p: Vector3 = e.vers
	var saute: Dictionary = c._plan[0] if not c._plan.is_empty() else {}
	var monte: bool = saute.get("fais", "") == "saute" or saute.has("monte")
	var la_haut: int = saute.get("etage", saute.get("monte", Lieux.SOL))
	if monte and la_haut != Lieux.SOL and l.etage == la_haut:
		return _attend(c)
	if Lieux.des_voisins(Vector2(p.x, p.z)) > Lieux.LARGEUR - 0.02:
		return true
	if monte or e.has("bol"):  # c'est là, et pas ailleurs
		return _attend(c)
	e.vers = c.lieux.accessible(p)
	if e.has("lieu"):  # il n'y est pas tout à fait : la vue reste comme elle est
		e.erase("lieu")
	return true


## Et avant de bondir : personne là où il va retomber.
func peut_sauter(c: Chat) -> bool:
	var e := c._etape
	var l := c.compagnon
	if salon.promenade or l == null or l.porter.actif or e.has("nez"):
		return true
	if e.etage != Lieux.SOL:
		return l.etage != e.etage or _attend(c)
	var p: Vector3 = e.vers
	return Lieux.des_voisins(Vector2(p.x, p.z)) > 0.09 or _attend(c)


func _attend(c: Chat) -> bool:
	var l := c.compagnon
	if _t_pousse < 0.0:
		_t_pousse = 3.0
		if dispo(l):
			ecarte(l, c._etape.get("vers", c.position))
	if c._t_etape > ATTEND:
		c.oublie()
		if c.etage == Lieux.SOL:
			c._plan.append(Envies.pose("assis", 1.1, 4.0))
	return false


## Il laisse la place : il descend de son meuble, ou il va s'asseoir un peu plus loin.
func ecarte(l: Chat, de: Vector3, loin := 0.62) -> void:
	l.oublie()
	if l.etat in Chat.PAR_COUCHE:
		l._plan.append(Envies.pose("couche", 1.1, 0.2))
	if l.etage != Lieux.SOL:
		var debut := l._plan
		l._plan = []
		l._descend()
		l._plan = debut + l._plan
	var but := _un_peu_plus_loin(l, de, loin)
	l._plan.append({fais = "va", vers = but, allure = 0.62, cap = vers(but, de)})
	l._plan.append(Envies.pose("assis", 1.2, randf_range(5.0, 9.0)))


## Un point libre à cette distance de quelque chose, au plus près de lui, et pas sous tes yeux.
func _un_peu_plus_loin(l: Chat, de: Vector3, loin: float) -> Vector3:
	var avant := Lieux.voisins
	Lieux.voisins = gene_pour(l)
	var mieux := l.position
	var note := INF
	for i in 12:
		var a := TAU * i / 12.0
		var p := de + Vector3(sin(a), 0, cos(a)) * loin
		var q := l.lieux.accessible(Vector3(p.x, 0, p.z))
		var trop := q.z - Lieux.bornes().end.y + 1.6
		if trop > 0.0 or q.distance_to(Vector3(de.x, 0, de.z)) < loin * 0.8:
			continue
		var n := q.distance_to(l.position) + randf() * 0.15 + 0.3 * maxf(trop + 0.4, 0.0)
		if n < note:
			note = n
			mieux = q
	Lieux.voisins = avant
	return mieux


static func vers(de: Vector3, vers: Vector3) -> float:
	return atan2(vers.x - de.x, vers.z - de.z)


# ---------------------------------------------------------------- à chaque image


func _process(delta: float) -> void:
	if not deux() or salon.promenade or not autre().visible:
		Lieux.voisins = PackedVector3Array()
		return
	copains.maj(delta)
	_t_pousse -= delta
	_t_detour -= delta
	_t_place -= delta
	var l := autre()
	l.relache(delta)
	_se_croisent()
	_se_decoince(delta)
	_laisse_la_place(l, delta)
	for i in 2:
		_suit_des_yeux(i, delta)
	Lieux.voisins = gene_pour(salon.chat)  # tout ce qui suit s'occupe de celui-là


## L'un marche vers l'autre : il fait un détour ; s'ils marchent tous les deux, l'un s'arrête.
func _se_croisent() -> void:
	if _t_detour > 0.0:
		return
	# celui qui court, puis celui qu'on regarde, passe d'abord
	var a: Chat = salon.chat
	var b := autre()
	if b.allure.vitesse > maxf(a.allure.vitesse, 1.2):
		a = autre()
		b = salon.chat
	for c: Chat in [b, a]:
		var l := c.compagnon
		if (
			c.etat != "marche"
			or c.etage != Lieux.SOL
			or c.allure.vitesse < 0.12
			or c._etape.has("nez")
			or c.allure.en_halte()
		):
			continue
		var devant := c.position + c.global_basis.z * (0.26 + 0.45 * c.allure.vitesse)
		Lieux.voisins = place_prise(l)
		var libre := Lieux.des_voisins(Vector2(devant.x, devant.z))
		if libre > 0.12:
			continue
		var pareil := c.global_basis.z.dot(l.global_basis.z) > 0.5
		if c == b and l.etat == "marche" and l.allure.vitesse > 0.12:
			_t_detour = 0.4
			if not pareil or c.allure.vitesse > l.allure.vitesse:  # il lui cède le passage
				c.allure.halte(0.7 if not c._etape.has("court") else 0.3, false)
		else:
			_t_detour = 0.9
			Lieux.voisins = gene_pour(c)
			c.contourne()
		return


## Il marche et n'avance plus : il cherche un autre chemin, puis il y renonce et s'assoit.
func _se_decoince(delta: float) -> void:
	for i in chats.size():
		var c := chats[i]
		if c.etat != "marche" or c.etage != Lieux.SOL or not c.allure.en_route():
			_ou[i] = c.position
			_t_coince[i] = 0.0
			_reste[i] = Vector2(INF, 0.0)
			continue
		if c.allure.en_halte():
			continue
		_reste[i].y += delta
		if _reste[i].y > 8.0:  # il va et vient sans se rapprocher
			var fait: float = _reste[i].x - c.allure.reste()
			_reste[i] = Vector2(c.allure.reste(), 0.0)
			if fait < 0.3:
				_renonce(c)
				continue
		if c.position.distance_to(_ou[i]) > 0.22:
			_ou[i] = c.position
			_t_coince[i] = 0.0
			continue
		var avant: float = _t_coince[i]
		_t_coince[i] += delta
		if avant < 3.0 and _t_coince[i] >= 3.0:
			c.contourne()
		elif _t_coince[i] > 6.0:
			_t_coince[i] = 0.0
			_renonce(c)


func _renonce(c: Chat) -> void:
	c.oublie()
	c.allure.stoppe()
	c._plan.append(Envies.pose("assis", 1.1, 3.0))


## Tu joues avec l'un : l'autre s'assoit un peu plus loin et regarde. Et il ne reste pas assis
## entre toi et celui dont tu t'occupes.
func _laisse_la_place(l: Chat, delta: float) -> void:
	var c: Chat = salon.chat
	if l.etage != Lieux.SOL or not dispo(l):
		_t_vue = 0.0
		return
	var ou := c.position
	var gene := false
	if c._joue():
		ou = Vector3(c.plumeau.x, 0, c.plumeau.z)
		suit_des_yeux(l, 1.0)
		gene = l.position.distance_to(ou) < 0.52 or l.position.distance_to(c.position) < 0.40
	elif salon.ui.avec and l.etat != "marche" and not c.porter.actif:
		var d := INF
		for v in _ta_vue():
			d = minf(d, Vector2(l.position.x - v.x, l.position.z - v.y).length())
		_t_vue = _t_vue + delta if d < 0.20 else 0.0
		gene = _t_vue > 1.2
	if not gene or _t_place > 0.0 or l.etat in Chat.DORMEUSES or l.etat == "marche":
		return
	_t_place = 3.0
	_t_vue = 0.0
	ecarte(l, ou, 0.85 if c._joue() else 0.55)
	if c._joue():
		l._plan[-1].dure = 14.0


## Il ne quitte plus l'autre des yeux, pendant ce temps.
func suit_des_yeux(c: Chat, dure: float) -> void:
	var i := chats.find(c)
	_regarde[i] = maxf(_regarde[i], dure)


## Un chat qui passe, ça se suit des yeux.
func _suit_des_yeux(i: int, delta: float) -> void:
	var c := chats[i]
	var l := c.compagnon
	_t_oeil[i] -= delta
	_regarde[i] -= delta
	var loin := c.position.distance_to(l.position)
	if _t_oeil[i] < 0.0:
		_t_oeil[i] = randf_range(3.0, 7.0)
		var bouge := l.allure.vitesse > 0.2 or l.allure.saut > 0.0 or l._joue()
		var envie := (0.7 if bouge else 0.22) * (0.45 if c == salon.chat and salon.ui.avec else 1.0)
		if loin < 2.2 and randf() < envie:
			_regarde[i] = maxf(_regarde[i], randf_range(1.2, 3.0))
	if _regarde[i] <= 0.0 or c._joue() or c._etape.get("fais", "") == "farce":
		return
	var la := l.visage()
	var face := absf(angle_difference(c.rotation.y, vers(c.position, la)))
	if face < 1.9:  # il ne se dévisse pas la tête
		c._regard_libre = la
		c._t_regard = 0.25


# ---------------------------------------------------------------- la vue


## De loin, elle les cadre tous les deux s'ils sont assez près l'un de l'autre.
func cadre(but: Vector3, loin: float) -> Vector3:
	var l := autre()
	if l == null or not l.visible or salon.chat.porter.actif:
		_avec_lui = 0.0
		return but
	var ecart: Vector3 = (l.position - salon.chat.position) * Vector3(1, 0, 1)
	var veut := 1.0 - smoothstep(1.15, 1.6, ecart.length())
	_avec_lui = move_toward(_avec_lui, veut, get_process_delta_time() * 0.5)
	return but + ecart * 0.5 * smoothstep(0.0, 1.0, _avec_lui) * loin


## Jusqu'où reculer pour les voir tous les deux en entier.
func points_a_voir() -> PackedVector3Array:
	if _avec_lui < 0.05:
		return PackedVector3Array()
	var l := autre()
	return PackedVector3Array([l.visage(), l.croupe()])


func avec_lui() -> float:
	return smoothstep(0.0, 1.0, _avec_lui)


# ---------------------------------------------------------------- les grands moments


## La lumière a changé : ce qu'ils reflètent, et la taille de leurs pupilles.
func reflete(piece: Piece) -> void:
	for c in chats:
		var noir := piece.eteint
		c.penombre = Heure.PUPILLES.noire if noir else Heure.selon(Heure.PUPILLES)
		Robe.brille(c, 1.0 if noir else 0.0)
		Robe.adapte(c, Heure.ADAPTE.noire if noir else Heure.selon(Heure.ADAPTE))


## Le pose là, tout de suite, dans cette posture.
static func met(c: Chat, etat: String, ou: Vector3, cap: float, etage := Lieux.SOL) -> void:
	if c.cascade.actif():
		c.cascade.arrete()
	if c.allure.pantin.actif and not c.porter.actif:
		c.allure.pantin.fini()  # sinon son corps continuerait de tomber, pour rien
	c.oublie()
	c.etat = etat
	c.etage = etage
	c.endroit = ""
	c.place(ou, cap)


## Le titre : ils sont là tous les deux, l'un contre l'autre au soleil.
func pose_pour_le_titre(ou: Vector3, cap: float) -> void:
	var l := autre()
	if l == null:
		return
	l.automatique = false
	var cote := 1.0 if l.qui == "bibou" else -1.0
	var pres := 0.36 * (l.taille + l.compagnon.taille) * 0.5
	var la := ou + Vector3(cos(cap), 0, -sin(cap)) * pres * cote + Vector3(0, 0, -0.03)
	met(l, "couche", l.lieux.accessible(la), cap - 0.30 * cote)
	l._regard_libre = Vector3.INF
	l._t_regard = 6.0


## Le jeu commence : l'autre était installé un peu plus loin, et il vient dire bonjour aussi.
func commence() -> void:
	var l := autre()
	if l == null:
		return
	l.automatique = true
	l._plan = [{fais = "reste", dure = randf_range(5.0, 9.0)}]


## On sort avec l'un : l'autre garde la maison.
func garde_la_maison(oui: bool) -> void:
	var l := autre()
	if l == null:
		return
	l.visible = not oui
	l.process_mode = PROCESS_MODE_DISABLED if oui else PROCESS_MODE_INHERIT
	if oui:
		return
	# il a fait la sieste dans le fauteuil ; il se réveille, et vient le renifler
	l.lieux = salon.chat.lieux
	var f := Lieux.tire("fauteuil")
	if f.is_empty():
		f = Lieux.endroit("soleil")
	met(l, "rond", f.get("contre", f.ou), f.cap - 1.2, f.etage)
	l.energie = 0.9
	l._plan = [{fais = "reste", dure = 3.0, guette = 40.0}]
	salon.chat._plan.append(Envies.pose("assis", 1.2, 9.0))
	copains.bientot("salue")
