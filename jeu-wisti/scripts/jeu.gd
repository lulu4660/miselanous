class_name Jeu
extends RefCounted
## Comment il joue. Jamais deux fois la même suite : il poursuit, tape d'une patte puis de l'autre,
## s'aplatit et bondit, se dresse, serre le jouet contre lui, le mordille, roule sur le dos en
## pédalant, ou te le rapporte. Le jouet est un vrai objet : sa patte le pousse, ou le tient.

const HAUT := 0.17  ## plus haut que ça, le jouet est en l'air
const TROP_HAUT := 0.70  ## dressé, il n'attrape pas plus haut
## À quelle distance du jouet il commence : du milieu de son corps au jouet (m).
const PORTEE := {
	tape = 0.305, saisit = 0.285, bond = 0.62, dresse = 0.23, assis = 0.27, vole = 0.24, dos = 0.24
}
const GUEULE := Vector3(0, 0.324, 0.424)  ## le milieu d'un jouet qu'il porte, dans la tête au repos

var chat: Chat
var objets: Objets
var fait := ""  ## ce qu'il est en train de faire ; vide : il court après
var rampe := 0.0  ## 1 : il s'approche ventre à terre
var te_regarde := false  ## il attend que tu relances
var prises := 0  ## combien de fois il l'a attrapé
var coups := 0  ## combien de coups de patte ont porté
var rapporte := 0  ## combien de fois il te l'a rapporté
var vus := {}  ## tout ce qu'il a fait (pour les essais)

var _t := 0.0  ## depuis le début de ce qu'il fait
var _dure := 1.0
var _idee := ""
var _avant := ""  ## l'idée d'avant : il en change
var _repos := 0.0  ## il souffle un peu
var _ou := Vector3.ZERO  ## le milieu du jouet
var _hier := Vector3.INF
var _elan := Vector3.ZERO  ## où va le jouet, et à quelle vitesse
var _file := 0.0
## À sa mesure à lui : ce qui est loin ou haut pour un chaton ne l'est pas pour un grand.
var _dist := 0.0
var _ou_haut := 0.0
var _cap := 0.0
var _angle := 0.0
var _patte := 0  ## 0 : la gauche
var _u := 0.0  ## où en est le coup de patte
var _porte := false  ## ce coup a déjà touché
var _suite := 0
var _hors := 0.0  ## depuis quand le jouet est hors de portée
var _tire := 0.0  ## depuis quand tu tires dessus
var _de := Vector3.ZERO
var _t_tapi := 0.0
var _adroit := true  ## ce bond-là, il l'attrape
var _coince := 0.0  ## depuis quand il ne peut pas s'approcher davantage
var _route := Vector3.INF  ## où il va, et à quelle vitesse
var _vite := 0.0
var _t_route := 0.0
var _proie := Proie.new()


func _init(c: Chat) -> void:
	chat = c


## Vrai quand le jouet est un objet qu'on a sorti, et pas un papillon de la balade.
func _a_un_jouet() -> bool:
	return is_instance_valid(objets) and objets.sorti in Objets.JOUETS


func joue(delta: float) -> void:
	chat.excitation = maxf(chat.excitation, 0.75)
	chat.allure.queue_haute = 0.0
	chat.allure.vif = 2.2
	rampe = 0.0
	if not _a_un_jouet():
		_proie.chasse(chat, delta)
		rampe = _proie.rampe
		return
	_t += delta
	_repos -= delta
	_t_route -= delta
	_mesure(delta)
	if fait == "" and not _debout():
		return
	if fait != "":
		vus[fait] = true
	match fait:
		"":
			_approche()
		"tape":
			_tape(delta)
		"assis":
			_tape_assis(delta)
		"bond":
			_guette(delta)
		"dresse":
			_se_dresse(delta)
		"saisit":
			_saisit(delta)
		"tient":
			_tient(delta)
		"mord":
			_mord()
		"roule":
			_roule(delta)
		"gueule":
			_rapporte(delta)
		"pose":
			_pose()
		"attend":
			_attend()
		"regarde":
			_regarde()


