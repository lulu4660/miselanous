class_name Rencontres
extends Node3D
## Tout ce qui peut arriver en chemin. Trois « ? » se voient sur la carte ; le reste se découvre.

## vue : de combien la caméra tourne autour de lui (0 : dans son dos, PI : en face) ;
## haut : de combien elle monte (radians) pour voir par-dessus.
const SORTES := {
	fontaine = {mots = "Il boit à la fontaine.", image = "vu_fontaine", vue = 2.2},
	etang = {mots = "Il guette les poissons rouges.", image = "vu_etang", vue = 0.7, haut = 0.24},
	banc = {mots = "Une petite pause près du banc.", image = "vu_banc", vue = 2.4},
	herbe = {mots = "De l'herbe à chat ! Il adore ça.", image = "vu_herbe", vue = 1.1},
	carton = {mots = "Un carton ! Il ne peut pas résister.", image = "vu_carton", vue = 2.7},
	papillon = {mots = "Un papillon !", image = "vu_papillon", vue = 1.0},
	oiseaux = {mots = "Chut… des oiseaux.", image = "vu_oiseaux", vue = 0.35, haut = 0.05},
	soleil = {mots = "Une flaque de soleil : il s'y étale.", image = "vu_soleil", vue = 2.2},
	voisin = {mots = "Il laisse son odeur sur le muret.", image = "vu_voisin", vue = 1.8},
	feuilles =
	{mots = "Une feuille s'envole : il la course !", image = "vu_feuilles", vue = 1.0, haut = 0.1},
	tresor = {mots = "Il a senti quelque chose…", image = "loupe", vue = 1.9},
}
const PLAT := Vector3(7.45, 0.0, 2.05)  ## la coupelle au pied de la fontaine
const CARTON := Vector3(12.0, 0.0, -9.95)
const PRES := {oiseaux = 3.3, papillon = 2.4, feuilles = 2.6}

var liste: Array[Dictionary] = []
var en_cours := {}

var _p: Promenade
var _t := 0.0
var _t_ici := 0.0
var _seul := RandomNumberGenerator.new()
var _t_filet := 0.0


func _init(p: Promenade, prevues: Array[Dictionary]) -> void:
	_p = p
	liste = prevues


## Tire au sort ce qui arrivera aujourd'hui. a : ce que Wisti a déjà trouvé.
static func tire() -> Array[Dictionary]:
	var lieux := PlanQuartier.LIEUX.duplicate()
	if Heure.nuit() > 0.5:  # le soleil est couché, et les oiseaux dorment
		lieux = lieux.filter(func(e: Array) -> bool: return e[0] not in ["soleil", "oiseaux"])
	lieux.shuffle()
	var pris := {}
	var l: Array[Dictionary] = []
	for e: Array in lieux:
		if pris.has(e[0]) or l.size() >= 7:
			continue
		pris[e[0]] = true
		l.append({quoi = e[0], ou = e[1], vu = l.size() < 3, fait = false})
	var coins := PlanQuartier.TRESORS.duplicate()
	coins.shuffle()
	for i in 4:
		var contient := "pieces"
		if i < 3:
			contient = Catalogue.TRESORS.keys().pick_random()
		l.append({quoi = "tresor", ou = coins[i], vu = false, fait = false, contient = contient})
	return l


