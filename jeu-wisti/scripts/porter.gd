class_name Porter
extends RefCounted
## On l'attrape et on le porte. Son corps pèse (voir physique/pantin.gd) : il pend de tout son long,
## se balance quand on bouge, puis se blottit s'il se sent bien. Pris par les hanches, il pend des
## deux côtés de la main. On le repose par terre ou sur un meuble, ou on le lâche.

const DELAI := 0.42  ## le doigt reste posé sur lui sans bouger : on l'attrape (s)
const REPRISE := 1.0  ## après une caresse, la main s'attarde un peu plus avant de le prendre (s)
## Un jouet à la main : le doigt doit s'attarder sur lui pour dire que c'est lui qu'on veut (s).
const JOUET := 1.1
const CARESSE := 80.0  ## le doigt a glissé plus loin que ça : c'était une caresse
## De combien de points le doigt peut trembler (15 par millimètre) : un vrai doigt s'écrase et roule
## toujours un peu en se posant.
const TENU := 28.0
const LARGE := 60.0  ## de loin il est petit : le doigt a le droit de tomber juste à côté de lui
const BORD := 36.0  ## au ras de l'écran, c'est la main qui tient le téléphone, pas un doigt
const POIGNEE := 0.08  ## il est un peu plus haut que ton doigt : on voit son visage
const PRES := 0.11  ## assez près du meuble pour ouvrir les mains (m)
const DEVANT := -0.10  ## où l'on se tient avec lui, par rapport au milieu de la pièce (z)
const PRES_DE_TOI := 1.65  ## on ne s'approche pas plus du mur de devant (m)
const MURS := 0.35  ## ni des autres
const VENTRE := Vector3(0, 0.235, -0.01)  ## la main qui le tient par le milieu (debout au repos)
## Ce que pèse le bras : le temps que met Wisti à rejoindre le doigt (s).
const BRAS := 0.13

const SOUTIEN := 0.35  ## l'autre main arrive sous ses fesses (s)

var chat: Chat
var actif := false
var etage := Lieux.SOL  ## sur quoi il se poserait
var ici := Vector3.ZERO  ## le creux de ses pattes avant (ou son ventre), là où on le tient
var par_le_ventre := false  ## la main l'a pris par le milieu : il pend des deux côtés
var tendre := 0.0  ## 1 : blotti contre toi, le doigt ne bouge plus ; la vue s'approche
var fois := 0  ## combien de fois on l'a porté

var _origine := Vector3.ZERO
var _dir := Vector3.FORWARD
var _doigt := Vector2.INF  ## où est le doigt sur l'écran
var _repos := Vector2.INF  ## et là où il s'est arrêté
var _la := Vector3.INF  ## blotti, il ne bouge plus tant que le doigt reste là
var _fond := DEVANT
var _vit_fond := 0.0
var _vit := Vector3.ZERO
var _prise := {}  ## où la main le tient (voir Pantin.tient)
var _bras := {}  ## la première main, qui le lâche peu à peu quand l'autre l'a redressé
var _t_bras := 9.0  ## depuis quand
var _long := 0.72  ## du creux de ses pattes à ses pieds, quand il pend (m, à sa mesure)
var _t := 0.0
var _calme := 0.0
var _agite := 0.0  ## avant qu'il en ait assez
var _rue := 0.0
var _depose := 0.0  ## le doigt est parti, les bras finissent leur geste (s)


func _init(c: Chat) -> void:
	chat = c


## Il est en l'air, ou il roule encore : la main qui le touche le rattrape aussitôt.
func rattrape() -> bool:
	var quand := chat.cascade.phase
	if actif or quand not in [Cascade.VOL, Cascade.ROULE, Cascade.ACCROCHE]:
		return false
	return quand != Cascade.ROULE or chat.allure.pantin.vitesse().length() > 0.45


## On ne l'attrape pas en plein bond ; mais s'il tombe, on peut le rattraper.
func peut() -> bool:
	return not actif and chat.allure.saut <= 0.0