## Le jouet est rangé, ou il s'en lasse : il lâche tout.
func arrete() -> void:
	_libere()
	chat.allure.vif = 1.0
	fait = ""
	te_regarde = false
	rampe = 0.0
	if chat.etat in ["dresse", "joue", "tapi"]:
		chat.va("debout", 0.5)


func _libere() -> void:
	var p := chat.allure.prise
	p.lache()
	p.pedale = 0.0
	p.penche = 0.0
	p.fretille = 0.0
	chat.allure.gestes.serre = 0.0
	if is_instance_valid(objets) and objets.dans != "":
		objets.lache_prise(Vector3.ZERO)


func _passe(quoi: String, dure := 1.0) -> void:
	fait = quoi
	_t = 0.0
	_dure = dure
	_u = 0.0
	_porte = false
	_hors = 0.0
	_tire = 0.0
	te_regarde = false
	var p := chat.allure.prise
	p.pedale = 0.0
	p.fretille = 0.0
	if quoi not in ["tient", "mord", "roule", "gueule", "pose"]:
		_libere()
	if quoi == "":
		_idee = ""
		_route = Vector3.INF


func _mesure(delta: float) -> void:
	_ou = objets.milieu()
	if _hier.is_finite():
		var v := (_ou - _hier) / maxf(delta, 0.001)
		_elan = _elan.lerp(v * Vector3(1, 0, 1), 1.0 - exp(-delta * 10.0))
		_file = lerpf(_file, v.length(), 1.0 - exp(-delta * 7.0))
	_hier = _ou
	var v := _ou - chat.position
	v.y = 0.0
	_dist = v.length() / chat.taille
	_ou_haut = _ou.y / chat.taille
	_cap = atan2(v.x, v.z)
	_angle = absf(angle_difference(chat.rotation.y, _cap))


func _en_l_air() -> bool:
	return _ou_haut > HAUT


## Il se relève d'abord, s'il était couché ou occupé. Vrai quand il est prêt.
func _debout() -> bool:
	if chat.etat in Chat.COUCHEES:
		if chat.allure.progres >= 1.0:
			chat.va("couche" if chat.etat in Chat.PAR_COUCHE else "debout", 0.65)
		return false
	if chat.etat in ["etire", "gratte", "renifle", "toilette", "mange", "soin", "dresse"]:
		chat.va("debout", 0.45)
		return false
	return true


## Un point autour de lui : à sa gauche, au-dessus, devant.
func _autour(x: float, y: float, z: float) -> Vector3:
	return Basis(Vector3.UP, chat.rotation.y) * Vector3(x, y, z) * chat.taille


# ---------------------------------------------------------------- il s'approche


func _choisit_une_idee() -> void:
	var envies := {}
	if _en_l_air():
		var bas := _ou_haut < 0.40
		envies = {
			dresse = 4.0 if _ou_haut < TROP_HAUT else 0.4,
			vole = 2.4 if _ou_haut > 0.34 else 0.0,
			assis = 2.2 if bas else 0.0,
			bond = 2.0 if bas else 0.0,
		}
	else:
		envies = {
			tape = 4.0,
			saisit = 2.2,
			bond = 3.0 if _dist > 0.5 else 0.6,
			assis = 0.7 if _file < 0.1 else 0.0
		}
	if _avant in envies:
		envies[_avant] *= 0.35
	var total := 0.0
	for e: String in envies:
		total += envies[e]
	var tire := randf() * total
	for e: String in envies:
		tire -= envies[e]
		if tire <= 0.0:
			_idee = e
			break
	_avant = _idee
	_t_tapi = randf_range(0.5, 1.5)