## Une balade rapporte toujours quelque chose : au moins une lueur attend tout près du chemin tracé,
## et deux s'il est long. Les autres sont cachées ailleurs, pour ceux qui explorent.
static func au_passage(l: Array[Dictionary], chemin: PackedVector2Array, q: Quartier) -> void:
	var lueurs := l.filter(func(r: Dictionary) -> bool: return r.quoi == "tresor")
	if lueurs.is_empty() or chemin.size() < 8:
		return
	var longueur := 0.0
	for i in chemin.size() - 1:
		longueur += chemin[i].distance_to(chemin[i + 1])
	var parts := [randf_range(0.42, 0.55)]
	if longueur > 40.0:
		parts = [randf_range(0.28, 0.40), randf_range(0.62, 0.74)]
	for k in parts.size():
		var r: Dictionary = lueurs[0 if k == 0 else -1]
		var i := int(parts[k] * chemin.size())
		for essai in 72:  # au bord de l'allée, à l'écart du reste ; sinon, d'un peu moins loin
			var j := clampi(i + (essai % 24 / 2) * (1 if essai % 2 else -1), 2, chemin.size() - 3)
			var cote := (chemin[j + 1] - chemin[j - 1]).normalized().orthogonal()
			var p := chemin[j] + cote * randf_range(0.45, 0.75) * (1.0 if randf() < 0.5 else -1.0)
			var loin: float = [3.2, 2.2, 1.3][essai / 24]
			var seul := l.all(
				func(a: Dictionary) -> bool: return a == r or p.distance_to(a.ou) > loin
			)
			if seul and q.air(p) > 0.35:
				r.ou = p
				break


func _ready() -> void:
	for r in liste:
		installe(r)


## Met en place ce qui attend là : un papillon, trois oiseaux, une feuille, une lueur.
func installe(r: Dictionary) -> void:
	var ou := Vector3(r.ou.x, 0, r.ou.y)
	match r.quoi:
		"papillon":
			r.corps = Bestioles.papillon(self, Bestioles.sorte())
			r.corps.scale = Vector3.ONE * 1.55
			r.vit = Vector3.ZERO
			r.corps.position = ou + Vector3(0, 0.45, 0)
		"feuilles":
			r.corps = Bestioles.feuille(self)
			r.corps.scale = Vector3.ONE * 1.4
			r.corps.position = ou + Vector3(0, 0.01, 0)
			r.vit = Vector3.ZERO
		"oiseaux":
			r.corps = []
			for i in 3:
				var o := Bestioles.oiseau(self)
				o.scale = Vector3.ONE * 1.35
				o.position = _p.sur_terre(ou + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.42)
				o.rotation.y = randf() * TAU
				r.corps.append({n = o, t = randf() * 5.0, vol = -1.0, vers = Vector3.ZERO})
		"tresor":
			r.corps = Bestioles.lueur(self)
			r.corps.position += ou


# ---------------------------------------------------------------- à chaque image


func vit(delta: float) -> void:
	_t += delta
	_t_ici += delta
	for r in liste:
		match r.quoi:
			"papillon":
				_vole(r, delta)
			"feuilles":
				_roule(r, delta)
			"oiseaux":
				_picore(r, delta)
	if not en_cours.is_empty():
		_accompagne(delta)
		return
	_t_filet -= delta
	if _t_filet < 0.0:
		_t_filet = 1.0
		_ne_rentre_pas_bredouille()
	var ici := Vector2(_p.chat.position.x, _p.chat.position.z)
	for r in liste:
		if r.fait:
			continue
		var pres: float = PRES.get(r.quoi, 2.3)
		if r.quoi == "tresor":
			pres = 1.25
		elif _p.tenu():  # tu le guides : à toi de l'y conduire
			pres = minf(pres, 1.5)
		var loin := ici.distance_to(r.ou)
		# derrière un mur, il ne la voit pas
		if (
			loin < pres
			and _p.pret()
			and Lieux.voit(ici, r.ou.move_toward(ici, minf(0.45, loin / 2)))
		):
			_commence(r)
			return


## La maison approche et il n'a encore rien trouvé : une des lueurs l'attend un peu plus loin.
func _ne_rentre_pas_bredouille() -> void:
	var suite := _p.reste_du_chemin()
	if _p.avance() < 0.72 or suite.size() < 6 or not _p.bilan.tresors.is_empty():
		return
	for r in liste:
		if r.quoi != "tresor" or r.fait or r.contient == "pieces":
			continue
		if r.has("filet"):
			return
		for k in range(3, suite.size() - 2):
			var sens := (suite[k] - suite[k - 1]).normalized().orthogonal()
			for cote: float in [0.55, -0.55, 0.0]:
				var p := suite[k] + sens * cote
				if _p.quartier.air(p) > 0.35:
					(r.corps as Node3D).position += Vector3(p.x - r.ou.x, 0, p.y - r.ou.y)
					r.ou = p
					r.filet = true
					return


