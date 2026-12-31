class_name NouvelAn
extends Node
## Le 31 décembre à minuit : on éteint, les chats s'installent à la fenêtre, on compte à rebours, et
## le ciel s'ouvre. Si on n'était pas là à minuit, le feu d'artifice attend le soir du premier.

const PREPARE := 26.0  ## les chats se mettent en place un peu avant (s)
const COMPTE := 10
const DURE := 74.0  ## le feu d'artifice (s)
const BOUQUET_FINAL := 13.0
const TARD := 3.0  ## jusqu'à quelle heure, dans la nuit du 31
const SOIR := 18  ## et à partir de quand, le premier janvier
const DEHORS := 13.0  ## au jardin, à quelle distance derrière la clôture (m)
const PAR_DELA := 0.22  ## à la fenêtre, juste devant le jardin peint (m)
## Ce qui s'ouvre à un moment précis : [quand, forme, x, y, taille, or ou non].
const PARTITION := [
	[0.0, "annee", 0.0, 0.62, 1.25, true],
	[0.35, "pivoine", -0.75, 0.30, 0.8, false],
	[0.55, "pivoine", 0.75, 0.30, 0.8, false],
	[10.0, "coeur", 0.0, 0.62, 1.05, false],
	[19.0, "patte", -0.45, 0.60, 0.95, true],
	[20.2, "patte", 0.50, 0.35, 0.85, true],
	[29.0, "chat", 0.0, 0.58, 1.15, true],
	[39.0, "saule", -0.55, 0.75, 1.1, true],
	[39.7, "saule", 0.55, 0.75, 1.1, true],
	[49.0, "coeur", -0.42, 0.62, 0.9, false],
	[50.1, "coeur", 0.42, 0.50, 0.9, false],
	[70.0, "chat", 0.0, 0.62, 1.3, true],
	[71.0, "saule", -0.8, 0.8, 1.0, true],
	[71.3, "saule", 0.8, 0.8, 1.0, true],
]

var s: Surprises
var feu: Artifice
var en_cours := false

var _t := 0.0  ## depuis minuit ; négatif : on compte
var _an := 0
var _veille := 0.0
var _prochain := 0.0
var _fait := 0
var _dit := 99
var _salle: Salle
var _piece := -1
var _large := 1.0
var _bas := 1.0
var _haut := 2.0
var _taille := 0.5
var _vers := Vector3(0, 1, 0)  ## où regarde la vue
var _lacet := 0.0
var _tangage := 0.0
var _k := 0.0
var _dirige := false
var _vraie := false  ## le vrai minuit : on suit l'horloge
var _combien := 0  ## ceux qui sont assis
var _ici := []
var _places := {}  ## chat -> où il s'assoit
var _t_rappel := 0.0
var _noir := false
var _decompte: Decompte
var _lueur := Color.BLACK


func _init(les: Surprises) -> void:
	s = les
	name = "NouvelAn"


func _process(delta: float) -> void:
	_k = move_toward(_k, 1.0 if en_cours and _dirige else 0.0, delta * 0.5)
	if en_cours:
		_vit(delta)
		return
	_veille -= delta
	if _veille > 0.0 or not Fetes.actives:
		return
	_veille = 0.25
	_regarde()


## Est-ce bientôt l'heure ?
func _regarde() -> void:
	var d := Fetes.date()
	if d.month == 12 and d.day == 31:
		_an = int(d.year) + 1
		var reste := Fetes.avant_minuit(d)
		if d.hour >= 17 and reste > 120.0 and s.libre():
			_annonce()
		if reste <= 200.0 and not _vu() and s.chez_nous():
			var balou: Balou = s.salon.maison.balou
			balou._attend = maxf(balou._attend, 240.0)  # il viendra un autre jour
		if reste <= 100.0 and not _vu() and s.tranquille():
			_appelle_tout_le_monde()
		if reste <= PREPARE and not _vu() and _pret():
			_commence(-reste)
	elif d.month == 1 and d.day == 1:
		_an = int(d.year)
		if not _vu() and _pret() and (d.hour < TARD or d.hour >= SOIR):
			_commence(-3.4 if d.hour >= TARD else -5.4)


