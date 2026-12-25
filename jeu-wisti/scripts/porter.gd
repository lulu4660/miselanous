class_name Porter
extends RefCounted
## On l'attrape sous les pattes avant et on le porte. Il pend de tout son long, se balance quand on
## bouge, puis se blottit s'il se sent bien. On le repose par terre, sur le fauteuil ou le buffet.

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
const DEVANT := 0.05  ## où l'on se tient avec lui, au milieu du tapis (z)
const CORDE := 0.34  ## du creux de ses pattes au milieu de ce qui pend (m)
## Ce que pèse le bras : le temps que met Wisti à rejoindre le doigt (s).
const BRAS := 0.13

var chat: Chat
var actif := false
var etage := Lieux.SOL  ## sur quoi il se poserait
var ici := Vector3.ZERO  ## le creux de ses pattes avant, là où on le tient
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
var _penche := Vector2.ZERO  ## de combien le bas de son corps s'écarte de la verticale
var _elan := Vector2.ZERO
var _t := 0.0
var _calme := 0.0
var _agite := 0.0  ## avant qu'il en ait assez
var _rue := 0.0


func _init(c: Chat) -> void:
	chat = c


## On ne l'attrape pas en plein bond.
func peut() -> bool:
	return not actif and chat.allure.saut <= 0.0


func prend() -> void:
	var a := chat.allure
	actif = true
	fois += 1
	_t = 0.0
	_calme = 0.0
	_agite = randf_range(11.0, 17.0)
	_rue = 0.0
	_elan = Vector2.ZERO
	_vit_fond = 0.0
	_la = Vector3.INF
	_repos = Vector2.INF
	chat.oublie()
	chat.jeu.arrete()
	a.stoppe()
	a.vitesse = 0.0
	a.queue_haute = 0.0
	ici = _creux()
	_vit = Vector3.ZERO
	_fond = ici.z
	etage = chat.etage
	chat.endroit = ""
	chat.va("pendu", 0.62)
	chat._roule = 0.0
	a.porte = true
	chat.excitation = maxf(chat.excitation, 0.65)
	if randf() < 0.7:
		chat.miaule(randf() < 0.4)


## Le doigt, et le rayon qui passe dessous.
func suit(doigt: Vector2, origine: Vector3, dir: Vector3) -> void:
	_doigt = doigt
	_origine = origine
	_dir = dir


## Le creux de ses pattes avant, dans la pièce.
func _creux() -> Vector3:
	return chat.allure.place + Basis(Vector3.UP, chat.allure.cap) * _aisselles()


func _aisselles() -> Vector3:
	var l := chat.allure.corps.lieu
	return (l[17] + l[27]) * 0.5


## Du creux de ses pattes au plus bas de ses coussinets, penché comme il est.
func _pend() -> float:
	var v := chat.allure.v
	var bas := 0.0
	var creux := _aisselles()
	for p: int in Allure.APPUIS:
		var d := v[p] - creux
		bas = maxf(bas, -d.y * cos(_penche.length()))
	return bas + 0.038


## Où passe le doigt à cette profondeur.
func _a(z: float) -> Vector3:
	return _origine + _dir * ((z - _origine.z) / minf(_dir.z, -0.15))


## Au-dessus d'un meuble, on s'en approche ; sinon on reste sur le tapis, devant les meubles.
func _choisit() -> float:
	var f := _a(-0.02)
	var garde: float = [0.0, 0.08, -0.16][etage]
	if f.x > 1.12 - garde and f.y > 0.64 - garde and f.y < 1.02 + garde * 0.6:
		etage = Lieux.FAUTEUIL
		return -0.02
	var b := _a(-1.66)
	garde = 0.08 if etage == Lieux.BUFFET else 0.0
	if b.x > 0.62 - garde and b.y > 0.98 - garde:
		etage = Lieux.BUFFET
		return -1.66
	etage = Lieux.SOL
	var z := DEVANT
	# plus bas que ses pieds : on le pose plus près de toi
	var bas := _pend()
	if _a(DEVANT).y < bas and _dir.y < -0.02:
		z = clampf(_origine.z + _dir.z * (bas - _origine.y) / _dir.y, DEVANT, 0.95)
	while z < 0.95 and Lieux.air(Vector2(clampf(_a(z).x, -2.05, 2.05), z)) < 0.24:
		z += 0.05
	return z


## Là où il se poserait si on le lâchait : {ou, cap}.
func dessous() -> Dictionary:
	if etage != Lieux.SOL:
		var e: Dictionary = Lieux.ENDROITS["fauteuil" if etage == Lieux.FAUTEUIL else "buffet"]
		return {ou = e.ou, cap = e.cap}
	var p := chat.allure.place
	return {ou = chat.lieux.accessible(Vector3(p.x, 0, p.z)), cap = chat.allure.cap}


func hauteur() -> float:
	return chat.allure.place.y - (dessous().ou as Vector3).y