func _commence(r: Dictionary) -> void:
	r.fait = true
	en_cours = r
	_t_ici = 0.0
	var plan: Array[Dictionary] = []
	var ou := Vector3(r.ou.x, 0, r.ou.y)
	var de := _p.chat.position
	match r.quoi:
		"fontaine":
			_p.chat.allure.gestes.boit = true
			plan = Envies.mange(_p.chat, PLAT, PI * 0.5, "eau", 1.5)
		"etang":
			var cap := atan2(Quartier.ETANG.x - ou.x, Quartier.ETANG.y - ou.z)
			plan = [_va(ou, 0.42, cap), Envies.pose("assis", 1.1, 3.2)]
			for i in 3:
				plan.append(Envies.pose("patte", 0.24, 1.1))
				plan.append(Envies.pose("assis", 0.35, randf_range(0.6, 1.4)))
			plan.append(Envies.pose("assis", 0.4, 1.8))
		"banc":
			plan = [_va(ou, 0.5, INF), Envies.pose("assis", 1.2, 1.4)]
			plan.append_array([Envies.pose("toilette", 0.8, 7.0), Envies.pose("assis", 0.9, 1.2)])
		"herbe":
			plan = [_va(ou, 0.7, PI), Envies.pose("renifle", 0.7, 2.4), Envies.campe(3.2, 1.0)]
			plan.append_array([Envies.pose("couche", 1.2, 0.9), Envies.pose("ventre", 1.2, 5.5)])
			plan.append_array([Envies.pose("couche", 1.2, 0.8), Envies.pose("debout", 1.0, 0.4)])
		"carton":
			plan = _dans_le_carton()
		"oiseaux":
			plan = [Envies.pose("tapi", 0.5, 2.6), Envies.pose("debout", 0.5, 1.4)]
		"soleil":
			plan = [_va(ou, 0.5, INF), Envies.pose("etire", 0.9, 1.5)]
			plan.append_array([Envies.pose("couche", 1.3, 1.6), Envies.pose("ventre", 1.3, 5.0)])
			plan.append_array([Envies.pose("couche", 1.2, 0.8), Envies.pose("debout", 1.0, 0.4)])
		"voisin":
			var mur := _p.quartier.ecarte(Vector2(ou.x, ou.z))
			var le_long := atan2(mur.y, -mur.x)  # le mur à sa gauche ou à sa droite
			plan = [_va(ou, 0.6, le_long), Envies.campe(4.2, 1.0), Envies.campe(0.8)]
			plan[0].queue = 1.0
		"tresor":
			var v := ou - de
			v.y = 0.0
			var devant := ou - v.normalized() * 0.30
			plan = [_va(devant, 0.7, atan2(v.x, v.z)), Envies.pose("renifle", 0.6, 2.4)]
			plan.append(Envies.pose("debout", 0.5, 0.5))
		"papillon", "feuilles":
			r.reste = 11.0
			_p.chat.plumeau = (r.corps as Node3D).global_position
	if r.quoi != "tresor":
		_p.dit(SORTES[r.quoi].mots, SORTES[r.quoi].image)
	_p.fait(plan, SORTES[r.quoi].vue, SORTES[r.quoi].get("haut", 0.0))


func _va(ou: Vector3, vite: float, cap: float) -> Dictionary:
	var e := {fais = "va", vers = ou, allure = vite}
	if cap != INF:
		e.cap = cap
	return e


