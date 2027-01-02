class_name Envies
extends RefCounted
## Ce que Wisti a envie de faire : des suites d'étapes, comme un vrai chat les enchaîne.
## Le coin de la petite table, contre lequel il frotte sa joue, et ses manières de se lever,
## de s'asseoir et de se laver viennent de ses propres vidéos.

const LOIN := 3.2
const AU_BOL := 0.362  ## du milieu de son corps au bol, quand il mange


## Ce qui lui dit, à cet instant : chaque envie, et combien.
static func gouts(chat: Chat) -> Dictionary:
	var e := {
		"toi": 2.0 + 2.5 * chat._loin,
		"soleil": 1.3,
		"folie": 1.0 if chat.energie > 0.55 else 0.0,
		"carton": 2.4 if Lieux.carton and chat.etage != Lieux.CARTON else 0.0,
		"toilette": 1.6 if chat.etage == Lieux.SOL else 0.0,
	}
	var endroits := {
		"fenetre": 1.6,
		"coin": 1.0,
		"coussin": 1.1,
		"plante": 1.4 if Lieux.au_jardin() else 0.8,
		"tapis": 0.9,
		"fauteuil": 0.7 + 2.0 * (1.0 - chat.energie),
		"buffet": 0.5 + 0.9 * chat.energie,
		"porte": 0.9,
		"eau": 1.3,
		"roule": 1.1,
		"cloture": 1.1,
		"flaque": 2.2 if Meteo.flaques() > 0.4 and Heure.sous_le_ciel() else 0.0,
	}
	for quoi: String in endroits:
		if ASaTaille.a(chat, quoi):
			e[quoi] = endroits[quoi]
	return e


static func pose(nom: String, fondu: float, dure: float) -> Dictionary:
	return {fais = "pose", nom = nom, fondu = fondu, dure = dure}


## Debout, le dos rond, la queue dressée. cote : la joue qu'il frotte (1 gauche, -1 droite).
static func campe(dure: float, cote := 0.0) -> Dictionary:
	var etape := pose("campe", 0.75, dure)
	if cote != 0.0:
		etape.geste = {quoi = "joue", dure = dure - 0.4, sens = cote}
	return etape


## Sa toilette : la patte et le visage, ou la cuisse, une patte arrière tendue devant lui.
static func toilette() -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if randf() < 0.5:
		suite.append(pose("toilette", 0.8, randf_range(9, 16)))
		suite.append(pose("assis", 0.9, randf_range(1.2, 2.5)))
		if randf() < 0.5:
			return suite
	suite.append(pose("soin", 1.25, randf_range(8, 14)))
	var fin := pose("assis", 1.15, randf_range(1.5, 3.0))
	fin.geste = {quoi = "babines", dure = 0.75, sens = 1.0}
	suite.append(fin)
	return suite


## Ses façons à lui de se coucher, celles de ses photos : le plus souvent les deux pattes avant
## allongées devant lui, parfois étalé à plat ventre, le nez par terre.
## Il pétrit avant de se coucher, les yeux mi-clos.
static func petrit() -> Dictionary:
	var p := pose("assis", 1.25, randf_range(5.0, 9.5))
	p.geste = {quoi = "petrit", dure = p.dure, sens = 1.0}
	return p


## Avant de se coucher par terre, il tourne sur lui-même : un tour, parfois deux.
static func tourne_en_rond(chat: Chat, cap: float) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if chat.etage != Lieux.SOL or randf() < 0.5:
		return suite
	var sens := 1.0 if randf() < 0.5 else -1.0
	for i in [3, 3, 6].pick_random():
		suite.append({fais = "tourne", cap = cap + sens * TAU / 3.0 * (i + 1)})
	return suite


static func couche(dure: float, sommeil: float) -> Array[Dictionary]:
	if randf() < 0.2:
		return [pose("couche", 1.3, dure)]
	var nom := "etale" if randf() < sommeil else "allonge"
	return [pose("couche", 1.3, randf_range(0.4, 1.0)), pose(nom, 1.5, dure)]


