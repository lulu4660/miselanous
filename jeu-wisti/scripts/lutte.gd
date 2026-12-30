class_name Lutte
extends RefCounted
## Une bagarre pour rire. L'un bondit, l'autre se renverse sur le dos : on s'attrape, on mordille
## sans serrer, on pédale des pattes arrière. Puis ils se lâchent, se regardent... et c'est au tour
## de l'autre d'avoir le dessus. Les griffes restent rentrées, et personne ne crie.

const DESSUS := 0.305  ## du milieu de celui du dessus à son museau (m)
const POITRINE := Vector3(0, 0.0, 0.215)  ## ce qu'il vise sur l'autre, renversé (repère de l'autre)

var haut: Chat
var bas: Chat
var duo: Duo

var _manche := 0  ## combien de fois ils se sont déjà renversés
var _manches := 2
var _t := 0.0
var _dure := 5.0
var _coup := [0.0, 0.0]  ## où en est chaque patte de celui du dessus
var _finie := false


func _init(qui: Chat, d: Duo) -> void:
	haut = qui
	bas = qui.compagnon
	duo = d
	_manches = randi_range(2, 3)


## Du côté de l'autre où il y a la place : {ou, cap}, ou vide.
static func place(c: Chat, l: Chat) -> Dictionary:
	var vise := l.position + l.global_basis * POITRINE * l.taille
	var mieux := {}
	for a: float in [1.45, -1.45, 1.05, -1.05, 1.9, -1.9]:
		var cap := l.rotation.y + a
		var d := Vector3(sin(cap), 0, cos(cap))
		var p := vise - d * DESSUS * c.taille
		p.y = 0.0
		var vide := minf(
			Lieux.meubles(Vector2(p.x, p.z)),
			Lieux.meubles(Vector2(p.x - d.x * 0.2, p.z - d.z * 0.2))
		)
		if vide < 0.14 or c.allure.solide.gene(c.allure, "debout", p, cap) > 0.03:
			continue
		var note := p.distance_to(c.position)
		if mieux.is_empty() or note < mieux.note:
			mieux = {ou = p, cap = cap, note = note}
	return mieux


## L'attaque : il s'approche, se ramasse, et saute dessus. guet : il a rampé de loin.
func plan(guet := false) -> Array[Dictionary]:
	var la := place(haut, bas)
	if la.is_empty():
		_finie = true
		return [Envies.pose("assis", 1.0, 3.0)]
	var d := Vector3(sin(la.cap), 0, cos(la.cap))
	var elan: float = haut.position.distance_to(la.ou)
	var suite: Array[Dictionary] = []
	var de: Vector3 = la.ou - d * 0.42 * haut.taille
	var peut := Lieux.meubles(Vector2(de.x, de.z)) > Lieux.LARGEUR
	if peut and elan > 0.35:
		suite.append(
			{fais = "va", vers = de, allure = 0.5 if guet else 1.0, cap = la.cap, nez = true}
		)
		var affut := Envies.pose("tapi", 0.35, randf_range(0.5, 1.1))
		affut.fretille = true
		suite.append(affut)
		suite.append(
			{fais = "saute", vers = la.ou, etage = Lieux.SOL, cap = la.cap, vite = true, nez = true}
		)
	else:
		suite.append({fais = "va", vers = la.ou, allure = 0.8, cap = la.cap, nez = true})
	suite.append({fais = "scene", de = dessus, objet = self})
	bas.oublie()
	bas.allure.stoppe()
	bas._plan = [{fais = "scene", de = dessous, objet = self}]
	duo.suit_des_yeux(haut, 8.0)
	duo.suit_des_yeux(bas, 8.0)
	for c: Chat in [haut, bas]:
		c.excitation = maxf(c.excitation, 0.8)
	return suite


func _y_sont() -> bool:
	return (
		not _finie
		and haut._etape.get("objet", null) == self
		and bas._etape.get("objet", null) == self
		and not (haut.porter.actif or bas.porter.actif)
	)


