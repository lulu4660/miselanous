class_name Cascade
extends RefCounted
## Quand il tombe, glisse ou culbute. Son corps physique décide de la chute ; lui ne fait que ce que
## fait un vrai chat : il se retourne en l'air, tend les pattes, amortit, et sinon il roule, se
## remet à l'endroit et se relève, l'air de rien.

signal heurt(force: float, ou: Vector3)  ## il vient de cogner quelque chose (0 à 1)
signal relevee(sorte: String)

enum { RIEN, VOL, RECOIT, ROULE, RETOURNE, REJOINT, ACCROCHE }

## Ces chutes-là commencent par terre : il ne peut pas se retourner en l'air. Il y reste (s).
const PAR_TERRE := {glissade = 0.35, culbute = 0.30, tournis = 1.3, dort = 0.9}
const DERAPE := 0.27  ## l'adhérence de son flanc quand il file en glissade
const GRIFFES := 900.0  ## plantées dans le tissu, elles portent tout son poids (m/s²)
const DEBOUT := 0.62  ## plus droit que ça, il se reçoit sur ses pattes
const MOU := {tonus = 1.5, pattes = 1.0, nuque = 2.2}
const EVEILLE := {tonus = 3.2, pattes = 2.4, nuque = 4.0}
const FERME := {tonus = 6.0, pattes = 5.5, nuque = 5.0}
## Et quand il se reçoit : ses pattes amortissent, sa nuque retient sa tête.
const PRET := {tonus = 9.0, pattes = 9.0, nuque = 12.0}

var chat: Chat
var phase := RIEN
var sorte := ""  ## ce qui lui arrive : lache, lance, glissade, culbute, rate, dort
var suite: Array[Dictionary] = []  ## ce qu'il fera, une fois debout
var reflexe := 1.0  ## 0 : il dort, il tombe comme un sac ; 1 : il se retourne aussitôt
var doux := false  ## on l'a lâché sans élan : il s'y attendait, ses pattes sont prêtes
var vers := Vector3.INF  ## on l'a lâché au-dessus de là : il s'y pose
var cap := 0.0
var fois := 0  ## combien de culbutes depuis que le jeu est ouvert

var _t := 0.0
var _depuis := 0.0
var _sol := 0.0
var _finit := "debout"
var _duree := 0.35
var _t_heurt := 0.0
var _affole := 0.0
var _tient_bon := 0.0
var _file := 0.0  ## au rideau : de combien il a glissé


func _init(c: Chat) -> void:
	chat = c


func actif() -> bool:
	return phase != RIEN


## Il perd pied. elan : la poussée (m/s) ; vrille : il tourne sur lui-même (radians par seconde).
func part(quoi: String, elan := Vector3.ZERO, vrille := Vector3.ZERO) -> void:
	var a := chat.allure
	var p := a.pantin
	sorte = quoi
	fois += 1
	if not p.actif:
		p.part(a.corps, a._ou, a.cap)
	p.prises.clear()
	p.rappel = 0.0
	if elan != Vector3.ZERO or vrille != Vector3.ZERO:
		p.pousse(elan, vrille)
	a.stoppe()
	a.saut = 0.0
	a.vitesse = 0.0
	a.queue_haute = 0.0
	a.porte = true
	a.libre = true
	a.prise.gigote = 0.0
	chat.jeu.arrete()
	chat.oublie()
	chat.etat = "chute"
	chat.endroit = ""
	cap = a.cap
	vers = Vector3.INF
	reflexe = 1.0
	doux = false
	suite = []
	_depuis = 0.0
	_affole = 0.0
	p.affole = 0.0
	p.allege = 0.0
	p.glisse = 1.0
	_passe(ROULE if PAR_TERRE.has(quoi) else VOL)


## Ses pattes avant s'accrochent au bord d'un meuble, celles de derrière pédalent.
## bord : un point du bord ; vide : de quel côté il tombe ; elan : ce qu'il lui reste de son saut.
func accroche(bord: Vector3, vide: Vector3, elan: float) -> void:
	part("manque")
	var a := chat.allure
	for m in Pantin.N:
		a.pantin.vit[m] *= elan
	for k in 2:
		var main := a.corps.repos(20 + 10 * k)
		var ici := a.pantin.ou(Pantin.MAIN + Pantin.COTE * k, main)
		var la := ici - vide * ((ici - bord).dot(vide) + 0.02 * chat.taille)
		la.y = bord.y + 0.018 * chat.taille
		a.pantin.tient(Pantin.MAIN + Pantin.COTE * k, main, la, 0.10)
	_tient_bon = randf_range(0.7, 1.4)
	Bruitages.joue("griffe", 0.8, 0.9)
	_passe(ACCROCHE)


