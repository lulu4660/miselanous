class_name Humeur
extends RefCounted
## Où il en est de sa journée. Un chat ne tire pas ses idées au sort : il fait un tour, il joue, il
## se pose et se lave, puis il dort longtemps, et il recommence. L'autre l'entraîne : on joue mieux
## à deux, et le voir dormir donne sommeil.

const CURIEUX := "curieux"
const JOUEUR := "joueur"
const CALME := "calme"
const ENDORMI := "endormi"

## Ce que chaque humeur fait de ses envies ; celles qui n'y sont pas ne changent pas.
const GOUTS := {
	curieux =
	{
		soleil = 0.1,
		fauteuil = 0.1,
		coussin = 0.2,
		contre = 0.0,
		toilette = 0.3,
		folie = 0.2,
		plante = 2.2,
		buffet = 2.4,
		eau = 1.4,
		cloture = 1.4,
		coin = 1.4,
		lumiere = 1.4,
		salue = 1.5,
		suit = 1.6,
		poursuite = 0.4,
		lutte = 0.3,
		lave = 0.2,
	},
	joueur =
	{
		soleil = 0.05,
		fauteuil = 0.05,
		coussin = 0.1,
		contre = 0.0,
		toilette = 0.15,
		fenetre = 0.3,
		porte = 0.3,
		eau = 0.4,
		cloture = 0.4,
		toi = 0.8,
		folie = 2.4,
		carton = 1.6,
		roule = 1.6,
		tapis = 1.5,
		papillon = 2.0,
		rouleau = 1.8,
		rideau = 1.8,
		poursuite = 3.0,
		lutte = 3.6,
		embuscade = 3.0,
		lave = 0.0,
	},
	calme =
	{
		folie = 0.05,
		carton = 0.5,
		tapis = 0.6,
		toilette = 2.2,
		buffet = 1.8,
		fenetre = 2.0,
		porte = 1.4,
		eau = 1.4,
		toi = 1.4,
		soleil = 0.6,
		fauteuil = 0.5,
		contre = 0.4,
		poursuite = 0.05,
		lutte = 0.1,
		embuscade = 0.1,
		rideau = 0.1,
		rouleau = 0.3,
		lave = 2.4,
	},
	endormi =
	{
		folie = 0.0,
		carton = 0.3,
		tapis = 0.1,
		toilette = 0.3,
		fenetre = 0.2,
		porte = 0.1,
		eau = 0.1,
		cloture = 0.1,
		plante = 0.05,
		buffet = 0.4,
		coin = 0.1,
		roule = 0.1,
		toi = 0.2,
		soleil = 2.6,
		fauteuil = 2.6,
		coussin = 2.2,
		contre = 4.0,
		salue = 0.2,
		suit = 0.1,
		poursuite = 0.0,
		lutte = 0.0,
		embuscade = 0.0,
		papillon = 0.0,
		rouleau = 0.0,
		rideau = 0.0,
		lumiere = 0.2,
		lave = 1.6,
	},
}
## Après cette humeur-là, laquelle ? Un grand joue avant de se laver et de dormir...
const SUITE := {
	curieux = {joueur = 0.40, calme = 0.50, endormi = 0.10},
	joueur = {calme = 0.72, curieux = 0.18, endormi = 0.10},
	calme = {endormi = 0.58, curieux = 0.30, joueur = 0.12},
	endormi = {curieux = 0.52, calme = 0.28, joueur = 0.20},
}
## ... un petit joue jusqu'à tomber de sommeil, et recommence en se réveillant.
const SUITE_PETIT := {
	curieux = {joueur = 0.72, calme = 0.18, endormi = 0.10},
	joueur = {endormi = 0.55, calme = 0.20, curieux = 0.25},
	calme = {endormi = 0.45, joueur = 0.40, curieux = 0.15},
	endormi = {joueur = 0.62, curieux = 0.33, calme = 0.05},
}
const DUREES := {  ## du plus court au plus long (s)
	curieux = Vector2(45, 100),
	joueur = Vector2(35, 80),
	calme = Vector2(50, 115),
	endormi = Vector2(100, 230),
}
const PETIT := 7.0  ## jusqu'à cet âge (mois), il vit comme un chaton
## Chacun son caractère.
const CARACTERES := {
	wisti = {toi = 1.5, salue = 1.3, folie = 1.3, suit = 1.2},
	bibou = {fenetre = 1.4, buffet = 1.3, coussin = 1.2, embuscade = 1.3},
}

var chat: Chat
var phase := CURIEUX
var reste := 50.0

var _ici := 0  ## combien de choses il a déjà faites sans changer de place
var _propre := 0.0  ## il vient de se laver : pas tout de suite


func _init(c: Chat) -> void:
	chat = c
	phase = [CURIEUX, JOUEUR, CALME].pick_random()
	reste = randf_range(20.0, 60.0)


func petit() -> bool:
	return chat.mois < PETIT


func maj(delta: float) -> void:
	reste -= delta
	_propre -= delta
	if chat._joue():
		if phase != JOUEUR:
			prend(JOUEUR)
		reste = maxf(reste, 6.0)
	elif chat._caresse > 0.3 and phase in [JOUEUR, CURIEUX]:
		prend(CALME)
	if chat.etat in ["toilette", "soin"]:
		_propre = 50.0
	if reste <= 0.0:
		prend(_apres())


