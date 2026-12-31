class_name Proie
extends RefCounted
## Dehors, il chasse ce qui bouge tout seul, un papillon ou des feuilles : il guette, rampe, bondit,
## et donne des coups de patte.

var rampe := 0.0  ## 1 : il s'approche ventre à terre

var _affut := 0.0  ## depuis combien de temps il guette
var _sous_le_nez := 0.0  ## depuis quand la proie est à portée de patte (négatif : partie)
var _file := 0.0  ## vitesse de la proie, en m/s
var _coups := 0  ## coups de patte donnés d'affilée
var _vise := 0.0  ## il a décidé de s'aplatir : il s'arrête, même si elle bouge encore
var _repos := 0.0
var _detour := 0.0  ## avant de chercher à nouveau par où passer
var _avant := Vector3.INF
var _c: Chat


func chasse(c: Chat, delta: float) -> void:
	_c = c
	rampe = 0.0
	_repos -= delta
	var a := c.allure
	if _avant.is_finite():
		var saut := c.plumeau.distance_to(_avant) / maxf(delta, 0.001)
		_file = lerpf(_file, saut, 1.0 - exp(-delta * 5.0))
	_avant = c.plumeau
	if c.etat in Chat.COUCHEES:
		if a.progres >= 1.0:
			c.va("couche" if c.etat in Chat.PAR_COUCHE else "debout", 0.8)
		return
	if c.etat in ["etire", "gratte", "renifle", "toilette", "mange", "joue", "dresse"]:
		c.va("debout", 0.5)
		return
	if c.etat == "patte":
		if a.temps > 1.35:
			c.va("assis", 0.35)
		return
	var p := c.lieux.accessible(Vector3(c.plumeau.x, 0, c.plumeau.z))
	var v := (p - c.position) * Vector3(1, 0, 1)
	var dist := v.length()
	var cap := atan2(v.x, v.z)
	var angle := absf(angle_difference(c.rotation.y, cap))
	if c.etat == "tapi":
		_guette(delta, v, dist, cap, angle)
		return
	# assis, il suit d'abord des yeux : il ne se relève pas au premier écart
	var a_portee := dist <= 0.46 and angle <= 0.9
	if c.etat == "assis":
		a_portee = dist <= 0.60 and angle <= 1.2
	_sous_le_nez = maxf(_sous_le_nez, 0.0) + delta if a_portee else minf(_sous_le_nez, 0.0) - delta
	if a_portee:
		_tout_pres(dist)
	else:
		_approche(delta, p, v, dist, cap, angle)


func _guette(delta: float, v: Vector3, dist: float, cap: float, angle: float) -> void:
	_affut += delta
	# prêt depuis assez longtemps, ou la proie lui passe sous le nez : il bondit
	var pret := _affut > 1.1 and dist > 0.40
	if _c.allure.progres >= 1.0 and dist < 0.52:
		pret = true
	var ici := Vector2(_c.position.x, _c.position.z)
	if dist < 0.22 or dist > 1.3 or not _c.lieux.voit(ici, ici + Vector2(v.x, v.z)):
		_c.va("debout", 0.35)
		_repos = 0.3
	elif pret and angle < 0.75:  # au besoin, il se tourne en l'air ; il retombe les pattes dessus
		_affut = 0.0
		_c.bondit(_c.position + v * ((dist - 0.24) / dist), cap)
	elif angle > 1.2 or _affut > 3.0:
		_c.va("marche", 0.3)
		_repos = 0.4


func _approche(delta: float, p: Vector3, v: Vector3, dist: float, cap: float, angle: float) -> void:
	if _c.etat == "assis" and (_repos > 0.0 or _sous_le_nez > -0.4 or _c.allure.temps < 1.6):
		return
	if _c.etat != "marche":
		_c.va("marche", 0.4)
	# elle est passée derrière un mur : il fait le tour
	var ici := Vector2(_c.position.x, _c.position.z)
	if not _c.lieux.voit(ici, Vector2(p.x, p.z)):
		_vise = 0.0
		_detour -= delta
		if _detour < 0.0 or not _c.allure.en_route():
			_detour = 0.2
			_c.allure.suit(_c.lieux.chemin(_c.position, p), 0.9)
		return
	# assez près et bien en face : il s'aplatit et vise
	if dist < 1.05 and dist > 0.40 and angle < 0.7 and _repos < 0.0:
		_vise = 0.7
	_vise -= delta
	if _vise > 0.0 and _repos < 0.0:
		_s_aplatit()
		return
	var but := p - v.normalized() * 0.30 if dist > 0.35 else _c.position
	# loin, il fonce ; à portée de bond, il rampe
	var guette := dist > 0.55 and dist < 1.35 and _repos < 0.8
	rampe = 1.0 if guette else 0.0
	_c.allure.suit(
		_c.lieux.chemin(_c.position, but), 0.42 if guette else (1.9 if dist > 0.9 else 0.8), cap
	)


func _tout_pres(dist: float) -> void:
	var a := _c.allure
	a.stoppe()
	if _c.etat in ["marche", "debout", "campe"]:
		# il ne s'assoit que si elle se calme sous son nez
		if a.vitesse < 0.05 and _sous_le_nez > 0.5 and _file < 0.45:
			_c.va("assis", 0.6)
			_repos = 0.5
		elif _file >= 0.45 and dist > 0.30 and _repos < 0.0:
			_s_aplatit()
	elif _c.etat == "assis" and a.progres >= 1.0 and _repos < 0.0:
		# quelques coups de patte, puis il se couche en affût pour bondir
		if _coups >= 2 and dist > 0.30 and randf() < 0.5:
			_s_aplatit()
			return
		_coups += 1
		_c.va("patte", 0.24)
		_repos = randf_range(1.7, 3.0)


func _s_aplatit() -> void:
	_c.allure.stoppe()
	if _c.allure.vitesse < 0.12:
		_affut = randf_range(-0.4, 0.4)  # parfois il hésite, parfois non
		_repos = randf_range(1.8, 4.0)
		_vise = 0.0
		_coups = 0
		_c.va("tapi", 0.35)