## Au rideau : les griffes tiennent, le tissu file, et lui descend, très digne, jusqu'en bas.
## vide : le côté de la pièce.
func grimpe_au_rideau(ou: Vector3, vide: Vector3) -> void:
	part("rideau")
	var a := chat.allure
	for m in Pantin.N:
		a.pantin.vit[m] *= 0.15
	for k in 2:
		var main := a.corps.repos(20 + 10 * k)
		var la := ou + Vector3.UP.cross(vide) * (-0.045 + 0.09 * k) * chat.taille
		la.y += 0.035 * k * chat.taille
		a.pantin.tient(Pantin.MAIN + Pantin.COTE * k, main, la, 0.30).fort = GRIFFES
	a.pantin.allege = 0.55  # ses pattes de derrière s'agrippent aussi
	_tient_bon = randf_range(0.9, 1.5)
	_file = 0.0
	Bruitages.joue("griffe", 0.9, 0.85)
	_passe(ACCROCHE)


## Il descend par à-coups, au rythme des griffes qui lâchent et se raccrochent.
func _glisse_au_rideau(p: Pantin, dt: float) -> void:
	chat.allure.nom = "dresse"
	_muscles(p, {tonus = 4.0, pattes = 3.0, nuque = 9.0}, 12.0, dt)
	p.affole = 0.30 if _t < _tient_bon else 0.0
	p.redresse = 0.0
	if _t < _tient_bon:
		return
	var u := _t - _tient_bon
	var v := 0.46 * chat.taille * maxf(0.0, sin(u * 7.0)) * smoothstep(0.0, 0.5, u)
	_file += v * dt
	for q in p.prises:
		q.la.y -= v * dt
	if sin(u * 7.0) > 0.0 and sin((u - dt) * 7.0) <= 0.0:
		Bruitages.joue("griffe", 0.55, randf_range(0.8, 1.0))
	# ses pattes de derrière sont par terre
	if p.prises[0].la.y - _sol < 0.69 * chat.taille or u > 5.0:
		p.prises.clear()
		p.allege = 0.0
		doux = true
		reflexe = 1.0
		_depuis = 0.0
		_passe(VOL)


## Ses pattes courent sans avancer, le temps de reprendre pied (s).
func s_affole(dure: float) -> void:
	_affole = dure


## Posé en douceur : ses pattes reprennent leur place sous lui.
func repose(ou: Vector3, cap_voulu: float) -> void:
	var a := chat.allure
	a.pantin.prises.clear()
	sorte = "pose"
	cap = cap_voulu
	_sol = ou.y
	chat.etat = "chute"
	_rejoint(ou, "debout", 0.5)


## On le rattrape en plein vol : la main prend la suite.
func arrete() -> void:
	phase = RIEN
	chat.allure.libre = false
	chat.allure.pantin.affole = 0.0
	chat.allure.pantin.glisse = 1.0


func maj(dt: float) -> void:
	if phase == RIEN:
		return
	var p := chat.allure.pantin
	_t += dt
	_depuis += dt
	_ecoute_les_chocs(p, dt)
	_affole = maxf(_affole - dt, 0.0)
	p.affole = move_toward(p.affole, 1.0 if _affole > 0.0 else 0.0, dt * 6.0)
	match phase:
		ACCROCHE:
			_pend_au_bord(p, dt)
		VOL:
			_vole(p, dt)
		RECOIT:
			_se_recoit(p, dt)
		ROULE:
			_roule(p, dt)
		RETOURNE:
			_se_retourne(p, dt)
		REJOINT:
			_finit_de_se_poser(p, dt)
	if phase != REJOINT and phase != RIEN:
		_suit_son_corps(p)


func _passe(quoi: int) -> void:
	phase = quoi
	_t = 0.0


func _muscles(p: Pantin, m: Dictionary, vite: float, dt: float) -> void:
	var k := 1.0 - exp(-dt * vite)
	p.tonus = lerpf(p.tonus, m.tonus, k)
	p.pattes = lerpf(p.pattes, m.pattes, k)
	p.nuque = lerpf(p.nuque, m.nuque, k)
	p.aplomb = lerpf(p.aplomb, 0.0 if reflexe < 0.3 or phase == ROULE else 9.0, k)


## La place du chat, pour tout le reste du jeu : sous le milieu de son corps.
func _suit_son_corps(p: Pantin) -> void:
	var a := chat.allure
	var m := p.milieu()
	_sol = _hauteur_du_sol(m)
	a.place = Vector3(m.x, maxf(m.y - 0.26 * chat.taille, _sol), m.z)
	a.cap = cap
	chat.etage = _etage(m)