func _approche() -> void:
	var a := chat.allure
	var haute := _idee in ["dresse", "vole"]
	var basse := _idee in ["tape", "saisit"]
	if _idee == "" or (haute and not _en_l_air()) or (basse and _en_l_air()):
		_choisit_une_idee()
	# assis, il suit d'abord le jouet des yeux : il ne se lève pas au premier écart
	if chat.etat == "assis" and (_repos > 0.0 or a.progres < 1.0):
		return
	var cible := _ou
	if _file > 0.35 and not objets.tient():  # il coupe la route de la balle
		cible += _elan * clampf(_dist / 2.4, 0.0, 0.7)
	cible = chat.lieux.accessible(Vector3(cible.x, 0, cible.z))
	var v := cible - chat.position
	v.y = 0.0
	var loin := v.length()
	var garde: float = PORTEE[_idee]
	# tout près, il s'ajuste ensuite par petits pas : reculer, se tourner
	var freine := a.vitesse * a.vitesse * 0.14 + maxf(-_elan.dot(v.normalized()), 0.0) * 0.12
	var pret := _dist < garde + 0.05 + freine and _angle < 1.25 and _idee != "bond"
	if _idee == "bond" and _dist < 0.95 and _angle < 0.6 and _file < 0.7:
		# en l'air, il bondit même de tout près : il saute dessus, vers le haut
		var pres := 0.21 if _en_l_air() else 0.36
		pret = _dist > pres
		if _dist < pres - 0.04:  # plus la peine de bondir
			_idee = "saisit" if not _en_l_air() else "dresse"
	if pret and _file < 1.0 and _repos <= 0.0:
		_commence()
		return
	if chat.etat == "assis" and loin < 0.65 and _angle < 0.9 and _t < 0.5:
		return
	if chat.etat != "marche":
		chat.va("marche", 0.32 if chat.etat in Allure.DEBOUTS else 0.5)
	var but := position_pour(cible, garde)
	if but.distance_to(chat.position) < 0.05 and _idee != "bond":
		_coince_ou_tourne(atan2(v.x, v.z))
		return
	_coince = 0.0
	# il fonce sur ce qui file ; à portée de bond, il rampe
	var vite := 0.75
	if loin > 0.9 or _file > 0.5:
		vite = 2.15 if chat.energie > 0.25 else 1.5
	elif _idee == "bond" and loin > 0.6:
		rampe = 1.0
		vite = 0.42
	# il garde sa route tant que le jouet ne change pas franchement de place
	var bouge := but.distance_to(_route)
	if bouge > 0.30 or (bouge > 0.03 and _t_route < 0.0) or not a.en_route() or vite > _vite + 0.3:
		_route = but
		_vite = vite
		_t_route = 0.22
		a.suit(chat.lieux.chemin(chat.position, but), vite, atan2(v.x, v.z))


## Il ne peut pas aller plus près : il se tourne, allonge la patte... ou te demande de l'aide.
func _coince_ou_tourne(cap: float) -> void:
	var a := chat.allure
	a.suit(PackedVector3Array(), 0.5, cap)
	_coince = _coince + chat.get_process_delta_time() if _angle < 1.0 else 0.0
	if _coince < 0.35 or _repos > 0.0:
		return
	_coince = 0.0
	if _dist < 0.47 and not _en_l_air():
		_idee = "tape"
		_commence()
	elif _dist < 0.40:
		_commence()
	else:
		_passe("attend", randf_range(4.0, 6.0))
		chat.va("assis", 0.9)


## Penché sur le jouet, il suit ses petits écarts : un pas en arrière, un pas de côté, il se tourne.
func _ajuste(garde: float, delta: float) -> void:
	var a := chat.allure
	if a.vitesse > 0.25:
		return
	var tourne := angle_difference(a.cap, _cap)
	if _dist > 0.05:
		a.cap += clampf(tourne, -1.0, 1.0) * minf(delta * 5.0, 1.0)
	var ecart := clampf((_dist * cos(_angle) - garde) * 4.0, -0.42, 0.30)
	var ou := a.place + _autour(0, 0, ecart * delta)
	if absf(ecart) > 0.04 and (Lieux.libre(ou) or not Lieux.libre(a.place)):
		a.place = ou


## Où se mettre pour avoir le jouet juste à la bonne distance devant soi.
func position_pour(cible: Vector3, garde: float) -> Vector3:
	var v := (cible - chat.position) * Vector3(1, 0, 1)
	garde *= chat.taille
	var l := v.length()
	if l < garde:
		return chat.position
	return chat.lieux.accessible(cible - v / l * garde)


