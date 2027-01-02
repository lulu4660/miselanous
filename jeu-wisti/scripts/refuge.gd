class_name Refuge
extends Node
## Le tout début : un refuge, trois enclos, deux chats dans chacun. Les deux premiers couples ont
## déjà trouvé leur famille. Le dernier enclos a l'air vide : c'est une surprise. On entend une
## petite voix, et Wisti et Bibou arrivent. Rien ne doit parler d'eux avant.

const PAS := 1.8  ## d'un enclos à l'autre (m)
const LOIN := 2.95
const GLISSE := 0.42
const A_NOUS := 2  ## l'enclos de Wisti et Bibou, tout au fond
const CACHETTE := 0.95  ## il est plus large que l'image : ils y attendent, hors de vue
const ADIEU := 3.4  ## le temps de les voir venir, avant de rentrer
## mois : leur âge ; robe : ce qui n'est ni Wisti ni Bibou (textures/robes).
const ENCLOS: Array[Dictionary] = [
	{
		noms = "Caramel et Praline",
		eux =
		[{q = "roux", nom = "Caramel", mois = 24.0}, {q = "ecaille", nom = "Praline", mois = 24.0}],
		mots = "Frère et sœur depuis toujours. Ils font tout ensemble, surtout la sieste.",
		pris = "Une famille vient les chercher samedi.",
	},
	{
		noms = "Brume et Moka",
		eux = [{q = "gris", nom = "Brume", mois = 60.0}, {q = "tigre", nom = "Moka", mois = 4.0}],
		mots = "Brume adore les genoux. Moka la suit partout, sur ses petites pattes.",
		pris = "Une dame leur prépare déjà un panier.",
	},
	{
		noms = "Wisti et Bibou",
		eux = [{q = "wisti", nom = "Wisti", mois = 3.0}, {q = "bibou", nom = "Bibou", mois = 6.0}],
		mots =
		"Le petit veut tout attraper, le grand veille sur lui. On dirait qu'ils t'attendaient.",
		pris = "",
	},
]
## Où ils se tiennent dans leur enclos : à gauche, à droite.
const LA := [Vector3(-0.23, 0, 0.22), Vector3(0.21, 0, 0.14)]

static var force := false  ## pour les essais : on commence par le refuge

var salon: Node3D
var ici := 0  ## l'enclos qu'on regarde
var decouverts := false  ## Wisti et Bibou se sont montrés

var _a_l_ombre := 0  ## celui dont les chats ont leurs ombres
var _eux: Array[Array] = []
var _x := 0.0
var _v := 0.0
var _t := 0.0
var _t_voix := 2.0
var _de_pres := 0.0  ## on s'approche d'eux, quand on les choisit
var _presse := false


func _init(s: Node3D) -> void:
	salon = s
	name = "Refuge"
	Heure.choix = "or"  # on y va toujours par une belle fin d'après-midi


## Par où l'on commence : par le refuge, si c'est la première fois.
static func debute(s: Node3D, connu: bool) -> bool:
	return force or not connu and Duo.possible() and Intro.vrai(s)


## Ceux qui jouaient déjà peuvent vivre l'adoption : leur maison ne change pas.
static func propose(s: Node3D) -> void:
	var p: Partie = s.partie
	while true:  # le cadeau, les nouvelles, le titre d'abord
		await s.get_tree().create_timer(1.2, false).timeout
		if not is_instance_valid(s) or s.refuge or p.sait.has("refuge"):
			return
		var calme: bool = s.ui.en_jeu() and s.ui.a_la_maison() and not s.ui.occupe()
		if calme and not s.maison.amenage:
			break
	p.sait["refuge"] = true
	var mots := "Nouveau : l'histoire de leur adoption, quand ils étaient petits ! "
	mots += "La vivre maintenant ?\nTa maison et tes affaires ne changent pas."
	s.ui.demande(mots, y_va.bind(s))


## Le rideau tombe sur la maison, et se lève sur le refuge.
static func y_va(s: Node3D) -> void:
	s.ui.rideau.change("Il était une fois…", Callable(), _arrive.bind(s))


static func _arrive(s: Node3D) -> void:
	s.objets.range_tout()
	s._oublie_les_doigts()
	s.gros_plan(false)
	s.partie.sait.erase("refuge")  # si l'on ferme le jeu avant la fin, on redemandera
	s.sauve()
	s.refuge = Refuge.new(s)
	s.add_child(s.refuge)
	s.piece.habite(plan())
	s.maison.regarde_au_loin()
	s.refuge.installe()
	s.refuge.filme(0.0)
	s.ui.ouvre_le_titre(s._commence.bind(true))
	s.ui.ouverture.sans_titre()