## Il saute dedans, se tourne, s'assoit, se couche, et ressort d'un bond.
func _dans_le_carton() -> Array[Dictionary]:
	var tour := deg_to_rad(24.0)
	var face := Vector3(sin(tour), 0, cos(tour))
	var bord := CARTON + face * 0.72
	return [
		_va(bord, 0.6, Chat._cap(bord, CARTON)),
		Envies.pose("renifle", 0.6, 1.4),
		{fais = "saute", vers = CARTON - face * 0.075, etage = Lieux.SOL},
		{fais = "tourne", cap = tour},
		Envies.pose("assis", 1.1, 3.0),
		Envies.pose("couche", 1.2, 5.0),
		Envies.pose("debout", 1.0, 0.4),
		{fais = "saute", vers = CARTON + face * 0.80, etage = Lieux.SOL},
	]


## Pendant qu'il est occupé : où il regarde, quand ça finit.
func _accompagne(delta: float) -> void:
	var c := _p.chat
	match en_cours.quoi:
		"etang":
			c._regard_libre = _p.quartier.poisson(1)
			_p.interet = c._regard_libre
			_p.quartier.curieux = Vector2(c.position.x, c.position.z)
			c._t_regard = 0.5
		"oiseaux":
			c._regard_libre = (en_cours.corps[0].n as Node3D).global_position
			c._t_regard = 0.5
			if _t_ici < 2.6:
				_p.interet = c._regard_libre
			else:
				_p.interet = Vector3.INF
				_envole(en_cours)
		"papillon", "feuilles":
			en_cours.reste -= delta
			c.plumeau = (en_cours.corps as Node3D).global_position
			_p.interet = c.plumeau
			if en_cours.reste <= 0.0:
				c.plumeau = Vector3.INF
				_p.interet = Vector3.INF


## C'est fini, ou tu l'as emmené. entier : il est allé au bout.
func finit(entier: bool) -> void:
	if en_cours.is_empty():
		return
	var r := en_cours
	en_cours = {}
	_p.chat.plumeau = Vector3.INF
	_p.quartier.curieux = Vector2.INF
	if r.quoi == "oiseaux":
		_envole(r)
	if r.quoi == "tresor":
		if entier:
			_trouve(r)
		else:
			r.fait = false
		return
	if not entier and _t_ici < 4.0:
		return
	_p.compte(r.quoi)


func _trouve(r: Dictionary) -> void:
	(r.corps as CPUParticles3D).emitting = false
	var partie := _p.partie
	if r.contient == "lettre":
		_p.salon.vie.surprises.lettre.rapporte()
		_p.dit("Il a trouvé un bout de papier déchiré.\nOn dirait une lettre…", "morceau", "papier")
	elif r.contient == "pieces":
		var n := randi_range(12, 40)
		partie.pieces += n
		_p.bilan.pieces += n
		_p.dit("Il a trouvé %d pièces !" % n, "piece", "piece")
	else:
		partie.tresors[r.contient] = int(partie.tresors.get(r.contient, 0)) + 1
		_p.bilan.tresors.append(r.contient)
		var nom: String = Catalogue.TRESORS[r.contient].nom
		_p.dit("Il a trouvé un trésor : %s !" % nom.to_lower(), "objet_" + r.contient, "gagne")


# ---------------------------------------------------------------- les bestioles