## Le jardin est grand : quand c'est loin, il presse le pas.
static func _presse(chat: Chat, ou: Vector3, vitesse: float) -> float:
	var loin := Lieux.au_jardin() and chat.position.distance_to(ou) > LOIN
	return maxf(vitesse, 0.9) if loin else vitesse


## Vient te voir, la queue en l'air, et s'assoit devant toi.
static func vers_toi(chat: Chat, vitesse: float) -> Array[Dictionary]:
	var ici := Lieux.centre()
	var c := chat.camera.global_position if chat.camera else ici + Vector3(0, 0, 2)
	var d := (Vector3(c.x, 0, c.z) - ici).limit_length(2.4)
	var devant := chat.lieux.accessible(ici + d * 0.18 + Vector3(randf_range(-0.2, 0.2), 0, 0))
	var suite: Array[Dictionary] = [
		{
			fais = "va",
			vers = devant,
			allure = _presse(chat, devant, vitesse),
			cap = "toi",
			queue = 1.0
		},
	]
	if randf() < 0.45:  # il reste un moment debout, le dos rond, à te regarder
		suite.append(campe(randf_range(1.8, 3.6)))
	suite.append(pose("assis", 1.3, randf_range(5, 9)))
	var r := randf()
	if r < 0.35:
		suite.append_array(toilette())
	elif r < 0.75:
		suite.append_array(couche(randf_range(8, 14), 0.3))
		if randf() < 0.3:
			suite.append(pose("ventre", 1.3, randf_range(5, 8)))
	return suite


## Il te retrouve, comme dans sa vidéo : il roucoule, vient à ta rencontre la queue dressée, passe
## devant toi le dos rond et le poil hérissé, repasse dans l'autre sens, puis s'assoit et se lave.
static func retrouvailles(chat: Chat) -> Array[Dictionary]:
	# la caméra le suivra : de là-bas, tu seras du même côté que maintenant
	var toi := chat.camera.global_basis.z if chat.camera else Vector3(0, 0, 1)
	var face := atan2(toi.x, toi.z)
	var devant := chat.lieux.accessible(Lieux.centre() + Vector3(toi.x, 0, toi.z) * 0.10)
	var sens := 1.0 if Chat._cap(chat.position, devant) > face else -1.0
	var travers := Vector3(cos(face), 0, -sin(face)) * sens
	var retour := chat.lieux.accessible(devant - travers * 0.30)
	var arrive := campe(randf_range(3.0, 4.0))
	arrive.merge({emoi = 1.0, voix = "claire"})
	var repasse := campe(randf_range(2.6, 3.4))
	repasse.merge({emoi = 1.0, voix = "douce"})
	return [
		{fais = "reste", dure = 0.9, voix = "douce"},
		{
			fais = "va",
			vers = devant,
			allure = 0.95,
			cap = face + 1.15 * sens,
			queue = 1.0,
			emoi = 0.6
		},
		arrive,
		{
			fais = "va",
			vers = retour,
			allure = 0.5,
			cap = face - 1.1 * sens,
			queue = 1.0,
			emoi = 0.8
		},
		repasse,
		pose("assis", 1.3, randf_range(1.6, 2.6)),
		pose("soin", 1.25, randf_range(7, 11)),
		pose("assis", 1.15, randf_range(3, 5)),
	]


## De là où il est jusque là-haut, saut après saut. Un panier, un petit lit : il y entre en
## marchant.
static func monte(chat: Chat, etage: int, lieu: String, l: Dictionary, vitesse: float) -> Array:
	var suite: Array[Dictionary] = []
	var sauts := Lieux.montee(etage, chat.etage)
	for i in sauts.size():
		var s := sauts[i]
		var cap := Chat._cap(s.de, s.vers)
		var v := vitesse if s.de.y < 0.01 else 0.3
		suite.append({fais = "va", vers = s.de, allure = v, cap = cap})
		if s.has("marche"):
			suite.append({fais = "va", vers = s.vers, allure = 0.3, monte = s.etage})
		else:
			suite.append({fais = "saute", vers = s.vers, etage = s.etage})
			if s.has("sommet"):
				suite[-1].merge({sommet = s.sommet, vite = randf() < 0.4})
	if not suite.is_empty():
		suite[-1].merge({lieu = lieu, chez = l})
	return suite


