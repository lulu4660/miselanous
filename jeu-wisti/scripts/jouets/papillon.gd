class_name Papillon
extends Node3D
## Un papillon est entré. Le jour, il visite les plantes ; la nuit, il tourne autour de la lanterne.
## Wisti le suit des yeux, le chasse... et parfois c'est le papillon qui l'attrape.

signal sur_le_nez

enum { PARTI, ARRIVE, DANSE, REMONTE, NEZ, SORT }

const NEZ_OU := Vector3(0, -0.004, 0.1225)  ## où il se pose, dans le repère de sa tête
const VOLE := 1.4  ## en l'air, on le voit de loin
const AU_NEZ := 0.92  ## sur la truffe, il laisse voir ses yeux
const CHASSE := 13.0  ## combien de temps il se laisse poursuivre (s)

var chat: Chat
var etat := PARTI

var _corps: Node3D
var _porte := Vector3.ZERO  ## par où il est entré : le haut d'une fenêtre
var _visite := Vector3.ZERO  ## autour de quoi il danse : une fleur, ou une lampe la nuit
var _vit := Vector3.ZERO
var _t := 0.0
var _vie := 0.0
var _ou_nez := Vector3.ZERO
var _suite := true  ## il finira sur son nez


func _init(c: Chat) -> void:
	chat = c
	# sa tête suit son regard au tout dernier moment : le papillon posé dessus aussi
	c.vivant.modification_processed.connect(_colle)


func _colle() -> void:
	if etat == NEZ:
		_corps.global_position = _nez()
		_pose_au_nez(1.0)
	elif etat == REMONTE:
		_ou_nez = _nez()


func la() -> bool:
	return etat != PARTI


func ou() -> Vector3:
	return _corps.position if _corps else Vector3.INF


## Il entre.
func entre() -> void:
	if _corps:
		_corps.queue_free()
	var nuit := Heure.nuit() > 0.5
	_corps = Bestioles.papillon(self, Bestioles.sorte())
	_corps.scale = Vector3.ONE * VOLE
	_repere()
	_corps.position = _porte
	_vit = Vector3(0.2, -0.1, 0.3)
	_suite = true
	_passe(ARRIVE)


## Il s'en va tout de suite (on sort un jouet, on part en balade).
func file() -> void:
	if etat in [PARTI, SORT]:
		return
	_lache_le()
	_passe(SORT)


func disparait() -> void:
	_lache_le()
	if _corps:
		_corps.queue_free()
		_corps = null
	etat = PARTI


func _lache_le() -> void:
	if etat == DANSE:
		chat.plumeau = Vector3.INF


func _passe(quoi: int) -> void:
	etat = quoi
	_t = 0.0


# ---------------------------------------------------------------- ce que fait Wisti


## Il l'a vu : il ne le quitte plus des yeux. Vrai quand le papillon descend jouer.
func guette(_delta: float) -> bool:
	if not chat._etape.has("parti"):
		chat._etape.parti = true
		if etat == PARTI:
			entre()
	if etat != ARRIVE:
		return true
	chat._regard_libre = _corps.position
	chat._t_regard = 0.4
	return false


## Il est sur son nez. Surtout, ne plus bouger.
func se_pose(_delta: float) -> bool:
	if etat not in [REMONTE, NEZ]:
		return true
	chat._regard_libre = _corps.position if etat == REMONTE and _t < 1.6 else Vector3.INF
	chat._t_regard = 1.0
	return false


func _process(delta: float) -> void:
	if etat == PARTI:
		return
	_t += delta
	_vie += delta
	match etat:
		ARRIVE:
			_vole(_autour(), 2.2, 1.0, delta)
			if _t > 5.0:
				_descend()
		DANSE:
			_danse(delta)
		REMONTE:
			_vient_au_nez(delta)
		NEZ:
			_reste_au_nez()
		SORT:
			_vole(_porte + (_porte - Lieux.centre()) * 0.3, 1.6, 1.1, delta)
			if _t > 3.2:
				disparait()


## Par où il entre, et ce qui l'attire dans cette pièce-ci.
func _repere() -> void:
	var s: Salle = Lieux.chez.salle
	var vitres := s.vitres()
	var ici := Lieux.centre()
	if vitres.is_empty():
		_porte = Vector3(ici.x - 1.2, s.haut - 0.7, s.bornes.position.y + 0.3)
	else:
		var v: Dictionary = vitres[0]
		_porte = s.sur_le_mur(v.m, v.u - v.demi * 0.55, minf(v.haut, 1.75), 0.28)
	_visite = ici + Vector3(0.1, 0.62, -0.9)
	var pres := INF
	if Heure.nuit() > 0.5:
		for q in s.lampes():
			if q.ou.y < 1.5 and ici.distance_to(q.ou) < pres:
				pres = ici.distance_to(q.ou)
				_visite = q.ou + (ici - q.ou).normalized() * 0.3
	else:
		for m in s.meubles:
			if m.ce.rayon == "plantes" and ici.distance_to(m.position) < pres:
				pres = ici.distance_to(m.position)
				_visite = m.position + (ici - m.position).normalized() * 0.4
				_visite.y = clampf(m.position.y + m.ce.taille[1], 0.35, 1.3)