## La salle du refuge, faite comme une pièce de la maison (voir Foyer).
static func plan() -> Dictionary:
	var trous := []
	var objets := [
		{i = "suspension_osier", c = 0, x = -PAS * 0.5, y = 2.6, z = 0.9, a = 0.0},
		{i = "suspension_osier", c = 0, x = PAS * 0.5, y = 2.6, z = 0.9, a = 0.0},
	]
	for k in 3:
		var x := (k - 1) * PAS
		trous.append({i = "fenetre_simple", c = 0, m = 0, u = x})
		trous.append({i = "fenetre_simple", c = 0, m = 3, u = x})  # derrière nous : le grand jour de face
		objets.append({i = "refuge_barriere", c = 0, x = x, y = 0.0, z = 0.90, a = 0.0})
	for x: float in [-1.5 * PAS, -0.5 * PAS, 0.5 * PAS, 1.5 * PAS + CACHETTE]:
		objets.append({i = "refuge_cloison", c = 0, x = x, y = 0.0, z = -0.03, a = 0.0})
	(
		objets
		. append_array(
			[
				{i = "panier_chat", c = 0, x = -PAS - 0.45, y = 0.0, z = -0.55, a = 0.2},
				{i = "arbre_petit", c = 1, x = -PAS + 0.50, y = 0.0, z = -0.60, a = 0.0},
				{i = "panier_donut", c = 2, x = PAS + 0.46, y = 0.0, z = -0.55, a = 0.0},
				{i = "griffoir_poteau", c = 0, x = PAS - 0.52, y = 0.0, z = -0.62, a = 0.0},
				{i = "igloo", c = 0, x = 0.45, y = 0.0, z = -0.55, a = -0.3},
				{i = "gamelles", c = 0, x = -0.48, y = 0.0, z = -0.62, a = 0.0},
				{
					i = "tableau_poissons",
					c = 0,
					m = 0,
					x = -PAS - 0.05,
					y = 0.50,
					z = -1.0,
					a = 0.0
				},
				{i = "enseigne_coeur", c = 0, m = 0, x = PAS + 0.05, y = 0.54, z = -1.0, a = 0.0},
				{i = "papillons", c = 1, m = 0, x = -0.10, y = 0.50, z = -1.0, a = 0.0},
			]
		)
	)
	var papiers := []
	for k in 4:
		papiers.append({i = "lambris", c = 2})
	return {
		genre = "refuge",
		nom = "Le refuge",
		bornes = [-PAS * 1.5 - 0.05, -1.0, PAS * 1.5 + CACHETTE + 0.05, 2.6],
		haut = 2.6,
		sol = {i = "petits_carreaux", c = 0},
		plafond = "#F6F0E4",
		boiserie = "#F4EFE6",
		papiers = papiers,
		trous = trous,
		objets = objets,
	}


## Tout le monde à sa place, dans son enclos.
func installe() -> void:
	for i in ENCLOS.size():
		var deux := []
		for k in 2:
			var e: Dictionary = ENCLOS[i].eux[k]
			var c := _le_chat(e.q)
			Croissance.grandit(c, e.mois)
			c.automatique = true
			c.guide = _que_faire.bind(c, i, k)
			var etat := "assis" if k == 0 else "couche"
			var cap := Chat._cap(_place(i, k), _oeil(i)) + (0.3 if k else -0.2)
			if i == A_NOUS:
				Duo.met(c, "assis", _place(i, k) + Vector3(1.25 + 0.05 * k, 0, 0.05), -PI * 0.5)
			else:
				Duo.met(c, etat, _place(i, k), cap)
			deux.append(c)
		_eux.append(deux)
	for n in _la_maison():
		n.set_meta("visible", n.get("visible"))
		n.set("visible", false)
		n.process_mode = PROCESS_MODE_DISABLED
	_montre(ici)


## Ce qui n'a rien à faire au refuge, et attend à la maison.
func _la_maison() -> Array[Node]:
	return [
		salon.duo,
		salon.maison.allees,
		salon.vie,
		salon.carton,
		salon.gobelet,
		salon.farces,
		salon.betises
	]


## La fiche des enclos, par-dessus l'image, et ce qu'elle demande.
func ecoute(a: Accueil) -> void:
	a.regarde.connect(va)
	a.adopte.connect(_adopte.bind(a))
	a.appelle.connect(_une_petite_voix)
	a.decouvre.connect(_les_voila)