## Pour redescendre, de la même façon.
static func descend(etage: int) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	for s in Lieux.descente(etage):
		var cap := Chat._cap(s.de, s.vers)
		suite.append({fais = "va", vers = s.de, allure = 0.3, cap = cap, reste = true})
		if s.has("marche"):
			suite[-1].erase("cap")
			suite.append({fais = "va", vers = s.vers, allure = 0.4, descend = true})
		else:
			suite.append({fais = "saute", vers = s.vers, etage = s.etage})
			if s.has("sommet"):
				suite[-1].merge({sommet = s.sommet, vite = true})
	return suite


## Tout ce qu'il fait en allant quelque part : le trajet, puis ce qui l'intéresse là-bas.
## l : cet endroit-là ; vide, il choisit parmi tous ceux de ce nom.
static func vers(chat: Chat, lieu: String, vitesse: float, l := {}) -> Array[Dictionary]:
	if l.is_empty():
		var pris := func(d: Dictionary) -> bool:
			return not ASaTaille.atteint(chat, d) or chat.duo and chat.duo.copains.pris(d, chat)
		l = Lieux.tire(lieu, chat.position, pris)
	if l.is_empty() or not ASaTaille.atteint(chat, l):
		return vers_toi(chat, vitesse)
	l = ASaTaille.place(chat, lieu, l)
	vitesse = _presse(chat, l.ou, vitesse)
	var suite: Array[Dictionary] = []
	if l.etage != Lieux.SOL and l.etage != chat.etage:
		suite.append_array(monte(chat, l.etage, lieu, l, vitesse))
	else:
		suite.append(
			{fais = "va", vers = l.ou, allure = vitesse, cap = l.cap, lieu = lieu, chez = l}
		)
	match lieu:
		"fenetre":  # il regarde dehors
			if l.etage != Lieux.SOL:
				suite.append({fais = "va", vers = l.ou, allure = 0.3, cap = l.cap})
			suite.append(pose("assis", 1.3, randf_range(9, 16)))
			if Heure.nuit() < 0.4 and randf() < 0.45:  # un oiseau, là, derrière la vitre !
				suite[-1].dure = randf_range(2.0, 4.0)
				suite.append(pose("assis", 1.0, randf_range(6, 11)))
				suite[-1].geste = {quoi = "caquette", dure = randf_range(2.6, 5.0), sens = 1.0}
			if randf() < 0.4:
				suite.append(pose("pain", 1.4, randf_range(8, 14)))
		"soleil":  # la sieste au chaud
			suite.append_array(tourne_en_rond(chat, l.cap))
			suite.append_array(couche(randf_range(7, 12), 0.0))
			var dort: String = ["rond", "etale", "pain"].pick_random()
			if chat.energie < 0.4:
				dort = ["rond", "etale"].pick_random()
			suite.append(pose(dort, 1.6, randf_range(12, 22) * Heure.sommeil()))
		"coin":  # il frotte sa joue contre le coin du meuble, la queue dressée
			suite[0].queue = 1.0
			var par := {fais = "va", vers = l.par, allure = vitesse, cap = Chat._cap(l.par, l.ou)}
			par.queue = 1.0
			suite.push_front(par)
			suite.append(campe(randf_range(4.2, 6.8), l.cote))
			suite.append(campe(randf_range(0.8, 1.6)))
		"coussin":  # il se couche à côté, puis se laisse aller contre lui, le ventre à l'air
			if randf() < 0.35:
				suite.append(petrit())
			suite.append(pose("couche", 1.3, randf_range(0.7, 1.4)))
			suite.append(pose("pacha", 1.7, randf_range(14, 26) * Heure.sommeil()))
		"plante":
			suite.append(pose("renifle", 0.7, randf_range(2, 3.5)))
			suite.append(pose("debout", 0.6, randf_range(0.8, 1.6)))
		"porte":  # il attend qu'on lui ouvre
			suite.append(pose("assis", 1.3, randf_range(9, 15)))
		"eau":  # il boit au bord, puis regarde les poissons
			if l.get("boire", false):
				var bois := pose("mange", 0.7, randf_range(4, 7))
				chat.allure.gestes.boit = true
				suite.append(bois)
			suite.append(pose("assis", 1.3, randf_range(7, 13)))
		"flaque":  # il la renifle, boit une gorgée, la touche d'une patte, et s'ébroue
			suite.append(pose("renifle", 0.7, randf_range(1.2, 2.2)))
			if randf() < 0.6:
				chat.allure.gestes.boit = true
				suite.append(pose("mange", 0.7, randf_range(2.5, 4.5)))
			suite.append(pose("assis", 1.0, randf_range(0.8, 1.6)))
			suite.append(pose("patte", 0.3, 1.1))
			var mouille := pose("assis", 0.5, randf_range(4, 9))
			mouille.geste = {quoi = "ebroue", dure = 0.7, sens = 1.0}
			suite.append(mouille)
		"cloture":  # il surveille le chemin
			suite.append(pose("assis", 1.3, randf_range(6, 12)))
			if randf() < 0.4:
				suite.append(pose("pain", 1.4, randf_range(8, 14)))
		"roule":  # il se roule dans l'herbe
			suite.append(pose("renifle", 0.6, randf_range(1.2, 2.2)))
			suite.append(pose("couche", 1.1, 0.5))
			suite.append(pose("ventre", 1.2, randf_range(5.0, 9.0)))
			suite.append(pose("couche", 1.1, randf_range(1.0, 5.0)))
		"tapis":  # il fait ses griffes, puis s'étire
			suite.append(pose("gratte", 0.8, randf_range(2.6, 4)))
			suite.append(pose("etire", 0.6, 1.3))
			suite.append(pose("debout", 0.7, 0.8))
		"fauteuil":  # il se tourne, se couche, puis s'endort en rond
			suite.append({fais = "tourne", cap = l.cap})
			if randf() < 0.55:
				suite.append(petrit())
			suite.append(pose("couche", 1.4, randf_range(4, 7)))
			suite.append(pose("rond", 1.8, randf_range(18, 32) * Heure.sommeil()))
		"buffet":  # il surveille son royaume
			suite.append_array(la_haut(chat, l))
		"carton":
			suite.append_array(dans_le_carton())
	return suite