## Celui du dessous attend, voit l'autre arriver, et se renverse sur le dos, les quatre pattes en
## l'air.
func dessous(delta: float) -> bool:
	var c := bas
	var a := c.allure
	if _finie or haut.porter.actif or haut.cascade.actif() or c.etage != haut.etage:
		return _lache(c)
	if (haut._etape.is_empty() and haut._plan.is_empty()) or c._t_etape > 40.0:
		return _lache(c)
	c.attention.arriere = 0.9
	c.excitation = maxf(c.excitation, 0.6)
	var d := c.position.distance_to(haut.position)
	var vient: bool = haut._etape.get("objet", null) == self or haut.allure.saut > 0.0
	if c.etat != "ventre":
		if c.etat in ["marche", "debout", "campe", "assis", "tapi", "renifle"]:
			if a.vitesse < 0.1 and vient and d < 0.75:
				c.va("couche", 0.30)
		elif c.etat != "couche":
			c.va("couche", 0.5)
		elif a.progres > 0.85 and vient:
			c.va("ventre", 0.62)
		return _lache(c) if not vient and c._t_etape > 5.0 else false  # l'autre a la tête ailleurs
	if a.progres < 0.55 or not _y_sont():
		return false
	# il l'attrape par les joues, et pédale
	var p := a.prise
	var tete := haut._pres("tete", Vector3(0, -0.012, 0.050))
	var travers := c.global_basis.x
	p.pli = 38.0
	for i in 2:  # sur le dos, sa gauche passe de l'autre côté
		var s := 2.0 * i - 1.0
		var ici := tete + travers * s * 0.052 * haut.taille + Vector3(0, -0.02, 0)
		ici += Vector3(0, 0.022, 0) * maxf(sin(_t * 7.0 + 2.6 * i), 0.0)
		p.vise(i, ici, (travers * s + Vector3(0, -0.3, 0)).normalized(), 26.0)
	var rue := smoothstep(-0.1, 0.25, Foulee.hasard(_t * 0.8, 91.0))
	p.pedale = move_toward(p.pedale, rue if _t > 0.8 else 0.0, delta * 3.0)
	a.gestes.serre = 0.55 * maxf(sin(_t * 8.0), 0.0)
	c.allure.choc(Vector3(0.10 * sin(_t * 5.3), 0, 0) * delta * 10.0)
	return false


## Celui du dessus : penché sur l'autre, il mordille et donne des coups de patte, l'une après
## l'autre, en se balançant.
func dessus(delta: float) -> bool:
	var c := haut
	var a := c.allure
	if _finie or bas.porter.actif or bas._etape.get("objet", null) != self:
		return _lache(c)
	c.attention.arriere = 0.8
	c.excitation = maxf(c.excitation, 0.6)
	if c.etat != "joue" and a.vitesse < 0.12:
		c.va("joue", 0.35)
	var vise := bas.position + bas.global_basis * POITRINE * bas.taille
	var loin := (vise - c.position) * Vector3(1, 0, 1)
	if loin.length() > 0.75:
		return _lache(c)
	if bas.etat != "ventre" or bas.allure.progres < 0.6:
		if c._t_etape > 5.0:
			return _lache(c)
		return false
	_t += delta
	a.cap += clampf(angle_difference(a.cap, atan2(loin.x, loin.z)), -1.0, 1.0) * delta * 4.0
	var d := Vector3(sin(a.cap), 0, cos(a.cap))
	var va := loin.length() - DESSUS * c.taille + 0.018 * sin(_t * 3.1)
	a.place += d * clampf(va, -0.06, 0.06) * minf(delta * 4.0, 1.0)
	var p := a.prise
	var museau := c._pres("tete", Vector3(0, -0.032, 0.108))
	var gorge := bas._pres("cou1", Vector3.ZERO) + Vector3(0, 0.075, 0) * bas.taille
	p.penche = clampf(
		p.penche + clampf((museau.y - gorge.y) * 9.0, -1.0, 1.0) * delta * 2.4, 0.0, 1.0
	)
	a.gestes.serre = 0.5 * maxf(sin(_t * 6.7 + 1.0), 0.0) * smoothstep(0.3, 0.8, _t)
	_frappe(delta)
	if _t > _dure:
		_se_lachent()
		return true
	return false