func _le_chat(qui: String) -> Chat:
	for c: Chat in salon.duo.chats:
		if c.qui == qui:
			return c
	var c := Chat.new(salon.chat.lieux)
	c.qui = qui
	salon.add_child(c)
	c.camera = salon.camera
	c.vivant.modification_processed.connect(func() -> void: salon._colle_a_lui(c, 0))
	return c


## Deux ombres pour six chats : celles des deux qu'on regarde. -1 : pas maintenant.
func rang(c: Chat) -> int:
	return _eux[_a_l_ombre].find(c) if not _eux.is_empty() else -1


func _place(i: int, k: int) -> Vector3:
	return LA[k] + Vector3((i - 1) * PAS, 0, 0)


func _oeil(i: int) -> Vector3:
	return Vector3((i - 1) * PAS, 0, LOIN)


## Seuls ceux qu'on regarde se dessinent, et ceux d'à côté le temps d'y aller.
func _montre(i: int) -> void:
	for j in _eux.size():
		for c: Chat in _eux[j]:
			c.visible = (j == ici or j == i) and (j != A_NOUS or decouverts)
			var vit := c.visible or j == ici  # cachés, on les entend quand même
			c.process_mode = PROCESS_MODE_INHERIT if vit else PROCESS_MODE_DISABLED


## On passe devant l'enclos d'à côté.
func va(i: int) -> void:
	i = clampi(i, 0, ENCLOS.size() - 1)
	if i == ici:
		return
	var avant := ici
	ici = i
	_montre(avant)
	_t_voix = 0.7
	for c: Chat in _eux[i]:
		c._regard_libre = Vector3.INF
		c._t_regard = 6.0


## L'enclos a l'air vide, et pourtant.
func _une_petite_voix() -> void:
	_montre(ici)
	_eux[A_NOUS][0].miaule(true)


## Les voilà : le petit d'abord, la queue haute, et le grand juste derrière.
func _les_voila() -> void:
	decouverts = true
	_montre(ici)
	_t_voix = 5.0
	for k in 2:
		var c: Chat = _eux[A_NOUS][k]
		var la := _place(A_NOUS, k)
		var cap := Chat._cap(la, _oeil(A_NOUS))
		c.oublie()
		c._plan = [
			Envies.pose("debout", 0.5, 0.15 + 0.9 * k),
			{fais = "va", vers = la, allure = 0.8 - 0.1 * k, cap = cap, queue = 1.0},
			Envies.pose("assis", 0.9, 9.0),
		]
		c._regard_libre = Vector3.INF
		c._t_regard = 12.0
	await get_tree().create_timer(3.4).timeout
	if _presse or not is_inside_tree():
		return
	_eux[A_NOUS][0].miaule(true)
	for c: Chat in _eux[A_NOUS]:
		salon.effets.brille(c.visage() + Vector3(0, 0.10, 0.05))


## Chacun s'occupe ; Wisti et Bibou, eux, viennent te voir.
func _que_faire(c: Chat, i: int, k: int) -> void:
	if i == A_NOUS and not decouverts:
		c._plan.append(Envies.pose("assis", 1.0, 3.0))
		return
	var la := _place(i, k)
	var plan: Array[Dictionary] = []
	var moi := i == A_NOUS and k == 0
	match randi() % 4:
		0:
			plan = [Envies.pose("assis", 1.2, randf_range(4.0, 7.0))]
			plan[0].geste = {quoi = "babines", dure = 0.75, sens = 1.0}
		1:
			plan = [
				Envies.pose("assis", 1.1, 1.0),
				Envies.pose("toilette", 0.8, randf_range(5.0, 8.0)),
				Envies.pose("assis", 0.9, 2.5),
			]
		2:
			plan = [Envies.pose("couche", 1.3, randf_range(5.0, 8.0))]
			if not moi:
				plan.append(Envies.pose(["pain", "allonge"].pick_random(), 1.4, 9.0))
				plan.append(Envies.pose("couche", 1.2, 1.5))
		3:
			if i == A_NOUS:  # jusqu'à la barrière, la queue haute
				var devant := la + Vector3(-0.05 + 0.10 * k, 0, 0.30)
				var cap := Chat._cap(devant, _oeil(i))
				plan = [
					Envies.pose("debout", 0.8, 0.4),
					{fais = "va", vers = devant, allure = 0.5, cap = cap, queue = 1.0},
					Envies.pose("assis", 1.0, randf_range(4.0, 6.0)),
					Envies.pose("debout", 0.8, 0.4),
					{fais = "va", vers = la, allure = 0.5, cap = cap + 0.2, queue = 0.6},
				]
			else:
				plan = [Envies.pose("assis", 1.2, randf_range(3.0, 6.0))]
	c._plan.append_array(plan)
	c._regard_libre = Vector3.INF
	c._t_regard = randf_range(2.0, 5.0)