func _vole(r: Dictionary, delta: float) -> void:
	var n: Node3D = r.corps
	var joue: bool = en_cours == r
	var chez := Vector3(r.ou.x, 0.42, r.ou.y)
	var but := chez + Vector3(sin(_t * 0.7), 0.35 * sin(_t * 1.3), cos(_t * 0.55)) * 0.8
	var force := 1.6
	if joue:  # il danse devant son nez, monte, redescend
		var devant := _p.chat.global_basis.z
		var tour := Vector3(sin(_t * 1.7), 0, cos(_t * 1.25)) * 0.34
		but = _p.chat.position + devant * 0.55 + tour
		but.y = 0.13 + 0.17 * absf(sin(_t * 0.85))
		but = _p.sur_terre(but) + Vector3(0, but.y, 0)
		force = 5.0
	elif r.fait:
		but = n.position + Vector3(0.6, 0.5, -0.8)
		force = 0.9
	r.vit += (but - n.position) * force * delta
	r.vit *= exp(-delta * (2.6 if joue else 1.4))
	r.vit = r.vit.limit_length(2.0 if joue else 0.9)
	n.position += r.vit * delta + Vector3(0, 0.16 * sin(_t * 9.0) * delta, 0)
	n.visible = n.position.y < 9.0
	if r.vit.length() > 0.02:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-r.vit.x, -r.vit.z), 1.0 - exp(-delta * 5.0))
	Bestioles.bat_des_ailes(n, _t, 1.3 if joue else 1.0)


## La feuille file par bonds, au gré des coups de vent.
func _roule(r: Dictionary, delta: float) -> void:
	var n: Node3D = r.corps
	var souffle := maxf(0.0, sin(_t * 1.5) + 0.4 * sin(_t * 3.7) - 0.35)
	var v: Vector3 = r.vit
	if en_cours == r:
		var fuit := n.position - _p.chat.position
		fuit.y = 0.0
		var dir := (fuit.normalized() + _p.chat.global_basis.x * sin(_t * 0.9) * 0.7).normalized()
		var libre := _p.quartier.ecarte(Vector2(n.position.x, n.position.z))
		if _p.quartier.air(Vector2(n.position.x, n.position.z)) < 0.5:
			dir = (dir + Vector3(libre.x, 0, libre.y) * 1.6).normalized()
		v += dir * souffle * 5.0 * delta * (1.0 if fuit.length() < 1.3 else 0.15)
		v.y += souffle * 2.4 * delta
	v.y -= 2.2 * delta
	v *= exp(-delta * (1.3 if n.position.y > 0.015 else 3.2))
	n.position += v * delta
	if n.position.y < 0.008:
		n.position.y = 0.008
		v.y = 0.0
	r.vit = v
	var vite := Vector2(v.x, v.z).length()
	n.rotation += Vector3(vite * 7.0, vite * 3.0, 0) * delta
	if vite < 0.05:
		n.rotation.x = lerp_angle(n.rotation.x, 0.0, 1.0 - exp(-delta * 4.0))


func _picore(r: Dictionary, delta: float) -> void:
	for o: Dictionary in r.corps:
		var n: Node3D = o.n
		o.t += delta
		if o.vol >= 0.0:
			o.vol += delta
			if o.vol > 7.0:
				n.visible = false
				continue
			n.position += (o.vers as Vector3) * delta * minf(o.vol * 3.0, 1.0)
			n.rotation.y = lerp_angle(n.rotation.y, atan2(o.vers.x, o.vers.z), delta * 9.0)
			Bestioles.ailes(n, o.t, 0.0)
			continue
		# il picore, puis sautille ailleurs
		var phase := fmod(o.t, 2.6)
		n.rotation.x = 0.75 * maxf(0.0, sin(phase * 9.0)) if phase < 1.05 else 0.0
		n.position.y = 0.0
		if phase > 1.7 and phase < 2.0:
			if phase - delta <= 1.7:
				o.cap = randf() * TAU
			var saut := (phase - 1.7) / 0.3
			n.rotation.y = lerp_angle(n.rotation.y, o.get("cap", 0.0), delta * 12.0)
			n.position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * delta * 0.25
			n.position.y = 0.03 * sin(PI * saut)
		Bestioles.ailes(n, o.t, 1.0)


func _envole(r: Dictionary) -> void:
	for o: Dictionary in r.corps:
		if o.vol < 0.0:
			o.vol = 0.0
			var loin := (o.n as Node3D).position - _p.chat.position
			loin.y = 0.0
			o.vers = loin.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * 2.1
			o.vers.y = randf_range(1.3, 1.9)
