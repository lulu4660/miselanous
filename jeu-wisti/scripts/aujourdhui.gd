class_name Aujourdhui
extends RefCounted
## Les trois envies du jour : ce qui leur ferait plaisir aujourd'hui, à l'un ou à l'autre. On n'a
## rien à cocher : on le fait, et ils te remercient.

## Chacune : ce qu'on lit, combien il en faut (des secondes, ou des fois), son dessin, et ce qu'il
## faut avoir pour qu'on la propose.
const TOUTES := {
	calin = {mots = "%s veut un gros câlin", but = 40, image = "coeur", s = true},
	bras = {mots = "Porte %s dans tes bras", but = 12, image = "main", s = true},
	brosse = {mots = "Un beau brossage pour %s", but = 20, image = "objet_brosse", s = true},
	repas = {mots = "%s a envie d'un bon repas", but = 1, image = "objet_patee"},
	eau = {mots = "De l'eau bien fraîche pour %s", but = 1, image = "objet_eau"},
	balade = {mots = "Emmène %s en promenade", but = 1, image = "vu_banc", beau = true},
	jardin = {mots = "Deux minutes au jardin avec %s", but = 120, image = "vu_soleil", s = true},
	photo = {mots = "Prends %s en photo", but = 1, image = "objet_album"},
	chatiere = {mots = "%s veut passer par la chatière", but = 1, image = "vu_chatiere"},
	balle = {mots = "Joue à la balle avec %s", but = 35, image = "objet_balle", s = true},
	plumeau = {mots = "%s rêve du plumeau", but = 35, image = "objet_plumeau", s = true},
	souris = {mots = "Lance la souris à %s", but = 35, image = "objet_souris", s = true},
	reflet = {mots = "%s veut chasser le reflet", but = 30, image = "objet_reflet", s = true},
	bulles = {mots = "Des bulles pour %s !", but = 20, image = "objet_bulles", s = true},
}
const COMBIEN := 3
const PRIX := 15
const JOUETS := ["balle", "plumeau", "souris", "reflet", "bulles"]

var salon: Node3D
var partie: Partie
var cadeau := false  ## les trois sont faites : un cadeau attend qu'on soit à la maison

var _pret := false
var _hier := {}  ## ce qu'on avait vu à l'image d'avant


func _init(s: Node3D) -> void:
	salon = s
	partie = s.partie


## Tout est en place : ils savent ce qu'ils veulent.
func _commence() -> void:
	_pret = true
	renouvelle()
	salon.objets.vide.connect(func(quoi: String) -> void: note("eau" if quoi == "eau" else "repas"))
	salon.maison.allees.passe.connect(
		func(c: Chat, _parti: bool) -> void: note("chatiere", 1.0, c.qui)
	)


static func mots(e: Dictionary) -> String:
	return TOUTES[e.i].mots % Duo.NOMS[e.q]


static func fini(l: Array) -> bool:
	return l.all(func(e: Dictionary) -> bool: return e.n >= TOUTES[e.i].but)


## Un nouveau jour : trois nouvelles envies, une au moins pour chacun.
func renouvelle() -> void:
	var j := Time.get_date_string_from_system()
	if partie.envies.get("jour", "") == j and partie.envies.get("l", []).size() == COMBIEN:
		return
	var g := RandomNumberGenerator.new()
	g.seed = hash(j) + partie.jours
	var avant: Array = partie.envies.get("l", []).map(func(e: Dictionary) -> String: return e.i)
	var l := TOUTES.keys().filter(func(i: String) -> bool: return not i in avant and _possible(i))
	var qui := ["wisti", "bibou"] if salon.maison.allees.tous.size() > 1 else ["wisti"]
	var choix: Array[Dictionary] = []
	var jouet := false
	while choix.size() < COMBIEN and not l.is_empty():
		var i: String = l.pop_at(g.randi() % l.size())
		if i in JOUETS and jouet:  # un seul jouet par jour
			continue
		jouet = jouet or i in JOUETS
		choix.append({i = i, q = str(qui[(choix.size() + g.randi() % 2) % qui.size()]), n = 0.0})
	if qui.size() > 1 and choix.all(func(e: Dictionary) -> bool: return e.q == choix[0].q):
		choix[1].q = "bibou" if choix[1].q == "wisti" else "wisti"
	partie.envies = {jour = j, l = choix}


func _possible(i: String) -> bool:
	if i in JOUETS or i in ["brosse", "eau"]:
		return partie.a(i) > 0
	if TOUTES[i].has("beau"):
		return Meteo.ici().genre in ["soleil", "nuages", "brouillard"]
	return true


## Quelque chose vient d'arriver. qui : avec lequel ; vide : celui dont on s'occupe.
func note(quoi: String, n := 1.0, qui := "") -> void:
	if qui == "":
		qui = salon.chat.qui
	for e: Dictionary in partie.envies.get("l", []):
		if e.i != quoi or e.q != qui or e.n >= TOUTES[quoi].but:
			continue
		e.n += n
		if e.n >= TOUTES[quoi].but:
			_merci(e)


func _merci(e: Dictionary) -> void:
	partie.pieces += PRIX
	var b: Dictionary = partie.besoins[e.q]
	b.affection = minf(b.affection + 1.5, 100.0)
	Bruits.joue("gagne")
	salon.ui.bulle(
		"%s est aux anges !\n+ %d pièces" % [Duo.NOMS[e.q], PRIX], TOUTES[e.i].image, 3.0
	)
	cadeau = fini(partie.envies.l)


## Chaque image : ce que tu fais avec lui, et ce qui l'amuse.
func suit(delta: float) -> void:
	if not _pret:
		_commence()
	var c: Chat = salon.chat
	var maintenant := {
		calin = partie.temps_cajole, balade = partie.balades, poil = partie.besoins[c.qui].poil
	}
	var joue: bool = salon.objets.sorti in JOUETS and c.jeu.fait != ""
	if _hier.get("qui") == c.qui:
		var porte := c.porter.actif
		if porte:
			note("bras", delta)
		elif maintenant.calin > _hier.calin:
			note("calin", delta)
		if maintenant.balade > _hier.balade:
			note("balade")
		if salon.objets.sorti == "brosse" and maintenant.poil > _hier.poil:
			note("brosse", delta)
		if joue or salon.objets.sorti == "bulles":
			note(salon.objets.sorti, delta)
		if salon.maison.allees.au_jardin() and not salon.promenade:
			note("jardin", delta)
	_hier = maintenant
	_hier.qui = c.qui
	for k in salon.duo.chats:
		var b: Dictionary = partie.besoins[k.qui]
		var gai := 0.0
		if k == c and (joue or salon.promenade):
			gai = 0.012
		elif k.excitation > 0.45:
			gai = 0.005
		b.jeu = minf(b.jeu + gai * delta, 1.0)
	if cadeau and salon.ui.a_la_maison() and not salon.ui.occupe():
		cadeau = false
		var quoi: String = salon.maison.cadeau_du_jour()
		if quoi:
			salon.maison.offre(quoi, "Merci pour cette belle journée !")