static func la_haut(chat: Chat, l: Dictionary) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	suite.append({fais = "va", vers = l.ou, allure = 0.3, cap = l.cap})
	suite.append(pose("assis", 1.35, randf_range(2.0, 5.0)))
	if chat.farce.is_valid():  # il y a un gobelet, là, tout près du bord...
		suite.append({fais = "farce"})
	suite.append(pose("assis", 1.35, randf_range(7, 11)))
	if randf() < 0.35:
		suite.append(pose("pain", 1.4, randf_range(8, 14)))
	return suite


## Dans son carton : il s'assoit et te regarde, se couche le menton sur le bord, ou il dort.
## Et puis, d'un coup, il en jaillit.
static func dans_le_carton() -> Array[Dictionary]:
	var l := Lieux.endroit("carton")
	var suite: Array[Dictionary] = [pose("assis", 0.9, randf_range(3.0, 6.0))]
	suite[0].merge({la = l.ou, cap = l.cap})
	suite.append(pose("couche", 1.2, randf_range(2.5, 6.0)))
	if randf() < 0.45:
		suite.append(pose(["rond", "pain"].pick_random(), 1.6, randf_range(14, 28)))
		return suite
	if randf() < 0.5:
		var bond: Dictionary = descend(Lieux.CARTON)[-1]
		suite.append(bond)
		var loin := Vector3(bond.vers.x + 1.1, 0, bond.vers.z - 1.25)
		suite.append({fais = "va", vers = Coins.dedans(loin), allure = 2.0, fou = true})
	else:
		suite.append(pose("assis", 0.8, randf_range(4.0, 9.0)))
	return suite