## Sur quoi il est, ou au-dessus de quoi.
static func _etage(m: Vector3) -> int:
	if Lieux.dehors.is_valid():
		return Lieux.SOL
	var q := Vector2(m.x, m.z)
	var mieux := Lieux.SOL
	var haut := 0.0
	for id: int in Lieux.perches:
		var p: Dictionary = Lieux.perches[id]
		if p.y > haut and m.y > p.y - 0.07 and not p.cache:
			if (p.r as Rect2).grow(0.02).has_point(Habitat.depuis2(p, q)):
				mieux = id
				haut = p.y
	if mieux == Lieux.SOL and Lieux.carton and m.y < 0.7 and Lieux.boite.grow(-0.01).has_point(q):
		return Lieux.CARTON
	return mieux


func _hauteur_du_sol(m: Vector3) -> float:
	return Lieux.hauteur(_etage(m), m)


## Il lâche une patte, puis l'autre.
func _pend_au_bord(p: Pantin, dt: float) -> void:
	if sorte == "rideau":
		_glisse_au_rideau(p, dt)
		return
	chat.allure.nom = "dresse"
	_muscles(p, {tonus = 2.2, pattes = 1.8, nuque = 5.0}, 12.0, dt)
	p.affole = 0.75
	p.redresse = 0.0
	if _t > _tient_bon and p.prises.size() > 1:
		p.prises.remove_at(randi() % 2)
		Bruitages.joue("griffe", 0.9, 1.05)
	elif _t > _tient_bon + 0.28:
		p.prises.clear()
		p.affole = 0.0
		reflexe = 0.6
		_depuis = 0.0
		_passe(VOL)


func _vole(p: Pantin, dt: float) -> void:
	var a := chat.allure
	var vit := p.vitesse()
	# d'abord surpris, puis tout son corps se dévrille ; près du sol, il tend les pattes
	var haut := (p.milieu().y - _sol) / chat.taille
	a.nom = "debout" if doux or (vit.y < -0.4 and haut < 0.62 and p.droit() > 0.3) else "vol"
	var eveil := 1.0 if doux else reflexe * smoothstep(0.03, 0.22, _depuis)
	if a.nom == "debout" and haut < 0.62 and reflexe > 0.5:  # ses pattes l'attendent, sa tête aussi
		_muscles(p, PRET, 30.0, dt)
		p.aplomb = 24.0
	else:
		_muscles(p, FERME if doux else (MOU if reflexe < 0.3 else EVEILLE), 10.0, dt)
	p.redresse = lerpf(p.redresse, 18.0 * eveil, 1.0 - exp(-dt * 30.0))
	p.tourne = 5.0 * eveil
	if vers.is_finite():
		var reste := maxf(haut - 0.22, 0.02)
		var t := (vit.y + sqrt(vit.y * vit.y + 2.0 * Pantin.G * reste)) / Pantin.G
		var va := (vers - p.milieu()) / chat.taille * Vector3(1, 0, 1) / maxf(t, 0.06)
		va = va.limit_length(1.6)
		var d := (va - vit * Vector3(1, 0, 1)) * (1.0 - exp(-dt * 9.0))
		for j in Pantin.N:
			p.vit[j] += d
	if p.touches > 0 and _depuis > 0.05:
		if p.droit() > (-0.2 if doux else DEBOUT) and reflexe > 0.5 and vit.y < 0.4:
			_passe(RECOIT)
		elif p.touches > 1 or p.choc > 0.5:
			_passe(ROULE)
	elif _t > 1.6:
		_passe(ROULE)


## Sur ses pattes : elles plient et prennent tout le choc.
func _se_recoit(p: Pantin, dt: float) -> void:
	# il finit de basculer sur ses pattes avant, puis tout plie
	var bien := p.droit() > 0.8
	chat.allure.nom = "tapi" if bien and _t > 0.12 else "debout"
	_muscles(p, PRET, 30.0, dt)
	p.aplomb = 24.0
	p.rappel = lerpf(p.rappel, 26.0 if bien else 0.0, 1.0 - exp(-dt * 60.0))
	p.redresse = 19.0
	p.tourne = 3.0
	var plat := p.vitesse() * Vector3(1, 0, 1)
	if p.droit() < (0.25 if _t > 0.35 else (-0.4 if doux else 0.35)):
		_passe(ROULE)
	elif (
		(_t > 0.10 and p.droit() > 0.8 and plat.length() < 0.55 and absf(p.vitesse().y) < 0.5)
		or _t > 0.7
	):
		_rejoint(p.milieu(), "tapi", 0.30)