## Une patte se lève, retombe sur l'épaule de l'autre, se repose ; puis l'autre patte.
func _frappe(delta: float) -> void:
	var p := haut.allure.prise
	p.pli = 20.0
	for k in 2:
		_coup[k] -= delta
		if _coup[k] <= 0.0 and _coup[1 - k] < 0.9:
			_coup[k] = randf_range(1.3, 2.4)
		var u: float = 1.0 - _coup[k] / 0.85
		if u < 0.0 or u > 1.0:
			p.lache(k)
			continue
		var s := 1.0 - 2.0 * k
		var x := haut.global_basis.x
		var la := bas._pres("dos4", Vector3.ZERO) + Vector3(0, 0.105, 0) * bas.taille
		la += x * s * 0.045 * haut.taille
		var arme := la + Vector3(0, 0.055, 0) + x * s * 0.03
		var ici := arme.lerp(la, smoothstep(0.25, 0.45, u))
		p.vise(k, ici, (Vector3.UP + x * s * 0.4).normalized(), 26.0)
		if u > 0.42 and u - delta / 0.85 <= 0.42:
			bas.allure.choc((la - haut.position).normalized() * 0.35)
			Attention.bruit(la, 0.12, "lutte", haut)


## Ils se lâchent d'un coup et se regardent. On recommence, ou l'un file et l'autre court après.
func _se_lachent() -> void:
	_manche += 1
	_t = 0.0
	_lache(haut)
	_lache(bas)
	var a := haut
	var b := bas
	b.oublie()
	a._plan.clear()
	var d := (a.position - b.position) * Vector3(1, 0, 1)
	var souffle := randf_range(0.6, 1.6)
	b._plan = [Envies.pose("couche", 0.55, 0.05), Envies.pose("tapi", 0.5, souffle)]
	if _manche >= _manches or not Duo.dispo(b):
		_finie = true
		_se_calment(a, b)
		return
	# les rôles changent
	haut = b
	bas = a
	_dure = randf_range(3.5, 6.0)
	var recul := a.lieux.accessible(a.position + d.normalized() * 0.32 * a.taille)
	a._plan = [
		{fais = "va", vers = recul, allure = 0.9, cap = Duo.vers(recul, b.position), nez = true},
		Envies.pose("tapi", 0.4, souffle + 0.7),
		{fais = "scene", de = dessous, objet = self},
	]
	b._plan.append({fais = "scene", de = _repart, objet = self})


## Il a repris son souffle : à lui de sauter.
func _repart(_delta: float) -> bool:
	if _finie or bas.porter.actif:
		return true
	if bas.allure.vitesse > 0.1 and haut._t_etape < 4.0:
		return false
	var suite := plan()
	haut._plan = suite
	return true


func _se_calment(a: Chat, b: Chat) -> void:
	if randf() < 0.45 and duo.copains.peut_courir(a):
		b._plan.clear()
		a._plan = duo.copains.court(a)
		return
	var ou := a.lieux.accessible(a.position + (a.position - b.position).normalized() * 0.35)
	a._plan = [
		{fais = "va", vers = ou, allure = 0.6, ebroue = true, nez = true},
		Envies.pose("assis", 1.1, randf_range(2.0, 4.0)),
	]
	a._plan.append_array(Envies.toilette())
	b._plan.append(Envies.pose("assis", 0.9, randf_range(1.5, 3.0)))
	b._plan[-1].geste = {quoi = "ebroue", dure = 0.7, sens = 1.0}
	b._plan.append_array(Envies.toilette())


func _lache(c: Chat) -> bool:
	c.allure.prise.lache()
	c.allure.prise.pedale = 0.0
	c.allure.prise.penche = 0.0
	c.allure.gestes.serre = 0.0
	return true