## L'herbe à chat : il la renifle longuement, se couche dessus, s'y roule... et part en folie.
static func herbe(c: Chat, ou: Vector3, cap: float) -> Array[Dictionary]:
	var place := ou - Vector3(sin(cap), 0, cos(cap)) * AU_BOL * c.taille
	return [
		{fais = "va", vers = place, allure = 1.0, cap = cap, queue = 1.0},
		pose("renifle", 0.6, randf_range(2.4, 3.4)),
		pose("couche", 1.0, 0.5),
		pose("ventre", 1.2, randf_range(6.0, 9.0)),
		pose("couche", 1.1, 0.4),
		pose("debout", 0.8, 0.3),
		{fais = "reste", dure = 0.3, ratages = 2, cause = "herbe"},
	]


## Se lever, pour un chat, c'est toute une histoire : se redresser, puis s'étirer.
static func se_leve(chat: Chat) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if chat.etat in Chat.PAR_COUCHE:
		suite.append(pose("couche", 1.5, 1.2))
		if randf() < 0.6:  # il bâille d'abord, un bon coup
			suite[0].dure = 2.6
			suite[0].geste = {quoi = "baille", dure = 2.3, sens = 1.0}
	if randf() < 0.65 and chat.etage == Lieux.SOL:
		suite.append(pose("etire", 1.1, 1.4))
		suite.append(pose("debout", 0.8, 0.5))
	else:
		suite.append(pose("debout", 1.1, 0.5))
	return suite


## Son repas : il arrive la queue haute, renifle, mange, puis se lèche les babines.
## Il se place derrière le bol, le museau juste au-dessus.
static func mange(c: Chat, ou: Vector3, cap: float, quoi: String, dure: float) -> Array[Dictionary]:
	var place := ou - Vector3(sin(cap), 0, cos(cap)) * AU_BOL * c.taille
	var vite := 1.15 if quoi == "friandise" else 0.8
	var suite: Array[Dictionary] = [
		{fais = "va", vers = place, allure = vite, cap = cap, queue = 1.0, bol = true},
	]
	if dure <= 0.0:  # il n'a pas faim : il sent, et s'en va
		var sent := pose("renifle", 0.6, 1.8)
		sent.bol = true
		suite.append(sent)
		suite.append(pose("debout", 0.6, 0.4))
		return suite
	var repas := pose("mange", 0.7, dure + 6.0)
	repas.bol = true
	repas.repas = true
	repas.la = place
	repas.cap = cap
	suite.append(repas)
	var apres := pose("assis", 1.2, randf_range(4, 7))
	apres.geste = {quoi = "babines", dure = 0.75, sens = 1.0}
	suite.append(apres)
	return suite


## Où ses yeux se posent, quand rien ne les retient ; INF : il te regarde.
static func regarde(chat: Chat) -> Vector3:
	var devant := chat.global_basis.z
	if chat.endroit == "fenetre":  # un oiseau, une feuille qui bouge dans le jardin
		var la := devant.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 2.6
		return chat.global_position + la + Vector3(0, randf_range(0.10, 1.0), 0)
	if chat.endroit in ["cloture", "eau", "porte"] and randf() < 0.75:
		var vu := Lieux.chez.salle.a_voir(chat.global_position, chat.endroit)
		if vu.is_finite():
			return vu
	if chat.endroit == "buffet" and randf() < 0.7:
		return Lieux.centre() + Vector3(randf_range(-1.4, 1.2), 0, randf_range(-1, 1.4))
	if randf() < 0.38:
		return (
			chat.global_position
			+ devant * randf_range(0.6, 1.5)
			+ chat.global_basis.x * randf_range(-1.0, 1.0)
			+ Vector3(0, randf_range(0.05, 0.6), 0)
		)
	return Vector3.INF