func prend(quoi: String) -> void:
	phase = quoi
	_ici = 0
	var d: Vector2 = DUREES[quoi]
	reste = randf_range(d.x, d.y)
	if petit():
		reste *= {joueur = 1.35, calme = 0.5, curieux = 0.8}.get(quoi, 0.85)
	if quoi == ENDORMI:
		reste *= lerpf(1.0, 1.6, Heure.nuit())


## Tu l'appelles, ou il te retrouve : il est à toi.
func pour_toi() -> void:
	if phase == ENDORMI or reste < 30.0:
		prend(JOUEUR if randf() < (0.6 if petit() else 0.35) else CALME)


## Un bruit l'a réveillé : il lève la tête et regarde ; il se rendort, ou il se lève.
func reveille(ou: Vector3) -> void:
	chat.oublie()
	chat._plan.append(Envies.pose("couche", 0.8, randf_range(2.0, 4.5)))
	chat.attention.guette(ou, 3.0)
	if randf() < 0.45:
		prend(CURIEUX)


func _apres() -> String:
	var poids: Dictionary = (SUITE_PETIT if petit() else SUITE)[phase].duplicate()
	var n := Heure.nuit()
	if poids.has(ENDORMI):
		poids.endormi *= lerpf(1.0, 1.9, n) * lerpf(1.7, 0.6, chat.energie)
	if poids.has(JOUEUR):
		poids.joueur *= lerpf(1.0, 0.5, maxf(n - 0.55, 0.0) / 0.45) * lerpf(0.3, 1.3, chat.energie)
	var l := chat.compagnon
	if l and l.visible and l.position.distance_to(chat.position) < 3.0:
		var la := l.humeur.phase
		if poids.has(la):
			poids[la] *= {joueur = 2.4, endormi = 1.7}.get(la, 1.0)
	return tire(poids)


static func tire(poids: Dictionary) -> String:
	var total := 0.0
	for quoi: String in poids:
		total += poids[quoi]
	var t := randf() * total
	for quoi: String in poids:
		t -= poids[quoi]
		if t <= 0.0:
			return quoi
	return "" if poids.is_empty() else poids.keys()[-1]


func penche(envies: Dictionary) -> void:
	var g: Dictionary = GOUTS[phase]
	var soi: Dictionary = CARACTERES.get(chat.qui, {})
	for e: String in envies:
		if envies[e] < 100.0:  # au-delà, c'est décidé
			envies[e] *= g.get(e, 1.0) * soi.get(e, 1.0)
	if _propre > 0.0 and envies.has("toilette"):
		envies.toilette *= 0.2


# ---------------------------------------------------------------- sans changer de place


## Il est bien là où il est : il y fait autre chose, au lieu de repartir. Vide : il s'en va.
func ici() -> Array[Dictionary]:
	if chat.cascade.actif() or chat.etage == Lieux.CARTON:
		return []
	if phase == ENDORMI and chat.etat in Chat.COUCHEES:
		return _dort_encore()
	if phase == CALME and _ici < 3 and chat.etat in ["assis", "couche", "allonge", "pain", "pacha"]:
		_ici += 1
		if randf() < 0.72:
			return _reste_la()
	_ici = 0
	return []


## Une vraie sieste : il se retourne, change de position, et se rendort.
func _dort_encore() -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	var poids := {rond = 3.0, pain = 1.0}
	if chat.etage == Lieux.SOL:
		poids.merge({etale = 1.8, allonge = 0.8})
	poids.erase(chat.etat)
	if chat.etat in Chat.PAR_COUCHE:
		var bouge := Envies.pose("couche", 1.7, randf_range(0.6, 2.6))
		if randf() < 0.4:
			bouge.geste = {quoi = "babines", dure = 0.75, sens = 1.0}
		suite.append(bouge)
	var dure := minf(randf_range(26.0, 60.0), maxf(reste, 14.0))
	suite.append(Envies.pose(tire(poids), 1.9, dure))
	return suite


## Posé, il se lave, regarde autour de lui, se couche, se rassoit.
func _reste_la() -> Array[Dictionary]:
	var au_sol := chat.etage == Lieux.SOL
	var suite: Array[Dictionary] = []
	if chat.etat == "assis":
		var poids := {pain = 1.0, couche = 0.9, veille = 1.1}
		if au_sol:
			poids.merge({toilette = 0.3 if _propre > 0.0 else 1.6, allonge = 0.8})
		match tire(poids):
			"toilette":
				return Envies.toilette()
			"veille":
				return [Envies.pose("assis", 1.0, randf_range(6.0, 12.0))]
			"pain":
				return [Envies.pose("pain", 1.4, randf_range(12.0, 24.0))]
			"allonge":
				return Envies.couche(randf_range(12.0, 22.0), 0.0)
		return [Envies.pose("couche", 1.4, randf_range(10.0, 20.0))]
	if chat.etat in Chat.PAR_COUCHE:
		suite.append(Envies.pose("couche", 1.4, randf_range(3.0, 9.0)))
	if randf() < 0.55:
		suite.append(Envies.pose("assis", 1.4, randf_range(3.0, 7.0)))
	else:
		suite.append(Envies.pose("pain", 1.5, randf_range(12.0, 22.0)))
	return suite