## Il glisse ou il roule : il se laisse faire tant que ça va vite.
func _roule(p: Pantin, dt: float) -> void:
	chat.allure.nom = "vol" if _affole > 0.0 else "couche"
	_muscles(p, EVEILLE if _affole > 0.0 else MOU, 9.0, dt)
	p.redresse = 0.0
	p.tourne = 0.0
	cap = p.cap()
	var v := p.vitesse().length()
	var attend: float = PAR_TERRE.get(sorte, 0.28 if reflexe > 0.5 else 0.85)
	if sorte == "glissade":
		p.glisse = DERAPE / Relief.accroche(p.milieu())
	elif sorte == "dort":  # le coussin rebondi le laisse filer
		p.glisse = lerpf(0.05, 1.0, smoothstep(0.25, 0.5, _t))
	if p.touches == 0 and _t > 0.12 and p.milieu().y - _sol > 0.30 * chat.taille:
		_passe(VOL)  # il vient de rouler dans le vide
	elif (v < 0.55 and _t > attend) or _t > 2.0:
		_passe(RETOURNE)


## Un coup de reins, et le voilà sur le ventre, les pattes sous lui.
func _se_retourne(p: Pantin, dt: float) -> void:
	chat.allure.nom = "tapi"
	p.glisse = 1.0
	_muscles(p, FERME, 5.0, dt)
	p.redresse = lerpf(4.0, 17.0, smoothstep(0.0, 0.45, _t))
	p.tourne = 2.0
	cap = lerp_angle(cap, p.cap(), 1.0 - exp(-dt * 4.0))
	if p.touches == 0 and _t > 0.2 and p.milieu().y - _sol > 0.34 * chat.taille:
		_passe(VOL)
	elif (p.droit() > 0.86 and p.vitesse().length() < 0.4 and _t > 0.22) or _t > 1.8:
		_rejoint(p.milieu(), "tapi", 0.38)


## Un endroit où il tient debout, tout près de là.
func _place_libre(m: Vector3) -> Vector3:
	if chat.etage == Lieux.CARTON:
		return Lieux.endroit("carton").ou
	if chat.etage != Lieux.SOL:
		return Lieux.tient_la(chat.etage, m)
	return chat.lieux.accessible(Vector3(m.x, 0, m.z))


## L'animation reprend la main : elle l'attend dans la même posture, au même endroit, et son corps
## la rejoint sans à-coup.
func _rejoint(ou: Vector3, posture: String, dure: float) -> void:
	var a := chat.allure
	chat.etage = _etage(ou) if sorte != "pose" else chat.etage
	var la := _place_libre(ou) if sorte != "pose" else ou
	a.garde_sa_chair(dure)
	a.libre = false
	a.pose_net(posture, la, cap)
	a.porte = false
	_finit = posture
	_duree = dure + 0.5 * minf(la.distance_to(Vector3(ou.x, la.y, ou.z)), 0.4)
	_passe(REJOINT)


func _finit_de_se_poser(p: Pantin, dt: float) -> void:
	var k := clampf(_t / _duree, 0.0, 1.0)
	_muscles(p, FERME, 12.0, dt)
	p.redresse = 16.0
	p.tourne = 12.0
	p.rappel = lerpf(4.0, 22.0, k)
	p.allege = smoothstep(0.0, 0.5, k)
	p.poids = 1.0 - smoothstep(0.25, 1.0, k)
	if k >= 1.0:
		_fini(p)


func _fini(p: Pantin) -> void:
	p.fini()
	p.affole = 0.0
	phase = RIEN
	chat.etat = _finit
	if _finit != "debout":
		chat.va("debout", 0.5)
	if chat._plan.is_empty():  # sinon, on lui a demandé autre chose entre-temps
		chat._plan = suite
	relevee.emit(sorte)


## Chaque vrai choc s'entend, et se sent dans la main.
func _ecoute_les_chocs(p: Pantin, dt: float) -> void:
	_t_heurt -= dt
	if p.choc < 0.7 or _t_heurt > 0.0:
		return
	_t_heurt = 0.16
	var force := clampf((p.choc - 0.5) / 2.6, 0.08, 1.0)
	var quoi := "tapis" if Relief.accroche(p.choc_ou) > 0.5 else "bois"
	Bruitages.joue("tombe_" + quoi, lerpf(0.25, 0.95, force), 1.0, p.choc_ou, chat)
	heurt.emit(force, p.choc_ou)
