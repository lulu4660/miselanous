class_name MatinDeBalou
extends Node
## Une gamelle qu'on laisse au jardin, et Balou y prend goût. Au bout de quelques fois, un matin, on
## le retrouve endormi dans l'herbe, les deux chats roulés en boule contre lui.

const GAMELLE := "gamelles"
const FOIS := 3  ## combien de fois il doit la trouver
const HEURES := Vector2(5.5, 11.5)
const DORT := 46.0  ## si personne ne le réveille (s)
const COTE := Vector3(1.0, 0, 0.85)  ## d'où on les regarde : de trois quarts, on voit son visage
const RECUL := 2.15
const APRES := -5  ## ensuite, il lui en faut bien plus pour revenir dormir
## Contre lui, dans son repère : devant ses pattes, et contre son ventre (m, à sa taille de chat).
const PLACES := [Vector3(0.335, 0, -0.10), Vector3(0.300, 0, 0.335)]

var en_cours := false
var _s: Surprises
var _t := 5.0
var _u := 0.0
var _reveil := -1.0
var _k := 0
var _ronfle := 1.0
var _eux: Array[Chat] = []
var _dit := false


func _init(s: Surprises) -> void:
	_s = s
	name = "MatinDeBalou"


func _ready() -> void:
	_s.salon.maison.balou.parti.connect(_il_est_parti)


# ---------------------------------------------------------------- la gamelle


## Y a-t-il une gamelle au jardin ?
func _servie() -> bool:
	var foyer: Foyer = _s.salon.partie.foyer
	var i := foyer.rang(Foyer.JARDIN)
	if i < 0:
		return false
	return foyer.pieces[i].objets.any(func(o: Dictionary) -> bool: return o.get("i", "") == GAMELLE)


func _il_est_parti() -> void:
	if en_cours:
		_laisse_les()
		return
	if _servie():
		_encore_une(Fetes.jour())
		var n: int = _s.salon.partie.sait.balou_gamelle
		var mots := "Tiens ? La gamelle du jardin\nest vide. Balou s'est servi !"
		if n > 1:
			mots = "Balou a encore vidé la gamelle\ndu jardin. Il s'y plaît, ici…"
		_s.salon.ui.bulle(mots, "portrait_balou", 4.0)


func _encore_une(jour: String) -> void:
	var sait: Dictionary = _s.salon.partie.sait
	sait["balou_gamelle"] = int(sait.get("balou_gamelle", 0)) + 1
	sait["balou_jour"] = jour


## Est-ce ce matin ?
func ce_matin() -> bool:
	var sait: Dictionary = _s.salon.partie.sait
	var h := Heure.maintenant()
	var n := Meteo.nombres()
	return (
		int(sait.get("balou_gamelle", 0)) >= FOIS
		and sait.get("balou_jour", "") != Fetes.jour()
		and _servie()
		and Balou.existe()
		and h > HEURES.x
		and h < HEURES.y
		and maxf(n.y, n.z) < 0.05
		and n.w < 0.35
	)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or en_cours:
		return
	_t = 3.0
	if not _s.libre() or _s.scene() or not Balou.existe():
		return
	var sait: Dictionary = _s.salon.partie.sait
	if _servie() and sait.get("balou_nuit", "") != Fetes.jour():
		# une nuit de plus : quelqu'un est passé
		if sait.has("balou_nuit") and sait.get("balou", false):
			_encore_une(sait.balou_nuit)
		sait["balou_nuit"] = Fetes.jour()
	if not _dit and ce_matin() and not _s.salon.piece.salle.a_ciel_ouvert():
		_dit = true
		_s.salon.ui.bulle("Écoute… On dirait que quelqu'un\nronfle, au jardin.", "", 4.5)
		Bruitages.joue("ronfle_chien", 0.30, 1.0)


# ---------------------------------------------------------------- le matin


## On sort au jardin : tout est déjà en place derrière le rideau.
func change_de_piece() -> void:
	if en_cours:
		_s.salon.maison.balou.efface()
		_laisse_les()
	elif _s.salon.piece.salle.a_ciel_ouvert() and ce_matin():
		commence()


func commence() -> bool:
	var salon: Node3D = _s.salon
	var allees: Allees = salon.maison.allees
	if allees.tous.size() < 2:
		return false
	var l := _cherche_la_place()
	if l.is_empty() or not salon.maison.balou.est_deja_la(l.ou, l.cap, _dort):
		return false
	for c in allees.tous:
		if allees.absent() == c:
			allees.installe(c)
	_eux.assign(allees.tous)
	_eux.sort_custom(func(a: Chat, b: Chat) -> bool: return a.taille > b.taille)
	for i in 2:
		var c: Chat = _eux[i]
		c.energie = minf(c.energie, 0.35)
		Duo.met(c, "rond", l.places[i], l.cap + [-0.15, -0.5][i])
		c._plan.append({fais = "reste", dure = 600.0, objet = self})
	en_cours = true
	_u = 0.0
	_k = 0
	_reveil = -1.0
	_ronfle = 2.0
	salon._lacet_voulu = l.lacet
	salon._tangage_voulu = 0.42
	salon._recul_voulu = RECUL
	return true