func maj(dt: float) -> void:
	if not actif:
		_retombe(dt)
		return
	if not _repos.is_finite() or _doigt.distance_to(_repos) > TENU * 1.6:
		_repos = _doigt
		_la = Vector3.INF
		_calme = minf(_calme, 0.5)
	var a := chat.allure
	_t += dt
	var z := _choisit() if not _la.is_finite() else _fond
	var w := 2.0 / 0.34
	_vit_fond += ((z - _fond) * w * w - 2.0 * w * _vit_fond) * dt
	_fond += _vit_fond * dt
	var but := _a(_fond) + Vector3(0, POIGNEE, 0)
	but.x = clampf(but.x, -2.05, 2.05)
	if etage != Lieux.SOL:  # il glisse tout seul au-dessus du coussin, ou du plateau
		but.x = lerpf(but.x, (dessous().ou as Vector3).x, 0.75)
	var sol: float = [0.0, 0.50, Lieux.PLATEAU][etage]
	but.y = clampf(but.y, sol + _pend() + (0.0 if etage == Lieux.SOL else 0.05), 1.62)
	if _la.is_finite():
		but = _la
	elif chat.etat == "blotti" and chat.allure.progres > 0.6 and _vit.length() < 0.1:
		_la = but
	var serre := _la.is_finite() and chat.etat == "blotti"
	tendre = move_toward(tendre, 1.0 if serre else 0.0, dt * (0.6 if serre else 1.6))
	# le bras suit le doigt sans à-coup, un peu en retard au départ
	var k := 2.0 / lerpf(0.30, BRAS, smoothstep(0.0, 0.6, _t))
	var force := (but - ici) * k * k - _vit * 2.0 * k
	force = force.limit_length(38.0)
	_vit = (_vit + force * dt).limit_length(3.2)
	ici += _vit * dt
	ici.y = maxf(ici.y, _pend())
	_balance(force, dt)
	_humeur(dt)
	var vers := chat._vers_camera(ici) + 0.10 * sin(_t * 0.9)
	a.cap = lerp_angle(a.cap, vers, 1.0 - exp(-dt * 4.5))
	a.place = ici - Basis(Vector3.UP, a.cap) * _aisselles()


## Un pendule : le bas de son corps traîne, dépasse, et revient.
func _balance(force: Vector3, dt: float) -> void:
	var g := 9.81 / CORDE
	var pousse := Vector2(force.x, force.z).limit_length(14.0) / CORDE
	_elan += (-_penche * g - _elan * 3.4 - pousse) * dt
	_penche = (_penche + _elan * dt).limit_length(0.62)
	var local := Basis(Vector3.UP, -chat.allure.cap) * Vector3(_penche.x, 0, _penche.y)
	var p := chat.allure.prise
	var monte := clampf(-force.y * 0.0016, -0.02, 0.02)
	var veut := local * 0.085 + Vector3(0, monte, 0)
	p.balance = p.balance.lerp(veut, 1.0 - exp(-dt * 11.0))


## Après l'image de son corps : tout penche autour de la main qui le tient.
func incline() -> void:
	if _penche.length_squared() < 1e-7:
		if chat.modele.basis != Basis.IDENTITY:
			chat.modele.transform = Transform3D.IDENTITY
		return
	var vers := Basis(Vector3.UP, -chat.allure.cap) * Vector3(_penche.x, 0, _penche.y)
	var b := Basis(Vector3.DOWN.cross(vers).normalized(), atan(vers.length()))
	var autour := _aisselles()
	chat.modele.transform = Transform3D(b, autour - b * autour)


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
	if chat.etat == "pendu" and _calme > 0.95 and not assez and chat.allure.progres >= 1.0:
		chat.va("blotti", 0.95)
		chat.content.emit(chat.visage())
	elif chat.etat == "blotti" and (assez or va > 1.25):
		chat.va("pendu", 0.45)
	if chat.etat == "blotti":
		chat.plaisir = move_toward(chat.plaisir, 0.75, dt * 0.22)
		chat.affection = minf(chat.affection + dt * 0.12, 100.0)


## On ouvre les mains : il retrouve ses pattes, ou il retombe dessus.
func pose() -> void:
	if not actif:
		return
	var a := chat.allure
	var sur := dessous()
	var haut := hauteur()
	actif = false
	tendre = 0.0
	a.porte = false
	a.prise.gigote = 0.0
	chat.endroit = {Lieux.FAUTEUIL: "fauteuil", Lieux.BUFFET: "buffet"}.get(etage, "")
	chat.etage = etage
	chat.oublie()
	var loin: Vector3 = (sur.ou - a.place) * Vector3(1, 0, 1)
	if haut < 0.10 and loin.length() < 0.06:
		chat.va("debout", 0.62)
	else:
		chat.tombe(sur.ou, sur.cap)
	var suite: Array[Dictionary] = [{fais = "reste", dure = randf_range(0.7, 1.4)}]
	if etage != Lieux.SOL:
		suite.append(Envies.pose("assis", 0.9, randf_range(5.0, 9.0)))
	elif randf() < 0.45:
		suite.append({fais = "reste", dure = 0.9, ebroue = true})
	chat._plan = suite


## Lâché, il finit de se balancer en un clin d'œil.
func _retombe(dt: float) -> void:
	if _penche != Vector2.ZERO:
		_penche = _penche.move_toward(Vector2.ZERO, dt * 3.2)
		_elan = Vector2.ZERO
	var p := chat.allure.prise
	if p.balance != Vector3.ZERO:
		p.balance = p.balance.move_toward(Vector3.ZERO, dt * 0.35)