## Debout, touché plus près des hanches que des épaules : la main passe sous son ventre.
func sous_le_ventre(point: Vector3) -> bool:
	if not point.is_finite() or not (chat.etat in Allure.DEBOUTS or chat.cascade.actif()):
		return false
	return point.distance_to(chat.croupe()) < 0.8 * point.distance_to(chat._os("dos4"))


## ventre : la main l'a pris par le milieu du corps.
func prend(ventre := false) -> void:
	var a := chat.allure
	par_le_ventre = ventre
	_bras = {}
	_t_bras = 9.0
	actif = true
	fois += 1
	_t = 0.0
	_calme = 0.0
	_agite = randf_range(11.0, 17.0)
	_depose = 0.0
	_rue = 0.0
	_vit_fond = 0.0
	_la = Vector3.INF
	_repos = Vector2.INF
	chat.oublie()
	chat.jeu.arrete()
	a.stoppe()
	a.vitesse = 0.0
	a.queue_haute = 0.0
	var p := a.pantin
	var vole := chat.cascade.actif()
	if vole:  # rattrapé au vol
		chat.cascade.arrete()
		chat.etat = "tapi"
		a.pose_net("tapi", a.place, a.cap)
	elif not p.actif:
		p.part(a.corps, a._ou, a.cap)
	p.prises.clear()
	p.affole = 0.0
	p.tonus = 5.0
	p.pattes = 4.0
	p.nuque = 4.0
	if ventre:
		ici = p.ou(Pantin.VENTRE, VENTRE)
		_prise = p.tient(Pantin.VENTRE, VENTRE, ici, 0.35)
		_long = 0.26
	else:
		ici = p.ou(Pantin.POITRINE, _creux())
		_prise = p.tient(Pantin.POITRINE, _creux(), ici, 0.35)
		_long = _longueur("pendu")
	_vit = p.vitesse().limit_length(2.0) if vole else Vector3.ZERO
	_fond = ici.z
	etage = chat.etage
	chat.endroit = ""
	chat._roule = 0.0
	a.porte = true
	if ventre:
		chat.etat = "pendu"
		a.nom = "vol"
		a.libre = true
	else:
		chat.va("pendu", 0.62)
	chat.excitation = maxf(chat.excitation, 0.65)
	if randf() < 0.7:
		chat.miaule(randf() < 0.4)


## Le creux de ses pattes avant, au repos.
func _creux() -> Vector3:
	var c := chat.allure.corps
	return (c.repos(17) + c.repos(27)) * 0.5


## Pris par le ventre, il se calme : l'autre bras passe sous ses pattes avant et le redresse.
func _redresse() -> void:
	var a := chat.allure
	par_le_ventre = false
	_bras = _prise
	_prise = a.pantin.tient(Pantin.POITRINE, _creux(), a.pantin.ou(Pantin.POITRINE, _creux()), 0.02)
	_t_bras = 0.0
	a.garde_sa_chair(0.6)
	a.libre = false
	chat.etat = "pendu"
	a.pose_net("pendu", a.place, a.cap)


## Le doigt, et le rayon qui passe dessous.
func suit(doigt: Vector2, origine: Vector3, dir: Vector3) -> void:
	_doigt = doigt
	_origine = origine
	_dir = dir


## Du creux de ses pattes avant au bas de ses coussinets, dans une de ses postures.
func _longueur(posture: String) -> float:
	var f := chat.allure.forme(posture)
	var l: PackedVector3Array = f.lieu
	return (l[17].y + l[27].y) * 0.5 - minf(minf(l[20].y, l[30].y), minf(l[24].y, l[34].y)) + 0.025


## La hauteur qu'il lui faut sous la main pour ne pas traîner par terre.
func _pend() -> float:
	return _long * chat.taille


## Le plus haut des meubles qu'il survole, ou qu'il va rencontrer en allant là. Au-dessus d'un
## meuble où il va se poser (sur), seulement ce qu'on y a mis : une lampe, un écran.
func _sous_lui(vers: Vector3, sur: Meuble = null) -> float:
	var h := 0.0
	var dessus := func(p: Vector3) -> float: return Relief.dessus(p, 1.45, sur)
	for d: Vector2 in [Vector2.ZERO, Vector2(0.13, 0), Vector2(-0.13, 0), Vector2(0, -0.13)]:
		h = maxf(h, dessus.call(ici + Vector3(d.x, 0, d.y)))
	# ses fesses suivent
	h = maxf(h, dessus.call(chat.allure.pantin.lieu[Pantin.BASSIN] * chat.taille))
	var va := ((vers - ici) * Vector3(1, 0, 1)).limit_length(0.40)
	for i in 3:
		h = maxf(h, dessus.call(ici + va * (i + 1) / 3.0))
	return h


