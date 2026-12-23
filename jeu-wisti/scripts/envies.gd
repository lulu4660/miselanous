class_name Envies
extends RefCounted
## Ce que Wisti a envie de faire : des suites d'étapes, comme un vrai chat les enchaîne.
## Le coin de la petite table, contre lequel il frotte sa joue, et ses manières de se lever,
## de s'asseoir et de se laver viennent de ses propres vidéos.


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


## Vient te voir, la queue en l'air, et s'assoit devant toi.
static func vers_toi(chat: Chat, vitesse: float) -> Array[Dictionary]:
	var c := chat.camera.global_position if chat.camera else Vector3(0, 0, 2)
	var d := Vector3(c.x, 0, c.z)
	var devant := chat.lieux.accessible(
		Vector3(0, 0, 0.25).lerp(d, 0.18) + Vector3(randf_range(-0.2, 0.2), 0, 0)
	)
	var suite: Array[Dictionary] = [
		{fais = "va", vers = devant, allure = vitesse, cap = "toi", queue = 1.0},
	]
	if randf() < 0.45:  # il reste un moment debout, le dos rond, à te regarder
		suite.append(campe(randf_range(1.8, 3.6)))
	suite.append(pose("assis", 1.3, randf_range(5, 9)))
	var r := randf()
	if r < 0.35:
		suite.append_array(toilette())
	elif r < 0.75:
		suite.append(pose("couche", 1.3, randf_range(6, 11)))
		if randf() < 0.3:
			suite.append(pose("ventre", 1.3, randf_range(5, 8)))
	return suite


## Tout ce qu'il fait en allant quelque part : le trajet, puis ce qui l'intéresse là-bas.
static func vers(chat: Chat, lieu: String, vitesse: float) -> Array[Dictionary]:
	var l: Dictionary = Lieux.ENDROITS[lieu]
	var suite: Array[Dictionary] = []
	if l.etage != Lieux.SOL:
		var s: Array = Lieux.SAUTS[l.etage].monte
		suite.append({fais = "va", vers = s[0], allure = vitesse, cap = Chat._cap(s[0], s[1])})
		suite.append({fais = "saute", vers = s[1], etage = l.etage, lieu = lieu})
	else:
		suite.append({fais = "va", vers = l.ou, allure = vitesse, cap = l.cap, lieu = lieu})
	match lieu:
		"fenetre":  # il regarde dehors
			suite.append(pose("assis", 1.3, randf_range(9, 16)))
			if randf() < 0.4:
				suite.append(pose("pain", 1.4, randf_range(8, 14)))
		"soleil":  # la sieste au chaud
			suite.append(pose("couche", 1.4, randf_range(5, 9)))
			var dort: String = "rond" if chat.energie < 0.5 or randf() < 0.4 else "pain"
			suite.append(pose(dort, 1.6, randf_range(12, 22)))
		"coin":  # il frotte sa joue contre le coin du meuble, la queue dressée
			suite[0].queue = 1.0
			var par := {fais = "va", vers = l.par, allure = vitesse, cap = Chat._cap(l.par, l.ou)}
			par.queue = 1.0
			suite.push_front(par)
			suite.append(campe(randf_range(4.2, 6.8), l.cote))
			suite.append(campe(randf_range(0.8, 1.6)))
		"plante", "feuillage":
			suite.append(pose("renifle", 0.7, randf_range(2, 3.5)))
			suite.append(pose("debout", 0.6, randf_range(0.8, 1.6)))
		"tapis":  # il fait ses griffes, puis s'étire
			suite.append(pose("gratte", 0.8, randf_range(2.6, 4)))
			suite.append(pose("etire", 0.6, 1.3))
			suite.append(pose("debout", 0.7, 0.8))
		"fauteuil":  # il se tourne, se couche, puis s'endort en rond
			suite.append({fais = "tourne", cap = l.cap})
			suite.append(pose("couche", 1.4, randf_range(4, 7)))
			suite.append(pose("rond", 1.8, randf_range(18, 32)))
		"buffet":  # il surveille son royaume
			suite.append({fais = "va", vers = l.ou, allure = 0.3, cap = l.cap})
			suite.append(pose("assis", 1.35, randf_range(9, 15)))
			if randf() < 0.35:
				suite.append(pose("pain", 1.4, randf_range(8, 14)))
	return suite


## Se lever, pour un chat, c'est toute une histoire : se redresser, puis s'étirer.
static func se_leve(chat: Chat) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	if chat.etat in ["rond", "ventre"]:
		suite.append(pose("couche", 1.5, 1.2))
	if randf() < 0.65 and chat.etage == Lieux.SOL:
		suite.append(pose("etire", 1.1, 1.4))
		suite.append(pose("debout", 0.8, 0.5))
	else:
		suite.append(pose("debout", 1.1, 0.5))
	return suite