## Autour de la lanterne ou des feuilles, en petits cercles fous.
func _autour() -> Vector3:
	var r := 0.20 + 0.05 * sin(_vie * 1.9)
	return _visite + Vector3(cos(_vie * 2.3) * r, 0.10 * sin(_vie * 3.1), sin(_vie * 2.3) * r)


func _descend() -> void:
	if chat._joue() or chat.porter.actif or chat.cascade.actif():
		_passe(SORT)
		return
	_passe(DANSE)


func _danse(delta: float) -> void:
	# caressé ou porté, il pense à autre chose
	var pris := chat.porter.actif or chat.main_dessus or chat.etage != Lieux.SOL
	if pris and _t > 1.0 or _t > CHASSE:
		chat.plumeau = Vector3.INF
		if pris or not _suite:
			_passe(SORT)
			return
		_passe(REMONTE)
		chat.oublie()
		chat._plan = [{fais = "tourne", cap = "toi"}, Envies.pose("assis", 0.9, 0.3)]
		chat._plan.append({fais = "farce", de = se_pose})
		chat._plan.append({fais = "reste", dure = 0.9, ebroue = true})
		chat._plan.append(Envies.pose("assis", 0.8, randf_range(3.0, 5.0)))
		return
	var devant := chat.global_basis.z
	var tour := Vector3(sin(_vie * 1.7), 0, cos(_vie * 1.25)) * 0.32
	var but := (
		chat.position.lerp(Lieux.autour(Vector3(0.05, 0, -0.25)), 0.45) + devant * 0.45 + tour
	)
	but.y = 0.0
	but = Coins.dedans(but, 0.9)
	but = chat.lieux.accessible(but)
	but.y = 0.14 + 0.20 * absf(sin(_vie * 0.85))
	_vole(but, 5.0, 2.0, delta)
	chat.plumeau = _corps.position


func _vient_au_nez(delta: float) -> void:
	if not _tranquille():
		_passe(SORT)
		return
	var nez := _ou_nez
	var assis: bool = chat.etat == "assis" and chat.allure.progres > 0.9
	if not assis or _t < 1.6:
		_vole(nez + Vector3(0.05 * sin(_vie * 3.0), 0.26, 0) + _face() * 0.16, 4.0, 1.4, delta)
		if _t > 9.0:
			_passe(SORT)
		return
	var d := nez - _corps.position
	_corps.position += d * (1.0 - exp(-delta * 5.0))
	_pose_au_nez(1.0 - exp(-delta * 7.0))
	Bestioles.bat_des_ailes(_corps, _vie, 1.0)
	if d.length() < 0.006:
		_passe(NEZ)
		sur_le_nez.emit()


func _reste_au_nez() -> void:
	# posé, il ouvre et ferme ses ailes tout doucement
	var o := 0.52 + 0.40 * sin(_t * 2.6)
	(_corps.get_child(0) as Node3D).rotation.z = o
	(_corps.get_child(1) as Node3D).rotation.z = -o
	if _t > 3.4 or not _tranquille():
		Bruitages.joue("eternue", 0.55, 1.0)
		_vit = _face() * 0.7 + Vector3(0.1, 0.7, 0)
		_passe(SORT)


## Debout sur sa truffe, la tête en l'air, les ailes grandes ouvertes devant ses yeux.
func _pose_au_nez(k: float) -> void:
	var face := _face()
	var avant := (Vector3.UP * 0.86 - face * 0.5).normalized()
	var dos := (face - avant * face.dot(avant)).normalized()
	var tour := Basis(dos.cross(-avant), dos, -avant)
	var taille := lerpf(_corps.scale.x, AU_NEZ, k)
	var ici := Basis(_corps.quaternion).slerp(tour, k)
	_corps.basis = ici.scaled(Vector3.ONE * taille)


func _tranquille() -> bool:
	return not (chat.porter.actif or chat.cascade.actif() or chat._joue())


func _face() -> Vector3:
	var a := _cap_du_nez()
	return Vector3(sin(a), 0, cos(a))


func _nez() -> Vector3:
	return chat._pres("tete", NEZ_OU)


func _cap_du_nez() -> float:
	var d := _nez() - chat._os("tete")
	return atan2(d.x, d.z)


func _vole(but: Vector3, force: float, vite: float, delta: float) -> void:
	_vit += (but - _corps.position) * force * delta
	_vit *= exp(-delta * 2.2)
	_vit = _vit.limit_length(vite)
	_corps.position += _vit * delta + Vector3(0, 0.18 * sin(_vie * 9.0) * delta, 0)
	_corps.position.y = maxf(_corps.position.y, 0.05)
	if Vector2(_vit.x, _vit.z).length() > 0.02:
		var cap := atan2(-_vit.x, -_vit.z)
		cap = lerp_angle(_corps.rotation.y, cap, 1.0 - exp(-delta * 5.0))
		_corps.rotation = Vector3(_corps.rotation.x * exp(-delta * 6.0), cap, 0.0)
	Bestioles.bat_des_ailes(_corps, _vie, 1.35)