## Un coin d'herbe assez grand pour trois, qu'on voit bien.
func _cherche_la_place() -> Dictionary:
	var a: Chat = _s.salon.chat
	var mieux := {}
	var note := -INF
	for x in range(-6, 7):
		for z in range(-6, 7):
			var p := Lieux.centre() + Vector3(x, 0, z) * 0.35
			if Lieux.meubles(Vector2(p.x, p.z)) < 0.30 or not a.lieux.on_y_va(Vector2(p.x, p.z)):
				continue
			for k in 8:
				var cap := k * PI * 0.25
				var g := _tiennent(a, p, cap)
				g -= Vector2(x, z).length() * 0.02
				if g > note:
					note = g
					mieux = {ou = p, cap = cap}
	if note < -1.0:
		return {}
	var b := Basis(Vector3.UP, mieux.cap)
	mieux["places"] = PLACES.map(func(q: Vector3) -> Vector3: return mieux.ou + b * q)
	var de := b * COTE
	mieux["lacet"] = atan2(de.x, de.z)
	return mieux


func _tiennent(c: Chat, p: Vector3, cap: float) -> float:
	var b := Basis(Vector3.UP, cap)
	var pire := 0.5
	for q: Vector3 in [Vector3(0, 0, 0.55), Vector3(0, 0, -0.45), PLACES[0], PLACES[1]]:
		var la := p + b * q
		var v := Vector2(la.x, la.z)
		if not c.lieux.on_y_va(v):
			return -9.0
		pire = minf(pire, Lieux.meubles(v))
	if pire < 0.20:
		return -9.0
	# rien de haut entre eux et nous
	for loin: float in [0.8, 1.4]:
		var la := p + b * COTE.normalized() * loin
		pire = minf(pire, Lieux.meubles(Vector2(la.x, la.z)) + 0.1)
	return pire


## Ce que Balou fait jusqu'à ce qu'on le siffle : il dort, puis il s'éveille sans les bousculer.
func _dort(delta: float) -> bool:
	var corps: CorpsBalou = _s.salon.maison.balou.corps
	_u += delta
	corps.penche = 0.0
	corps.regarde = Vector3.INF
	_s.montre(corps.position + corps.basis * Vector3(0.10, 0.05, 0.10))
	if _s.salon._calme > 0.6:
		_s.salon._t_vue = 0.0
		_s.salon._recul_voulu = lerpf(_s.salon._recul_voulu, RECUL, 1.0 - exp(-delta * 4.0))
	if _reveil < 0.0:
		corps.pose = "dort"
		corps.oreilles = 0.30
		corps.souffle = 0.0
		_ronfle -= delta
		if _ronfle < 0.0:
			_ronfle = randf_range(3.9, 4.6)
			Bruitages.joue("ronfle_chien", 0.42, randf_range(0.96, 1.04), corps.position)
		if _k == 0 and _u > 2.0:
			_k = 1
			var mots := "Chut… Balou s'est endormi\navec Wisti et Bibou."
			_s.salon.ui.bulle(mots, "portrait_balou", 4.5)
		if _k == 1 and _u > 7.0:
			_k = 2
			_s.trouve("balou")
		if _u > DORT or (corps.joie > 0.9 and _u > 1.5):
			_reveil = 0.0
			corps.joie = 0.0
			_s.salon.partie.sait["balou_gamelle"] = APRES
		return false
	return _s_eveille(delta, corps)


func _s_eveille(delta: float, corps: CorpsBalou) -> bool:
	_reveil += delta
	var t := _reveil
	corps.vite_pose = 1.6 if t < 6.0 else 3.0
	corps.pose = "couche" if t < 6.6 else "debout"
	corps.oreilles = lerpf(0.30, -0.2, smoothstep(0.4, 1.6, t))
	corps.joie = 0.35 * smoothstep(1.6, 2.6, t)
	if t > 0.9 and t < 6.6:
		corps.regarde = _eux[1 if t < 3.4 else 0].visage()
	elif t >= 6.6:
		corps.regarde = _s.salon.camera.global_position
	if _k < 3 and t > 1.2:
		_k = 3
		Bruitages.joue("truffe", 0.4, 0.9, corps.position)
		_s.salon.ui.bulle(
			"Il se lève tout doucement,\npour ne pas les réveiller.", "portrait_balou", 4.0
		)
	return t > 8.4


## Balou est loin : ils finissent leur sieste, et la vie reprend.
func _laisse_les() -> void:
	en_cours = false
	for c in _eux:
		if c._etape.get("objet", null) == self:
			c._etape.dure = c._t_etape + randf_range(6.0, 12.0)