## Où passe le doigt à cette profondeur.
func _a(z: float) -> Vector3:
	return _origine + _dir * ((z - _origine.z) / minf(_dir.z, -0.15))


## Au-dessus d'un meuble, on s'en approche ; sinon on reste sur le tapis, devant les meubles.
func _choisit() -> float:
	var mieux := 1.0
	var la := Lieux.SOL
	for id: int in Lieux.perches:
		var p: Dictionary = Lieux.perches[id]
		if p.cache or not p.m.visible:
			continue
		var f := _a(p.ou.z)
		var r: Vector2 = p.r.size * 0.5
		var demi := maxf(absf(r.x * p.cs) + absf(r.y * p.sn), 0.16) + 0.03
		var sien: float = 0.76 if etage == id else 1.0  # il y est déjà : il y reste volontiers
		var haut := 0.38 if p.genre != "dur" else 0.55
		var note := maxf(absf(f.x - p.ou.x) / demi, absf(f.y - p.y - haut) / 0.20) * sien
		if note < mieux:
			mieux = note
			la = id
	if Lieux.carton:
		var c := Lieux.boite.get_center()
		var f := _a(c.y)
		var garde := 0.05 if etage == Lieux.CARTON else 0.0
		if absf(f.x - c.x) < 0.19 + garde and f.y < 0.62 + garde:
			la = Lieux.CARTON
	if la != Lieux.SOL:
		etage = la
		return _ou_le_poser().ou.z
	etage = Lieux.SOL
	var devant := Lieux.centre().z + DEVANT
	var pres := Lieux.bornes().end.y - PRES_DE_TOI
	var z := devant
	# plus bas que ses pieds : on le pose plus près de toi
	var bas := _pend()
	if _a(devant).y < bas and _dir.y < -0.02:
		z = clampf(_origine.z + _dir.z * (bas - _origine.y) / _dir.y, devant, maxf(devant, pres))
	while z < pres and Lieux.air(Vector2(_entre_les_murs(_a(z).x), z)) < 0.24:
		z += 0.05
	return z


func _entre_les_murs(x: float) -> float:
	var r := Lieux.bornes().grow(-MURS)
	return clampf(x, r.position.x, r.end.x)


## La place, là-haut, qu'on lui destine.
func _ou_le_poser() -> Dictionary:
	return Lieux.la_haut(etage)


## Là où il se poserait si on le lâchait : {ou, cap}.
func dessous() -> Dictionary:
	if etage != Lieux.SOL:
		return _ou_le_poser()
	var p := chat.allure.place
	return {ou = chat.lieux.accessible(Vector3(p.x, 0, p.z)), cap = chat.allure.cap}


func hauteur() -> float:
	return chat.allure.place.y - (dessous().ou as Vector3).y