func _commence() -> void:
	chat.allure.stoppe()
	match _idee:
		"tape":
			_choisit_la_patte()
			_suite = randi_range(0, 2)
			_passe("tape", 3.0)
		"saisit":
			_passe("saisit", 1.6)
		"assis":
			_suite = randi_range(1, 4)
			_passe("assis", 7.0)
		"dresse":
			_passe("dresse", randf_range(2.4, 4.8))
		_:
			_passe("bond", _t_tapi)


func _choisit_la_patte() -> void:
	var x := (_ou - chat.position).dot(chat.global_basis.x)
	_patte = (0 if x > 0.0 else 1) if absf(x) > 0.025 else 1 - _patte


# ---------------------------------------------------------------- les coups de patte


## Penché sur le jouet, il le pousse d'une patte, de dehors en dedans, puis court après.
func _tape(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat != "joue":
		if a.vitesse < 0.30:
			chat.va("joue", 0.24)
		return
	if _dist > 0.54 or _angle > 1.6 or _en_l_air() or _t > _dure:
		_passe("")
		return
	if _u <= 0.0 or _porte:
		_ajuste(PORTEE.tape, delta)
	if a.vitesse > 0.12 or a.progres < 0.6 or (_u <= 0.0 and (_dist < 0.21 or _angle > 0.7)):
		return
	_u += delta
	if not _balaie(_u, 0.15, 0.27) or _u < 0.34:
		return
	if _suite > 0 and _dist < 0.38:
		_suite -= 1
		_u = 0.0
		_porte = false
		a.prise.lache(_patte)
		_patte = 1 - _patte
		return
	_passe("")


## Le geste : la patte s'arme à côté du jouet, puis passe à travers. Vrai quand c'est fini.
func _balaie(u: float, arme: float, frappe: float) -> bool:
	var p := chat.allure.prise
	var s := 1.0 - 2.0 * _patte
	var r := objets.rayon()
	var haut := 0.030 if not _en_l_air() else 0.0
	var de := _ou + _autour(s * (r + 0.050), haut + 0.018, -0.020)
	var vers := _ou + _autour(-s * (r + 0.030), haut * 0.2, 0.045)
	var dos := _autour(s * 0.75, 0.62, -0.1).normalized()
	p.pli = 14.0
	if u < arme:
		_de = _ou
		p.vise(_patte, de, dos, 24.0)
		return false
	if u < frappe:
		var k := (u - arme) / (frappe - arme)
		var fixe := _de - _ou  # il vise l'endroit où était le jouet
		p.vise(_patte, de.lerp(vers, smoothstep(0.0, 1.0, k)) + fixe * 0.5, dos, 60.0)
		if not _porte and k > 0.42:
			_porte = true
			if _paume(_patte).distance_to(_ou) < r + 0.060:
				_touche(s)
		return false
	p.lache(_patte)
	return true


## La patte a touché : le jouet part, de côté et devant.
func _touche(s: float) -> void:
	coups += 1
	var fort := randf_range(0.55, 1.45)
	var d := _autour(-s * randf_range(0.25, 0.9), 0, randf_range(0.5, 1.0)).normalized()
	objets.pousse(d * fort + Vector3(0, randf_range(0.10, 0.55), 0))


## Où est vraiment sa paume, à cette image.
func _paume(k: int) -> Vector3:
	return chat._os("doigts.L" if k == 0 else "doigts.R")


## Assis, il donne des coups de patte à ce qui passe devant lui, et parfois il l'attrape.
func _tape_assis(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat != "assis":
		if a.vitesse < 0.08:
			chat.va("assis", 0.55)
		return
	if a.progres < 0.8:
		return
	_hors = _hors + delta if _dist > 0.44 or _angle > 0.9 or _ou_haut > 0.52 else 0.0
	if _hors > 0.5 or _t > _dure or _suite < 0:
		_repos = randf_range(0.2, 0.9)
		_passe("")
		return
	if _hors > 0.0 and _u <= 0.0:
		return
	if _u <= 0.0:
		_choisit_la_patte()
	_u += delta
	if not _balaie(_u, 0.16, 0.29):
		return
	if _porte and _en_l_air() and randf() < 0.25 and _paume(_patte).distance_to(_ou) < 0.09:
		_attrape()
		return
	if _u > 0.40:
		_u = -randf_range(0.05, 0.6)
		_porte = false
		_suite -= 1


# ---------------------------------------------------------------- l'affût, le bond


## Aplati, les yeux fixes, il tortille des fesses... et il bondit.
func _guette(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat != "tapi":
		if a.vitesse < 0.14:
			chat.va("tapi", 0.34)
		return
	# le jouet passe d'un côté à l'autre : il se tourne, il ne renonce pas tout de suite
	_hors = _hors + delta if _angle > 1.2 and _dist > 0.30 else 0.0
	if _dist > 1.25 or _hors > 0.6 or _t > _dure + 1.6:
		_passe("")
		return
	# aplati, il reste dans l'axe du jouet, par tout petits pas
	if _angle > 0.12 and _dist > 0.06:
		a.cap += clampf(angle_difference(a.cap, _cap) * 4.0, -1.5, 1.5) * delta
	if a.progres < 1.0:
		_t = 0.0
		return
	var reste := _dure - _t
	a.prise.fretille = move_toward(
		a.prise.fretille, 1.0 if reste < 0.65 and reste > 0.1 else 0.0, delta * 4.0
	)
	if reste > 0.0 and not (_dist < 0.30 and _t > 0.25):
		return
	if _angle > 0.75 or chat.main_dessus:  # il l'attend bien en face, et sans une main sur le dos
		return
	a.prise.fretille = 0.0
	var haut := _ou_haut > 0.30
	var cible := _ou + _elan * 0.35
	var v := (cible - chat.position) * Vector3(1, 0, 1)
	var l := maxf(v.length() / chat.taille, 0.01)
	# en l'air, c'est au sommet du bond, à mi-chemin, que ses pattes doivent y être
	var va := clampf((l - 0.20) * 1.9, 0.04, 0.95) if haut else maxf(l - 0.27, 0.02)
	var arrive := chat.position + v / l * va  # v / l : un pas à lui
	_adroit = randf() < 0.65
	_passe("")
	_idee = "saisit" if not haut else ""
	chat.bondit(
		chat.lieux.accessible(arrive),
		atan2(v.x, v.z),
		clampf(_ou_haut - 0.33, 0.20, 0.42) * chat.taille if haut else 0.0
	)
	vus["vole" if haut else "bond"] = true


## En plein bond, il tend les pattes vers le jouet, et referme dessus.
func en_vol(delta: float) -> void:
	if not _a_un_jouet():
		return
	_mesure(delta)
	objets.ne_le_touche_pas()
	var a := chat.allure
	a.atterrit = "joue" if objets.dans != "" else "tapi"
	if not a.decolle():
		return
	if objets.dans != "":  # il redescend avec
		var bas := a.place + _autour(0.0, 0.0, 0.322)
		bas.y = objets.rayon() + objets.dessous()
		var porte := bouche_de_lui() + _autour(0, -0.045, 0.02)
		var pose := 1.0 - smoothstep(0.0, 0.14, a.place.y)
		objets.va_en(_ou.lerp(porte.lerp(bas, pose), 1.0 - exp(-delta * 12.0)))
		_serre(30.0)
		return
	if a.va_toucher() and _ou_haut > 0.24:  # manqué : ses pattes avant le reçoivent
		a.prise.lache()
		return
	var r := objets.rayon()
	if _ou_haut > 0.24:
		var e := a.place + _autour(0, a.corps.lieu[17].y, a.corps.lieu[17].z)
		if _ou.distance_to(e) > 0.36 * chat.taille or (_ou - e).dot(_autour(0, 0.4, 1)) < 0.0:
			a.prise.lache()  # manqué
			return
		var ferme := 0.0
		for k in 2:
			var s := 1.0 - 2.0 * k
			a.prise.touche(k, _ou, _autour(s, 0.0, -0.25).normalized(), r + 0.004, 26.0)
			ferme = maxf(ferme, _paume(k).distance_to(_ou))
		if ferme < 0.085 and _adroit:
			_attrape()
	elif _dist < 0.42 and _dist > 0.12 and a.place.y < 0.12:
		if randf() < 0.62:  # en plein dessus
			_attrape()
		else:  # la balle lui gicle entre les pattes
			objets.pousse(_autour(randf_range(-0.8, 0.8), 0.25, 1.0) * randf_range(0.7, 1.1))
			objets.ne_le_touche_pas()


# ---------------------------------------------------------------- dressé


## Debout sur ses pattes arrière, il claque des pattes comme pour applaudir le jouet.
func _se_dresse(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat != "dresse":
		if a.vitesse < 0.10:
			chat.va("dresse", 0.40)
		return
	if a.progres > 0.7:
		_ajuste(PORTEE.dresse, delta)
	var atteint := _ou_haut < TROP_HAUT + 0.10 and _ou_haut > 0.24 and _dist < 0.40 and _angle < 1.0
	_hors = 0.0 if atteint else _hors + delta
	if _t > _dure or _hors > 0.45:
		chat.va("debout", 0.42)
		_repos = randf_range(0.0, 0.5)
		_passe("")
		return
	if a.progres < 0.55 or not atteint:
		a.prise.lache()
		return
	_u += delta
	var temps := fposmod(_u, 0.52)
	var ouvre := 1.0 - smoothstep(0.16, 0.30, temps) + smoothstep(0.36, 0.52, temps)
	var r := objets.rayon()
	a.prise.pli = 20.0
	for k in 2:
		var s := 1.0 - 2.0 * k
		var ecart := lerpf(0.006, 0.075, ouvre) + r
		var p := _ou + _autour(s * ecart, -0.035 * ouvre, -0.030 * ouvre)
		a.prise.vise(k, p, _autour(s, 0.25, -0.35).normalized(), 24.0)
	if ouvre > 0.15:
		_porte = false
	elif not _porte:
		_porte = true
		var pres := maxf(_paume(0).distance_to(_ou), _paume(1).distance_to(_ou))
		if pres < r + 0.075:
			coups += 1
			if randf() < 0.42:
				_attrape()
			else:  # il le manque de peu : le jouet s'envole
				objets.pousse(_autour(randf_range(-0.7, 0.7), 0.7, randf_range(0.0, 0.9)))


# ---------------------------------------------------------------- il l'a


## Il l'a eu ! Entre ses deux pattes.
func _attrape() -> void:
	prises += 1
	objets.saisit("pattes")
	chat.affection = minf(chat.affection + 0.15, 100.0)
	if objets.insaisissable():  # plus rien entre ses pattes : il n'en revient pas
		_passe("regarde", randf_range(0.7, 1.5))
		return
	if randf() < 0.3:
		chat.miaule(true)
	_passe("tient", randf_range(0.9, 1.9))


## Les deux pattes de chaque côté du jouet.
func _serre(vite := 22.0) -> void:
	var p := chat.allure.prise
	p.pli = 30.0
	for k in 2:
		var s := 1.0 - 2.0 * k
		p.touche(k, _ou, _autour(s, 0.42, -0.22).normalized(), objets.rayon(), vite)


## Il plaque les deux pattes dessus.
func _saisit(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if _dist > 0.52 or _angle > 1.6 or _en_l_air() or _t > _dure:
		_passe("")
		return
	if chat.etat != "joue":
		if a.vitesse < 0.30:
			chat.va("joue", 0.26)
		return
	_ajuste(PORTEE.saisit, delta)
	if _dist < 0.20 or _angle > 0.8:
		return
	_serre()
	if maxf(_paume(0).distance_to(_ou), _paume(1).distance_to(_ou)) < objets.rayon() + 0.040:
		if _t > 0.12:
			_attrape()


## Le jouet entre les pattes : il le garde un instant, puis il a une idée.
func _tient(delta: float) -> void:
	var a := chat.allure
	var bouche := bouche_de_lui()
	var au_sol := chat.etat not in ["dresse", "assis"]
	var but := _ou
	if au_sol and chat.etat not in ["joue", "couche"]:
		chat.va("joue", 0.3)
	if au_sol:
		but = chat.position + _autour(0.0, 0.0, 0.322)
		but.y = objets.rayon() + objets.dessous()
	else:  # il l'amène à sa bouche
		but = bouche + _autour(0.0, -0.072, 0.030)
	objets.va_en(_ou.lerp(but, 1.0 - exp(-delta * 7.0)))
	_serre(40.0)
	a.gestes.serre = 0.5 + 0.3 * sin(_t * 17.0) if not au_sol and _t > 0.3 else 0.0
	a.prise.penche = move_toward(a.prise.penche, 0.22 if au_sol else 0.45, delta * 2.0)
	if _on_tire(delta):
		return
	if _t < _dure:
		return
	if chat.etat == "dresse":
		chat.va("joue", 0.45)
		_passe("tient", randf_range(0.6, 1.2))
		return
	if chat.etat == "assis":
		_lache(0.4)
		return
	var r := randf()
	if chat.etat != "joue":
		chat.va("joue", 0.3)
	elif r < 0.34:
		_passe("roule", randf_range(4.0, 6.5))
	elif r < 0.58:
		_passe("mord", randf_range(3.5, 6.0))
	elif r < 0.84 and objets.sorti != "plumeau":
		_passe("gueule", 12.0)
	else:
		_lache(randf_range(0.6, 1.2))


## Tu tires : il résiste un moment, puis ça lui échappe.
func _on_tire(delta: float) -> bool:
	if not objets.tient():
		_tire = 0.0
		return false
	var loin := objets.ecart_au_doigt()
	_tire = _tire + delta * smoothstep(0.12, 0.45, loin) if loin > 0.12 else 0.0
	chat.allure.prise.resiste = smoothstep(0.10, 0.40, loin)
	if _tire < 0.55 and loin < 0.75:
		return false
	_lache(0.0)
	return true


func _lache(fort: float) -> void:
	var d := _autour(randf_range(-0.8, 0.8), 0, 1.0).normalized()
	objets.lache_prise(d * fort + Vector3(0, 0.25 * fort, 0))
	_passe("")
	_repos = randf_range(0.0, 0.35)


## Couché, le jouet entre les pattes, il le mordille.
func _mord() -> void:
	var a := chat.allure
	if chat.etat != "couche":
		chat.va("couche", 0.75)
		_de = _ou
	var k := smoothstep(0.0, 1.0, a.progres)
	var but := chat.position + _autour(0.0, 0.0, 0.360)
	but.y = objets.rayon() + objets.dessous()
	objets.va_en(_de.lerp(but, k) + Vector3(0, 0.004 * k * absf(sin(_t * 5.0)), 0))
	_serre(40.0)
	a.prise.penche = k * (0.92 + 0.08 * sin(_t * 6.3))
	a.gestes.serre = k * (0.50 + 0.28 * sin(_t * 12.6))
	if _on_tire(chat.get_process_delta_time()):
		return
	if _t > _dure:
		if randf() < 0.5:
			_passe("roule", randf_range(3.5, 5.5))
		else:
			_lache(randf_range(0.5, 1.1))


## Il bascule sur le dos sans lâcher le jouet, le serre et le mitraille des pattes arrière.
func _roule(delta: float) -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat not in ["couche", "ventre"]:
		if a.vitesse < 0.1:
			chat.va("couche", 0.42)
			_de = _ou
		return
	if chat.etat == "couche":
		if a.progres < 0.85:
			_serre(40.0)
			return
		_t = 0.0
		_de = _ou
		chat.va("ventre", 0.85)
	var k := smoothstep(0.10, 0.95, a.progres)
	var danse := Vector3(sin(_t * 3.1) * 0.012, sin(_t * 4.3) * 0.010, cos(_t * 2.3) * 0.010)
	var but := chat.position + _autour(danse.x, 0.262 + danse.y, 0.225 + danse.z)
	var arc := Vector3(0, 0.05, 0) * sin(PI * k)
	objets.va_en(_de.lerp(but, k) + arc)
	var p := a.prise
	p.pli = 34.0
	for i in 2:  # sur le dos, sa gauche passe de l'autre côté
		var s := (1.0 - 2.0 * i) * lerpf(1.0, -1.0, smoothstep(0.35, 0.65, a.progres))
		p.touche(i, _ou, _autour(s, 0.35 - 0.5 * k, 0.1).normalized(), objets.rayon(), 45.0)
	p.penche = 0.0
	p.pedale = move_toward(p.pedale, 1.0 if a.progres > 0.9 and _t > 1.1 else 0.0, delta * 3.0)
	a.gestes.serre = 0.45 * k * maxf(sin(_t * 9.0), 0.0)
	if _on_tire(delta):
		chat.va("couche", 0.6)
		return
	if _t < _dure:
		return
	# d'un coup de pattes arrière, il l'envoie valser
	var d := _autour(randf_range(-1.0, 1.0), 0, randf_range(-0.2, 1.0)).normalized()
	objets.lache_prise(d * randf_range(0.7, 1.3) + Vector3(0, 0.9, 0))
	_passe("")


## Il le prend dans sa gueule, te l'apporte la queue haute, le pose, et attend que tu relances.
func _rapporte(delta: float) -> void:
	var a := chat.allure
	if objets.dans == "pattes":
		_ramasse(delta)
		return
	if objets.dans != "gueule":  # tu le lui as repris
		_passe("")
		return
	a.gestes.serre = 0.62
	a.queue_haute = 1.0
	var devant := chat.lieux.accessible(Lieux.autour(Vector3(_de_ton_cote().x * 0.25, 0, 0)))
	var loin := (devant - chat.position) * Vector3(1, 0, 1)
	if chat.etat == "renifle":
		if _t < 0.25:
			return
		chat.va("marche", 0.42)
		a.suit(chat.lieux.courbe(a.place, a.cap, devant, _vers_toi()), 1.0, _vers_toi())
		return
	if (a.en_route() and loin.length() > 0.10) and _t < _dure:
		return
	_passe("pose", 0.5)


## Il lâche la balle, la suit du nez et referme la gueule dessus.
func _ramasse(delta: float) -> void:
	var a := chat.allure
	var ici := chat.position + _autour(0.0, 0.0, 0.320)
	ici.y = objets.rayon() + objets.dessous()
	objets.va_en(_ou.move_toward(ici, delta * 0.12))
	if chat.etat != "renifle":
		chat.va("renifle", 0.5)
	if _t < 0.16:
		_serre(40.0)
	else:
		a.prise.lache()
	a.prise.penche = 0.0
	a.gestes.serre = 0.85 * smoothstep(0.35, 0.9, a.progres)
	if a.progres >= 1.0 and _t > 0.6:
		objets.saisit("gueule")
		_t = 0.0


## Il baisse la tête, le pose devant toi, et s'assoit.
func _pose() -> void:
	var a := chat.allure
	a.stoppe()
	if chat.etat != "renifle":
		if a.vitesse < 0.12:
			chat.va("renifle", 0.5)
		return
	a.gestes.serre = 0.62
	if a.progres < 1.0:
		_t = 0.0
		return
	if objets.dans != "":
		rapporte += 1
		objets.lache_prise(_autour(0, 0.0, 0.10))
	if _t > 0.35:
		_passe("attend", randf_range(4.0, 6.5))
		chat.va("assis", 0.9)


func _de_ton_cote() -> Vector3:
	return chat.camera.global_basis.z if chat.camera else Vector3.BACK


func _vers_toi() -> float:
	return chat._vers_camera(chat.position)


## Assis devant toi, il te regarde, regarde le jouet, te regarde encore : « alors, tu lances ? »
func _attend() -> void:
	te_regarde = fposmod(_t, 2.6) < 1.7
	if _t > 0.9 and _t < 1.0 and not chat._voix.playing:
		chat.miaule(randf() < 0.5)
	if (_t > 0.8 and _file > 0.35) or objets.tient() or _t > _dure:
		_passe("")


## Il souffle : assis ou aplati, il ne quitte pas le jouet des yeux.
func _regarde() -> void:
	chat.allure.stoppe()
	if chat.etat == "marche" and chat.allure.vitesse < 0.08:
		chat.va("assis", 0.7)
	if _t > _dure or _file > 0.6:
		_passe("")


## Le milieu de sa bouche, dans la pièce.
func bouche_de_lui() -> Vector3:
	var i := chat.squelette.find_bone("tete")
	return chat._pres("tete", GUEULE - chat.squelette.get_bone_global_rest(i).origin)