## On n'attend que la fin d'une phrase, ou qu'on ait posé le chat : une page, elle, se referme.
func _pret() -> bool:
	if not s.chez_nous() or s.salon.ui.pris():
		return false
	return not s.salon.maison.balou.la() and not s.salon.chat.porter.actif


## Celui qui est de l'autre côté du mur rentre à temps.
func _appelle_tout_le_monde() -> void:
	var allees: Allees = s.salon.maison.allees
	var c := allees.absent()
	if c == null or allees._attendu == c:
		return
	allees.appelle(c)
	allees._t[c.qui] = 0.0


func _vu() -> bool:
	return int(s.salon.partie.sait.get("nouvel_an", 0)) == _an


func _annonce() -> void:
	var sait: Dictionary = s.salon.partie.sait
	if int(sait.get("nouvel_an_dit", 0)) == _an or s.salon._calme < 4.0 or not sait.has("appelle"):
		return
	sait["nouvel_an_dit"] = _an
	s.salon.ui.bulle(
		"Ce soir, à minuit pile, viens ici :\nregarde par la fenêtre…", Luciano.portrait(""), 5.0
	)
	s.salon.sauve()


# ---------------------------------------------------------------- la fête


## t : où on en est, minuit étant zéro.
func _commence(t: float) -> void:
	en_cours = true
	_t = t
	_fait = 0
	_dit = 99
	_prochain = 3.2
	_dirige = true
	_vraie = t < -PREPARE * 0.3 or Fetes.avant_minuit() >= 0.0
	Heure.choix = "nuit"  # même pour qui garde toujours le plein jour chez soi
	_appelle_tout_le_monde()
	s.salon.objets.range_tout()
	if not s.salon.ui.a_la_maison():
		s.salon.ui.maison()
	s.salon.ui.fete = true
	s.salon.ui.efface_bulle()
	feu = Artifice.new(_an)
	s.salon.ui.vue.add_child(feu)
	_decompte = Decompte.new()
	s.salon.ui.add_child(_decompte)
	_s_installe()


## Face à la plus grande vitre ; ou, au jardin, face à la clôture du fond.
func _s_installe() -> void:
	_salle = s.salon.piece.salle
	_piece = s.salon.partie.foyer.ou
	feu.visible = true
	if s.salon.maison.allees.au_jardin():
		var c := _salle.bornes.get_center()
		var fond := _salle.sur_le_mur(0, c.x, 0.0, -DEHORS)
		feu.transform = Transform3D(Basis.IDENTITY, fond)
		feu.pinceau(0.052)
		feu.loin = 0.25
		_cadre(4.0, 4.4, 8.4, 1.9)
		var ou := Vector3(c.x, 0, c.y - 0.6)
		_vers = ou + Vector3(0, 0.95, 0)
		_lacet = 0.0
		_tangage = -0.25  # à ras de l'herbe, le nez en l'air, comme eux
		_assieds(ou, Vector3(1, 0, 0), PI)
		return
	var l := _salle.vitres()
	if l.is_empty():  # pas une fenêtre : on sort
		var j: int = s.salon.partie.foyer.rang(Foyer.JARDIN)
		if j >= 0:
			s.salon.maison._y_va(j)
			_s_installe()
		return
	var v: Dictionary = l[0]
	var n: Vector3 = Salle.VERS[v.m]
	var base := Basis((-n).cross(Vector3.UP), Vector3.UP, n)
	feu.transform = Transform3D(base, _salle.sur_le_mur(v.m, v.u, 0.0, PAR_DELA - Salle.DEHORS))
	feu.pinceau(0.0115)
	feu.loin = 0.62
	var grand: float = clampf(v.demi / 0.75, 0.8, 1.5)
	_cadre(v.demi * 1.0, 1.0, v.haut - 0.35, 0.40 * grand)
	var sol := _salle.sur_le_mur(v.m, v.u, 0.0, 0.62)
	_vers = _salle.sur_le_mur(v.m, v.u, 0.0, 0.5) + Vector3(0, 0.78, 0)
	_lacet = atan2(n.x, n.z)
	_tangage = 0.035
	_assieds(sol, base.x, atan2(-n.x, -n.z))