func _process(delta: float) -> void:
	_t += delta
	_t_voix -= delta
	if _t_voix < 0.0 and (ici != A_NOUS or decouverts):
		_t_voix = randf_range(4.0, 8.0)
		var c: Chat = _eux[ici].pick_random()
		if c.etat in ["assis", "couche", "debout"]:
			c.miaule(true)


## La vue glisse le long des enclos ; elle respire un peu, et s'approche quand on les a choisis.
func filme(delta: float) -> void:
	var but := (ici - 1) * PAS
	var w := 2.0 / GLISSE
	var e := exp(-w * delta)
	var ecart := _x - but
	var elan := (_v + ecart * w) * delta
	_v = (_v - elan * w) * e
	_x = but + (ecart + elan) * e
	if _a_l_ombre != ici and absf(_x - but) < PAS * 0.5:
		_a_l_ombre = ici
	if absf(_x - but) < 0.02:
		_montre(ici)
	_de_pres = move_toward(_de_pres, 1.0 if _presse else 0.0, delta * 0.5)
	var pres := smoothstep(0.0, 1.0, _de_pres)
	var cam: Camera3D = salon.camera
	var vise := Vector3(_x, 0.17, 0.10 + 0.42 * pres)
	var lacet := sin(_t * 0.27) * 0.05
	var haut := 0.36 + 0.02 * sin(_t * 0.19)
	cam.look_at_from_position(vise + Habitat.vers(lacet, haut) * lerpf(LOIN, 2.2, pres), vise)
	salon.piece.salle.regarde_de(cam.position)


## C'est eux : on s'approche, ils viennent, et on rentre à la maison.
func _adopte(a: Accueil) -> void:
	if _presse:
		return
	_presse = true
	a.s_efface("Bienvenue dans la famille !")
	Bruits.joue("gagne")
	for m: Meuble in salon.piece.salle.meubles:  # la barrière s'ouvre : elle rentre dans le sol
		if m.o.i == "refuge_barriere" and absf(m.o.x - PAS) < 0.1:
			var t := create_tween()
			t.tween_property(m, "position:y", -0.36, 0.7).set_trans(Tween.TRANS_CUBIC)
	for k in 2:
		var c: Chat = _eux[A_NOUS][k]
		c.oublie()
		var devant := _place(A_NOUS, k) + Vector3(0.06 - 0.17 * k, 0, 0.44 - 0.05 * k)
		var cap := Chat._cap(devant, _oeil(A_NOUS))
		c._plan = [
			Envies.pose("debout", 0.7, 0.2),
			{fais = "va", vers = devant, allure = 0.6, cap = cap, queue = 1.0},
			Envies.pose("campe" if k else "assis", 0.8, 6.0),
		]
		c._regard_libre = Vector3.INF
		c._t_regard = 8.0
	_eux[A_NOUS][0].miaule(true)
	await get_tree().create_timer(ADIEU).timeout
	salon.ui.rideau.change("En route pour la maison !", Callable(), _rentre.bind(a))


## Les voilà chez toi : la vie commence, au premier jour.
func _rentre(a: Accueil) -> void:
	var p: Partie = salon.partie
	p.grandi = 0
	p.sait["refuge"] = true
	p.note("L'adoption ! Wisti a trois mois, et Bibou en a six.", "coeur")
	_s_en_va()
	salon.piece.sans_personne()
	salon.piece.habite(p.foyer.ici())
	salon.maison.regarde_au_loin()
	a.termine()


## Les autres restent là, et les deux nôtres reprennent leur vie.
func _s_en_va() -> void:
	salon.refuge = null
	if Intro.vrai(salon):
		Heure.choix = salon.partie.heure
	for deux in _eux:
		for c: Chat in deux:
			if c in salon.duo.chats:
				c.visible = true
				c.process_mode = PROCESS_MODE_INHERIT
				c.guide = c._choisit
				c.oublie()
			else:
				c.queue_free()
	for n in _la_maison():
		n.process_mode = PROCESS_MODE_INHERIT
		n.set("visible", n.get_meta("visible", true))
	queue_free()