func maj(dt: float) -> void:
	Relief.en_main = actif
	if not actif:
		return
	if not _repos.is_finite() or _doigt.distance_to(_repos) > TENU * 1.6:
		_repos = _doigt
		_la = Vector3.INF
		_calme = minf(_calme, 0.5)
	var a := chat.allure
	_t += dt
	var z := _fond
	if _depose > 0.0:
		z = (dessous().ou as Vector3).z
	elif not _la.is_finite():
		z = _choisit()
	if _depose > 0.0:
		_depose -= dt
		if _depose <= 0.0 or (_loin() < PRES and _vit.length() < 0.7):
			_ouvre_les_mains()
			return
	var w := 2.0 / (0.34 if _depose <= 0.0 else 0.20)
	_vit_fond += ((z - _fond) * w * w - 2.0 * w * _vit_fond) * dt
	_fond += _vit_fond * dt
	var but := _a(_fond) + Vector3(0, POIGNEE, 0)
	but.x = _entre_les_murs(but.x)
	if etage != Lieux.SOL:  # il glisse tout seul au-dessus du coussin, ou du plateau
		but.x = lerpf(but.x, (dessous().ou as Vector3).x, 0.75)
	var sol := Lieux.CARTON_HAUT if etage == Lieux.CARTON else 0.0
	if etage >= Lieux.PREMIER:
		sol = Lieux.perche(etage).y + (0.05 if Lieux.mou(etage) else 0.0)
	var barre := etage == Lieux.SOL
	if barre:  # il passe au-dessus des meubles, pas à travers
		sol = _sous_lui(but)
	elif etage >= Lieux.PREMIER:
		var h := _sous_lui(but, Lieux.perche(etage).m)
		barre = h > sol + 0.04
		sol = maxf(sol, h)
	but.y = clampf(but.y, sol + _pend() + (0.05 if sol > 0.05 else 0.0), 1.80 if barre else 1.62)
	# un meuble barre la route : on le soulève d'abord, et on avance à mesure qu'il passe
	if barre and sol > 0.05:
		var passe := smoothstep(0.16, 0.05, sol + _pend() - ici.y)
		but = Vector3(lerpf(ici.x, but.x, passe), but.y, lerpf(ici.z, but.z, passe))
	if _la.is_finite() and _depose <= 0.0:
		but = _la
	elif chat.etat == "blotti" and _calme > 1.4 and _vit.length() < 0.1:
		_la = but
	var serre := _la.is_finite() and chat.etat == "blotti"
	tendre = move_toward(tendre, 1.0 if serre else 0.0, dt * (0.6 if serre else 1.6))
	# le bras suit le doigt sans à-coup, un peu en retard au départ
	var k := 2.0 / lerpf(0.30, BRAS, smoothstep(0.0, 0.6, _t))
	var force := (but - ici) * k * k - _vit * 2.0 * k
	force = force.limit_length(38.0)
	# on ne l'arrache pas du sol : le geste ne prend sa vitesse qu'une fois son poids dans les mains
	_vit = (_vit + force * dt).limit_length(lerpf(1.3, 3.2, smoothstep(0.1, 0.6, _t)))
	ici += _vit * dt
	ici.y = maxf(ici.y, 0.12)
	_humeur(dt)
	_tient(dt)
	var vers := chat._vers_camera(ici) + 0.10 * sin(_t * 0.9)
	if par_le_ventre:  # de trois quarts : on voit pendre ses deux bouts
		vers -= 0.75
	a.cap = lerp_angle(a.cap, vers, 1.0 - exp(-dt * 4.5))
	var tenu := Vector3(0, 0.24, 0) if par_le_ventre else a.pantin.aisselles
	a.place = ici - Basis(Vector3.UP, a.cap) * tenu * chat.taille


## Une main sous la poitrine, l'autre sous les fesses : on tient tout son corps. Il ne reste que son
## poids, qui le fait traîner un peu derrière le geste, et ses pattes et sa queue qui balancent.
func _tient(dt: float) -> void:
	var p := chat.allure.pantin
	var calin := chat.etat == "blotti"
	var k := 1.0 - exp(-dt * 7.0)
	# l'autre main arrive : il ne pend qu'un court instant
	var sous := smoothstep(0.05, SOUTIEN, _t if _bras.is_empty() else _t_bras)
	p.tonus = lerpf(p.tonus, 13.0, k)
	p.pattes = lerpf(p.pattes, 11.0 if calin else 8.0, k)
	p.nuque = lerpf(p.nuque, 8.0, k)
	_t_bras += dt
	# d'un bras à l'autre, il pivote sans se presser
	var vif := lerpf(0.16, 1.0, smoothstep(0.0, 0.7, _t_bras))
	p.redresse = vif * lerpf(p.redresse, 17.0 + 48.0 * sous, k)
	p.tourne = vif * lerpf(p.tourne, 17.0 + 48.0 * sous, k)
	p.rappel = lerpf(p.rappel, 0.0 if par_le_ventre else 55.0 * sous, k)
	p.allege = lerpf(p.allege, 0.85 * sous, k)
	p.aplomb = lerpf(p.aplomb, 14.0, k)
	p.serre = 13.0
	_prise.la = ici
	_prise.force = lerpf(_prise.force, 0.6, k)
	if not _bras.is_empty():
		_prise.force = lerpf(0.02, 0.6, smoothstep(0.0, 0.5, _t_bras))
		_bras.force = lerpf(0.4, 0.0, smoothstep(0.0, 0.4, _t_bras))
		_bras.la = ici - Vector3(0, 0.22 * chat.taille * smoothstep(0.0, 0.4, _t_bras), 0)
		if _t_bras > 0.4:
			p.prises.erase(_bras)
			_bras = {}
	_long = lerpf(_long, 0.26 if par_le_ventre else _longueur(chat.allure.nom), k)


