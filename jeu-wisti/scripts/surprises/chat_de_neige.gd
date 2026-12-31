class_name ChatDeNeige
extends Node
## Quand il a vraiment neigé, quelqu'un a fait un chat de neige au jardin. Il porte des lunettes
## rondes, et on se demande bien à qui elles sont.

const QUOI := "chat_de_neige"
const ASSEZ := 0.35  ## de neige par terre
const PLACE := 0.42  ## ce qu'il lui faut de libre autour (m)
const PRES := 0.50  ## d'où un chat vient le renifler (m)

var la: Meuble = null
var en_cours := false
var _s: Surprises
var _t := 6.0
var _u := 0.0
var _qui: Chat = null
var _vu := false


func _init(s: Surprises) -> void:
	_s = s
	name = "ChatDeNeige"


## Le jardin vient de se montrer : s'il y a de la neige, il est là.
func apparait() -> void:
	var salle: Salle = _s.salon.piece.salle
	if is_instance_valid(la) and la.get_parent() == salle:
		return
	la = null
	if not salle.a_ciel_ouvert() or _s.salon.refuge or Meteo.nombres().w < ASSEZ:
		return
	var ou := _cherche(salle)
	if not ou.is_empty():
		la = salle.pose({i = QUOI, c = 0, x = ou.p.x, y = 0.0, z = ou.p.z, a = ou.a})


## On va déplacer les meubles : celui-là n'en est pas un.
func disparait() -> void:
	if is_instance_valid(la) and not la.is_queued_for_deletion():
		_s.salon.piece.salle.enleve(la)
	la = null
	en_cours = false


## Un peu devant une clôture, là où on le voit en entrant ; il regarde vers le milieu du jardin.
func _cherche(salle: Salle) -> Dictionary:
	var mieux := {}
	var note := -INF
	var devant: Vector3 = (-_s.salon.camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	for k in 3:
		var b := salle.bouts(k)
		for i in 9:
			for loin: float in [1.1, 1.6, 2.2]:
				var p := salle.sur_le_mur(k, lerpf(b.x + 0.8, b.y - 0.8, i / 8.0), 0.0, loin)
				var q := Vector2(p.x, p.z)
				if Lieux.meubles(q) < PLACE or not _s.salon.chat.lieux.on_y_va(q):
					continue
				var vers := (p - Lieux.centre()) * Vector3(1, 0, 1)
				var n := vers.normalized().dot(devant) - 0.12 * loin
				n -= 0.6 * maxf(0.7 - Lieux.meubles(q), 0.0)
				if n > note:
					note = n
					mieux = {p = p, a = atan2(-vers.x, -vers.z)}
	return mieux


func _process(delta: float) -> void:
	if en_cours:
		_u += delta
		if is_instance_valid(la):
			_s.montre(la.position + Vector3(0, 0.36, 0))
		if _u > 14.0 or not is_instance_valid(la) or _qui._etape.get("objet", null) != self:
			en_cours = _u < 9.0 and is_instance_valid(la) and _vient_encore()
	_t -= delta
	if _t > 0.0:
		return
	_t = 5.0
	if not is_instance_valid(la) or _vu or not _s.libre() or _s.scene():
		return
	_va_le_sentir()


func _vient_encore() -> bool:
	return _qui._plan.any(func(e: Dictionary) -> bool: return e.get("objet", null) == self)


## Un des chats va voir de plus près cet inconnu qui ne bouge pas.
func _va_le_sentir() -> void:
	var l: Array = _s.salon.duo.chats.filter(Duo.dispo)
	if l.is_empty():
		return
	_vu = true
	_qui = l[0]
	var vers := la.basis.z
	var ou := la.position + vers * PRES
	if not _qui.lieux.on_y_va(Vector2(ou.x, ou.z)):
		return
	_qui.oublie()
	if _qui.etat in Chat.PAR_COUCHE:
		_qui._plan.append(Envies.pose("couche", 0.8, 0.1))
	_qui._plan.append_array(Envies.descend(_qui.etage))
	var cap := atan2(-vers.x, -vers.z)
	_qui._plan.append({fais = "va", vers = ou, allure = 0.45, cap = cap, nez = true})
	_qui._plan.append({fais = "scene", de = _le_sent, objet = self})
	en_cours = true
	_u = 0.0
	_s.salon.ui.bulle("Tiens ? Un chat de neige…\nMais à qui sont ces lunettes ?", "", 5.0)


func _le_sent(_delta: float) -> bool:
	if not is_instance_valid(la):
		return true
	var t: float = _qui._t_etape
	if _qui.etat != "debout" and t < 3.4:
		_qui.va("debout", 0.5)
	_qui._regard_libre = la.position + Vector3(0, 0.46, 0) + la.basis.z * 0.15
	_qui._t_regard = 0.5
	if t > 0.5 and t < 0.6:
		_qui.allure.gestes.fait("hume", 1.8)
	if t > 3.4:  # il s'assoit à côté, et te regarde : « tu le connais, toi ? »
		_qui.miaule(true)
		_qui._plan.append(Envies.pose("assis", 0.8, 5.0))
		return true
	return false


## On le touche : la neige s'envole un peu, et Luciano reconnaît ses lunettes.
func touche(p: Vector2) -> bool:
	if not is_instance_valid(la) or not la.visible or not _s.libre():
		return false
	var cam: Camera3D = _s.salon.camera
	var o := cam.project_ray_origin(p)
	var v := cam.project_ray_normal(p)
	var ici := Vector3.INF
	var pres := 0.21
	for h: float in [0.15, 0.32, 0.50]:
		var c := la.position + Vector3(0, h, 0)
		var q := o + v * maxf((c - o).dot(v), 0.0)
		if q.distance_to(c) < pres:
			pres = q.distance_to(c)
			ici = c
	if not ici.is_finite():
		return false
	_s.salon.effets.poussiere(ici + la.basis.z * 0.12, 0.8)
	Bruits.joue("tinte")
	var sait: Dictionary = _s.salon.partie.sait
	if sait.get("lunettes_de_neige", false) or not Luciano.existe():
		_s.trouve("neige")
		return true
	sait["lunettes_de_neige"] = true
	_s.salon.ui.luciano(
		(
			"Ah, tu l'as trouvé ! Je lui ai prêté mes lunettes de rechange.\n"
			+ "Il ne voyait pas les chats arriver."
		),
		"montre",
		_et_ton_echarpe
	)
	return true


func _et_ton_echarpe() -> void:
	_s.salon.ui.luciano(
		"Toi aussi, mets une écharpe.\nSinon, je vais être obligé de te réchauffer moi-même.",
		"rougit",
		_s.trouve.bind("neige")
	)