func _cadre(large: float, bas: float, haut: float, taille: float) -> void:
	_large = large
	_bas = bas
	_haut = haut
	_taille = taille
	feu.depart = bas - taille * 1.4


## Tous les deux assis côte à côte, le nez en l'air.
func _assieds(ou: Vector3, cote: Vector3, cap: float) -> void:
	var passe: Chat = s.salon.maison.allees._qui  # celui-là finit d'abord de passer la chatière
	var l: Array = s.salon.duo.chats.filter(func(c: Chat) -> bool: return c.visible and c != passe)
	_combien = l.size()
	_ici = [ou, cote, cap]
	l.sort_custom(
		func(a: Chat, b: Chat) -> bool: return a.position.dot(cote) < b.position.dot(cote)
	)
	_places.clear()
	for i in l.size():
		var c: Chat = l[i]
		var x := (i - (l.size() - 1) * 0.5) * 0.52
		_places[c] = c.lieux.accessible(ou + cote * x)
		_a_sa_place(c)


func _a_sa_place(c: Chat) -> void:
	var la: Vector3 = _places[c]
	var deja: bool = c.etat == "assis" and c.position.distance_to(la) < 0.35
	c.oublie()
	if deja:
		pass
	elif c.etage != Lieux.SOL:
		c._plan.append_array(Envies.descend(c.etage))
	elif c.etat in Chat.PAR_COUCHE:
		c._plan.append(Envies.pose("couche", 1.0, 0.2))
	if not deja:
		c._plan.append({fais = "va", vers = la, allure = 0.95, cap = _ici[2]})
	var reste := maxf(DURE + 14.0 - _t, 1.0)
	c._plan.append(Envies.pose("assis", 1.0, reste).merged({fete = true}))


## Un jeu à deux, une caresse, une envie de sortir : il s'est égaré, on le rappelle.
func _rappelle(delta: float) -> void:
	_t_rappel -= delta
	var allees: Allees = s.salon.maison.allees
	for c: Chat in s.salon.duo.chats:
		allees._t[c.qui] = maxf(allees._t.get(c.qui, 0.0), 25.0)
	if _t_rappel > 0.0 or _t > DURE - 6.0:
		return
	_t_rappel = 0.6
	for c: Chat in s.salon.duo.chats:
		var libre: bool = not (
			c == allees._qui
			or c.porter.actif
			or c.cascade.actif()
			or c.allure.saut > 0.0
			or c._caresse > 0.05
			or c._va_sauter()
		)
		var y_va: bool = (
			c._etape.has("fete") or c._plan.any(func(e: Dictionary) -> bool: return e.has("fete"))
		)
		if libre and not y_va and _places.has(c):
			_a_sa_place(c)


func _vit(delta: float) -> void:
	var avant := _t
	_t += delta
	if _vraie and _t < 0.0:
		_t = minf(-Fetes.avant_minuit(), 0.0) if Fetes.avant_minuit() >= 0.0 else 0.0
	if not s.chez_nous():
		_finit(false)
		return
	if s.salon.partie.foyer.ou != _piece:
		_s_installe()
	var allees: Allees = s.salon.maison.allees
	if s.salon.duo.chats.size() > _combien and not allees.en_travers():
		_assieds(_ici[0], _ici[1], _ici[2])
	_rappelle(delta)
	_eteins(_t > -COMPTE and _t < DURE + 1.5)
	if _t < 0.0:
		_compte()
	else:
		if avant < 0.0:
			_minuit()
		_tire(delta)
	_eclaire()
	_ils_regardent()
	_tourne_la_vue()
	if _t > DURE + 3.5 and feu.fini():
		_finit(true)


func _compte() -> void:
	var n := ceili(-_t)
	if n > COMPTE or n == _dit:
		return
	_dit = n
	_decompte.montre(str(n))
	Bruitages.joue("decompte", 0.55, 1.0 if n > 3 else 1.12)


func _minuit() -> void:
	s.salon.partie.sait["nouvel_an"] = _an
	_decompte.crie("Bonne année !")
	Bruitages.joue("minuit", 0.9)
	Input.vibrate_handheld(60)
	s.salon.sauve()