## D'abord surpris, puis il se blottit et ronronne ; au bout d'un moment, il gigote pour descendre.
func _humeur(dt: float) -> void:
	var va := _vit.length()
	_calme = _calme + dt if va < 0.30 else maxf(_calme - dt * 3.0 * smoothstep(0.3, 1.2, va), 0.0)
	chat.excitation = move_toward(chat.excitation, 0.05, dt * 0.35)
	_agite -= dt
	var assez := _agite < 0.0
	if _agite < -2.6:
		_agite = randf_range(9.0, 15.0)
	_rue = move_toward(_rue, 1.0 if assez else 0.0, dt * 2.5)
	chat.allure.prise.gigote = _rue
	if assez and _agite + dt >= 0.0:
		chat.miaule()
	if par_le_ventre:
		if _t > SOUTIEN:
			_redresse()
		return
	if chat.etat == "pendu" and _t > SOUTIEN and _t_bras > 0.4 and not assez:
		chat.va("blotti", 0.6)
	elif chat.etat == "blotti" and assez:
		chat.va("pendu", 0.5)
	if chat.etat == "blotti" and _calme > 1.2 and _calme - dt <= 1.2:
		chat.content.emit(chat.visage())
	if chat.etat == "blotti":
		chat.plaisir = move_toward(chat.plaisir, 0.75, dt * 0.22)
		chat.affection = minf(chat.affection + dt * 0.12, 100.0)


## On ouvre les mains : il retrouve ses pattes, ou il retombe dessus. S'il est encore loin du
## meuble que montre l'anneau, les bras finissent d'abord leur geste.
func pose() -> void:
	if not actif:
		return
	if etage != Lieux.SOL and _loin() > PRES and _depose <= 0.0:
		_depose = 0.9
		return
	_ouvre_les_mains()


## Il lui reste ça à parcourir jusqu'au meuble où on le pose, à plat (m).
func _loin() -> float:
	var ou: Vector3 = dessous().ou
	return Vector2(ou.x - ici.x, ou.z - ici.z).length()


func _ouvre_les_mains() -> void:
	_depose = 0.0
	var a := chat.allure
	var sur := dessous()
	var haut := hauteur()
	var elan := Vector2(_vit.x, _vit.z).length()
	actif = false
	tendre = 0.0
	a.prise.gigote = 0.0
	chat.etage = etage
	chat.oublie()
	var loin: Vector3 = (sur.ou - a.place) * Vector3(1, 0, 1)
	if haut < 0.10 and loin.length() < 0.12 and elan < 0.6 and not par_le_ventre:
		chat.cascade.repose(sur.ou, a.cap)
	else:
		chat.cascade.part("lance" if elan > 0.9 else "lache")
		chat.cascade.doux = elan < 0.9
		if elan < 0.9 or etage != Lieux.SOL:
			chat.cascade.vers = sur.ou
	chat.endroit = Lieux.nom_de(etage)
	chat.chez = _ou_le_poser() if etage != Lieux.SOL else {}
	var suite: Array[Dictionary] = [{fais = "reste", dure = randf_range(0.7, 1.4)}]
	if etage != Lieux.SOL:
		suite.append(Envies.pose("assis", 0.9, randf_range(5.0, 9.0)))
	elif randf() < 0.45:
		suite.append({fais = "reste", dure = 0.9, ebroue = true})
	chat.cascade.suite = suite