func _tire(delta: float) -> void:
	while _fait < PARTITION.size() and _t >= PARTITION[_fait][0]:
		var p: Array = PARTITION[_fait]
		_fait += 1
		_lance(p[1], p[2], p[3], p[4], Artifice.OR if p[5] else [])
	_prochain -= delta
	if _prochain > 0.0 or _t > DURE - 3.0:
		return
	var bientot: float = PARTITION[_fait][0] - _t if _fait < PARTITION.size() else 9.0
	if bientot < 1.3 and _t < DURE - BOUQUET_FINAL:  # on laisse le ciel libre à ce qui vient
		_prochain = bientot + 2.2
		return
	var fin := _t > DURE - BOUQUET_FINAL
	_prochain = randf_range(0.34, 0.55) if fin else randf_range(0.9, 1.9)
	var forme: String = ["pivoine", "pivoine", "pivoine", "saule", "anneau"].pick_random()
	_lance(forme, randf_range(-1, 1), randf(), randf_range(0.65, 1.0), [])


func _lance(forme: String, x: float, y: float, taille: float, couleurs: Array) -> void:
	if forme == "coeur":
		couleurs = [Color("ff5f86"), Color("ff9db0")]
	if feu.loin > 0.5 and forme in Artifice.DESSINS and forme != "annee":
		# derrière une vitre, un dessin se met au milieu d'un battant, pas derrière le montant
		x = 0.5 if x > 0.0 or x == 0.0 and _fait % 2 == 0 else -0.5
		taille = minf(taille, 0.92)
	var ou := Vector2(x * _large, lerpf(_bas, _haut, y))
	feu.tire(forme, ou, _taille * taille, couleurs)


## Toute la pièce prend la couleur du ciel, un instant.
func _eclaire() -> void:
	var c: Color = feu.lueur if feu.visible else Color.BLACK
	if c == _lueur:
		return
	_lueur = c
	var v := Vector3(c.r, c.g, c.b)
	v *= 1.0 / (1.0 + 0.55 * maxf(v.x, maxf(v.y, v.z)))  # au bouquet final, on ne s'éblouit pas
	s.salon.ui.cadre.material.set_shader_parameter("lueur", v * 0.72)
	s.salon.piece._lumieres.luit(v)


func _ils_regardent() -> void:
	if not feu.dernier.is_finite():
		return
	for c: Chat in s.salon.duo.chats:
		c._regard_libre = feu.dernier
		c._t_regard = 0.4


func _eteins(oui: bool) -> void:
	if oui == _noir or s.salon.maison.allees.au_jardin():
		return
	if s.salon.piece.allume(not oui) or not oui:
		_noir = oui
		Bruitages.joue("toc", 0.4)


## La vue se met derrière eux, face au ciel ; dès que tu la tournes toi-même, elle te laisse faire.
func _tourne_la_vue() -> void:
	if not _dirige:
		return
	var salon: Node3D = s.salon
	if salon._mode == "tourne" and salon._ecart > 40.0:
		_dirige = false
		return
	salon._t_vue = 0.0
	salon._lacet_voulu = salon._lacet + wrapf(_lacet - salon._lacet, -PI, PI)
	salon._tangage_voulu = _tangage
	salon._recul_voulu = salon.LOIN


func cadre(but: Vector3) -> Vector3:
	return but if _k <= 0.0 else but.lerp(_vers, smoothstep(0.0, 1.0, _k))


func _finit(jusqu_au_bout: bool) -> void:
	en_cours = false
	Heure.choix = s.salon.partie.heure
	s.salon.ui.fete = false
	_eteins(false)
	s.salon._tangage_voulu = maxf(s.salon._tangage_voulu, 0.14)
	feu.lueur = Color.BLACK
	_eclaire()
	feu.queue_free()
	feu = null
	_decompte.queue_free()
	_decompte = null
	if not jusqu_au_bout:
		return
	s.trouve("nouvel_an")
	var ui: Interface = s.salon.ui
	ui.luciano(
		"Bonne année !\nMa résolution : te faire sourire au moins autant que les chats.", "salut"
	)
	ui.luciano(
		"La leur : casser moins de verres.\nOn verra bien qui tient le plus longtemps.", "idee"
	)
	ui.luciano("Et à minuit, normalement, on s'embrasse.\nJe dis ça, je dis rien.", "coeur")
