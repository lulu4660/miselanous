class_name Chronique
extends RefCounted
## Ce qu'ils font quand tu n'es pas là. L'histoire part de l'instant où tu as fermé le jeu, avec la
## maison comme elle était : elle est la même qu'on la lise en avance, pour les nouvelles qu'ils
## t'envoient, ou au retour, pour leur journal.

const LIVRE := 40  ## leur journal garde les dernières lignes
const PAGE := 5  ## ce qu'on en raconte au retour
const LONGTEMPS := 72.0 * 3600.0  ## au-delà, les jours se ressemblent

## où : maison, jardin ; h : de quelle heure à quelle heure ; pese : souvent ou pas ; note : à quel
## point ça vaut d'être raconté ; il faut : un meuble (début de son nom), ou un jouet (« =balle ») ;
## deux : ils le font ensemble ; ciel : il faut ce temps-là ; donne : ce que ça lui fait.
const ACTES := [
	# ---- à la maison
	{
		ou = "maison",
		h = [8, 21],
		pese = 0.7,
		note = 2,
		image = "portrait_balou",
		balou = true,
		mots =
		[
			"Balou est venu coller son nez à la fenêtre. {lui} l'a regardé de très haut.",
			"Une truffe à la vitre : Balou ! {lui} a fait le gros dos, puis il s'est caché."
		],
		donne = {jeu = 0.1}
	},
	{
		ou = "maison",
		h = [9, 18],
		pese = 3.0,
		note = 1,
		image = "humeur:dort",
		mots =
		[
			"{lui} a dormi {lit}, au creux de la journée.",
			"Longue sieste {lit} : {lui} ronflait un peu.",
			"{lui} s'est roulé en boule {lit}, et n'a plus bougé d'une oreille."
		]
	},
	{
		ou = "maison",
		h = [22, 7],
		pese = 6.0,
		note = 0,
		image = "humeur:dort",
		mots = ["{lui} a passé la nuit {lit}.", "Nuit paisible pour {lui}, {lit}."]
	},
	{
		ou = "maison",
		h = [22, 7],
		pese = 2.6,
		note = 2,
		image = "humeur:dort",
		deux = true,
		mots =
		[
			"Ils ont dormi l'un contre l'autre {lit}. On ne savait plus où finissait {lui}.",
			"{lui} a posé la tête sur {autre}, et ils se sont endormis comme ça."
		],
		donne = {jeu = 0.1}
	},
	{
		ou = "maison",
		h = [2, 5],
		pese = 3.4,
		note = 3,
		image = "betise_minuit",
		deux = true,
		mots =
		[
			"Grande course dans toute la maison : {lui} devant, {autre} juste derrière.",
			"{lui} et {autre} ont décidé que c'était l'heure de courir partout. Personne ne sait pourquoi."
		],
		donne = {jeu = 0.35}
	},
	{
		ou = "maison",
		h = [7, 21],
		pese = 1.6,
		note = 1,
		image = "vu_oiseaux",
		mots =
		[
			"{lui} a regardé les oiseaux par la fenêtre en claquant des dents.",
			"Un merle s'est posé devant la fenêtre. {lui} n'a pas cligné des yeux pendant dix minutes."
		],
		donne = {jeu = 0.1}
	},
	{
		ou = "maison",
		h = [7, 21],
		pese = 1.5,
		note = 1,
		image = "humeur:calme",
		mots =
		[
			"{lui} a attendu un moment près de la porte. Il croyait t'avoir entendu.",
			"{lui} s'est assis dans l'entrée, au cas où tu reviendrais."
		]
	},
	{
		ou = "maison",
		h = [8, 23],
		pese = 1.7,
		note = 2,
		image = "objet_balle",
		faut = "=balle",
		mots =
		[
			"{lui} a joué tout seul avec sa balle. Elle est sûrement sous un meuble, maintenant.",
			"{lui} contre la balle : dix à zéro."
		],
		donne = {jeu = 0.35}
	},
	{
		ou = "maison",
		h = [8, 23],
		pese = 1.3,
		note = 2,
		image = "objet_souris",
		faut = "=souris",
		mots = ["{lui} a promené sa souris de pièce en pièce, très fier, en miaulant dedans."],
		donne = {jeu = 0.35}
	},
	{
		ou = "maison",
		h = [8, 23],
		pese = 1.3,
		note = 2,
		image = "betise_carton",
		faut = "=carton",
		mots =
		[
			"{lui} s'est caché dans le carton. {autre} a fait semblant de ne pas le voir.",
			"Le carton est à {lui}, à présent. C'est comme ça."
		],
		donne = {jeu = 0.25}
	},
	{
		ou = "maison",
		h = [6, 24],
		pese = 1.5,
		note = 2,
		image = "betise_glissade",
		deux = true,
		mots =
		[
			"{lui} et {autre} ont joué à chat. Ça tombait bien.",
			"Bagarre pour rire sur le tapis : {autre} a gagné, {lui} dit que non."
		],
		donne = {jeu = 0.35}
	},
	{
		ou = "maison",
		h = [6, 24],
		pese = 1.3,
		note = 1,
		image = "coeur",
		deux = true,
		mots =
		[
			"{lui} a fait toute la toilette de {autre}, derrière les oreilles aussi.",
			"Séance de léchouilles : {lui} s'est occupé de {autre}, et inversement."
		],
		donne = {poil = 0.12}
	},
	{
		ou = "maison",
		h = [8, 22],
		pese = 1.1,
		note = 1,
		image = "humeur:content",
		faut = "griffoir",
		mots = ["{lui} a fait ses griffes sur le griffoir. Le canapé, lui, respire."],
		donne = {jeu = 0.1}
	},
	{
		ou = "maison",
		h = [8, 22],
		pese = 1.4,
		note = 1,
		image = "humeur:content",
		faut = "arbre_",
		mots =
		[
			"{lui} a surveillé tout le monde du haut de l'arbre à chat.",
			"Tout en haut de l'arbre à chat, {lui} s'est pris pour le roi."
		],
		donne = {jeu = 0.12}
	},
	{
		ou = "maison",
		h = [9, 22],
		pese = 1.0,
		note = 2,
		image = "betise_culbute",
		faut = "roue_chat",
		mots = ["{lui} a couru dans sa roue. Il n'est arrivé nulle part, mais très vite."],
		donne = {jeu = 0.4}
	},
	{
		ou = "maison",
		h = [9, 22],
		pese = 0.9,
		note = 2,
		image = "betise_glissade",
		faut = "tunnel",
		mots =
		["{lui} a guetté {autre} depuis le tunnel. Longtemps. Trop longtemps : il s'est endormi."],
		donne = {jeu = 0.2}
	},
	{
		ou = "maison",
		h = [9, 22],
		pese = 0.8,
		note = 1,
		image = "objet_eau",
		faut = "fontaine_chat",
		mots = ["{lui} a passé un long moment à regarder couler la fontaine. Et il a bu, un peu."],
		donne = {soif = 0.3}
	},
	{
		ou = "maison",
		h = [9, 21],
		pese = 0.8,
		note = 3,
		image = "betise_gobelet",
		mots =
		[
			"Quelque chose est tombé dans la cuisine. {lui} regardait déjà ailleurs.",
			"{lui} a poussé un gobelet du bord de la table. Lentement. En te cherchant des yeux."
		],
		donne = {jeu = 0.15}
	},
	{
		ou = "maison",
		h = [9, 21],
		pese = 0.7,
		note = 3,
		image = "betise_rouleau",
		mots = ["{lui} a trouvé le rouleau de papier. Il n'y a plus de rouleau de papier."],
		donne = {jeu = 0.3}
	},
	{
		ou = "maison",
		h = [9, 21],
		pese = 0.6,
		note = 3,
		image = "betise_rideau",
		mots = ["{lui} a grimpé au rideau, puis il s'est demandé comment redescendre."],
		donne = {jeu = 0.2}
	},
	{
		ou = "maison",
		h = [9, 23],
		pese = 0.6,
		note = 2,
		image = "betise_queue",
		mots = ["{lui} a couru après sa queue. Elle lui a échappé."],
		donne = {jeu = 0.15}
	},
	{
		ou = "maison",
		h = [0, 24],
		pese = 2.4,
		note = 2,
		image = "vu_banc",
		ciel = "pluie",
		mots =
		[
			"Il pleuvait. {lui} a écouté les gouttes sur le toit, bien au sec.",
			"{lui} a suivi du bout du nez une goutte qui descendait sur la vitre."
		]
	},
	{
		ou = "maison",
		h = [0, 24],
		pese = 9.0,
		note = 3,
		image = "vu_orage",
		ciel = "orage",
		mots =
		[
			"L'orage a grondé très fort. {lui} s'est fait tout petit en attendant que ça passe.",
			"Au premier coup de tonnerre, {lui} a filé se cacher. Au deuxième, il a bâillé."
		]
	},
	{
		ou = "maison",
		h = [6, 20],
		pese = 5.0,
		note = 1,
		image = "vu_brouillard",
		ciel = "brouillard",
		mots =
		[
			"Il y avait du brouillard. {lui} a cherché le jardin par la fenêtre. Plus de jardin !",
			"{lui} a surveillé le brouillard un long moment. On ne sait jamais."
		]
	},
	{
		ou = "jardin",
		h = [7, 20],
		pese = 4.0,
		note = 2,
		image = "vu_brouillard",
		ciel = "brouillard",
		mots =
		["{lui} s'est promené dans le brouillard. Il est revenu les moustaches pleines de perles."]
	},
	{
		ou = "maison",
		h = [7, 20],
		pese = 4.0,
		note = 3,
		image = "humeur:content",
		ciel = "neige",
		mots = ["Il neigeait ! {lui} a essayé d'attraper les flocons à travers la vitre."],
		donne = {jeu = 0.15}
	},
	{
		ou = "maison",
		h = [9, 22],
		pese = 0.45,
		note = 3,
		image = "piece",
		pieces = 12,
		mots = ["{lui} a fouillé sous le canapé et en a sorti une pièce, toute poussiéreuse."]
	},
	# ---- au jardin
	{
		ou = "jardin",
		h = [8, 19],
		pese = 2.6,
		note = 1,
		image = "vu_soleil",
		ciel = "soleil",
		mots =
		[
			"{lui} s'est allongé au soleil, les quatre pattes en l'air.",
			"Bain de soleil sur la terrasse : {lui} en est revenu tout chaud."
		]
	},
	{
		mois = [4, 10],
		ou = "jardin",
		h = [9, 20],
		pese = 2.0,
		note = 2,
		image = "vu_papillon",
		ciel = "soleil",
		mots =
		[
			"Un papillon est passé. {lui} a bondi trois fois. Le papillon va bien.",
			"{lui} a suivi un papillon jusqu'au fond du jardin."
		],
		donne = {jeu = 0.3}
	},
	{
		ou = "jardin",
		h = [7, 21],
		pese = 1.6,
		note = 1,
		image = "vu_herbe",
		mots =
		[
			"{lui} a mâchonné un brin d'herbe d'un air connaisseur.",
			"{lui} a fait le tour du jardin, et tout reniflé. Tout est en ordre."
		],
		donne = {jeu = 0.15}
	},
	{
		ou = "jardin",
		h = [7, 21],
		pese = 1.3,
		note = 1,
		image = "vu_oiseaux",
		mots =
		["Tapi dans l'herbe, {lui} a guetté un moineau. Le moineau le savait depuis le début."],
		donne = {jeu = 0.25}
	},
	{
		ou = "jardin",
		h = [7, 21],
		pese = 1.3,
		note = 2,
		image = "vu_feuilles",
		faut = "@arbres",
		mots =
		[
			"{lui} a grimpé dans l'arbre. La descente a pris un peu plus de temps.",
			"{lui} a fait ses griffes sur le tronc, puis il est monté voir la vue."
		],
		donne = {jeu = 0.3}
	},
	{
		ou = "jardin",
		h = [7, 22],
		pese = 1.1,
		note = 2,
		image = "vu_fontaine",
		faut = "@eau",
		mots =
		[
			"{lui} a trempé une patte dans l'eau. Puis il l'a secouée, très vexé.",
			"{lui} est resté longtemps à regarder son reflet dans l'eau."
		],
		donne = {soif = 0.2, jeu = 0.1}
	},
	{
		ou = "jardin",
		h = [7, 22],
		pese = 1.0,
		note = 2,
		image = "vu_voisin",
		mots =
		[
			"Le chat des voisins est venu sur la clôture. {lui} et lui se sont regardés sans rien dire.",
			"{lui} a salué le chat des voisins, nez contre nez, à travers la clôture."
		],
		donne = {jeu = 0.15}
	},
	{
		mois = [4, 11],
		ou = "jardin",
		h = [20, 5],
		pese = 2.6,
		note = 3,
		image = "vu_herisson",
		mots =
		[
			"Un hérisson traversait le jardin. {lui} l'a accompagné jusqu'à la haie, à distance polie.",
			"{lui} a voulu renifler le hérisson. Une seule fois."
		],
		donne = {jeu = 0.25}
	},
	{
		ou = "jardin",
		h = [21, 5],
		pese = 1.6,
		note = 2,
		image = "vu_lune",
		mots =
		[
			"{lui} s'est assis sous la lune. On ne voyait plus que ses yeux.",
			"Promenade de nuit pour {lui}, à pas de velours."
		],
		donne = {jeu = 0.15}
	},
	{
		ou = "jardin",
		h = [8, 21],
		pese = 1.5,
		note = 3,
		image = "portrait_balou",
		balou = true,
		rentre = true,
		mots =
		[
			"Balou a sauté la clôture ! {lui} est rentré à toute vitesse, la queue en écouvillon.",
			"Balou voulait jouer. {lui}, non : il a passé la chatière sans même la toucher."
		],
		donne = {jeu = 0.2}
	},
	{
		ou = "jardin",
		h = [8, 18],
		pese = 1.2,
		note = 3,
		image = "vu_ecureuil",
		mots =
		[
			"Un écureuil a volé une noisette sous le nez de {lui}, puis il s'est retourné pour le regarder."
		],
		donne = {jeu = 0.3}
	},
	{
		ou = "jardin",
		h = [7, 21],
		pese = 1.6,
		note = 2,
		image = "vu_papillon",
		deux = true,
		mots =
		[
			"{lui} et {autre} se sont poursuivis autour du jardin, jusqu'à en oublier qui poursuivait qui."
		],
		donne = {jeu = 0.4}
	},
	{
		ou = "jardin",
		h = [0, 24],
		pese = 5.0,
		note = 3,
		image = "vu_goutte",
		ciel = "pluie",
		mots =
		[
			"Il s'est mis à pleuvoir : {lui} est rentré par la chatière, trempé et de mauvaise humeur.",
			"{lui} a couru sous la pluie jusqu'à la chatière. Il y a des petites pattes partout."
		],
		rentre = true
	},
	{
		ou = "jardin",
		h = [7, 20],
		pese = 5.0,
		note = 3,
		image = "vu_flocon",
		ciel = "neige",
		mots =
		[
			"{lui} a posé une patte dans la neige. Puis il a regardé sa patte. Puis la neige.",
			"{lui} a laissé une ligne de petites pattes dans la neige, jusqu'au fond du jardin."
		],
		donne = {jeu = 0.3}
	},
	{
		ou = "jardin",
		h = [7, 22],
		pese = 1.0,
		note = 4,
		image = "",
		tresor = true,
		mots =
		[
			"{lui} est rentré par la chatière avec quelque chose dans la gueule : {objet}. C'est pour toi."
		],
		rentre = true,
		donne = {jeu = 0.2}
	},
]

const LITS := [
	["lit_chat", "dans son petit lit"],
	["panier", "dans son panier"],
	["igloo", "dans l'igloo"],
	["coussin_nuage", "sur le nuage"],
	["hamac_chat", "dans son hamac"],
	["tipi", "sous le tipi"],
	["canape_chat", "sur son canapé à lui"],
	["arbre_", "en haut de l'arbre à chat"],
	["lit_", "au milieu de ton lit"],
	["doux_", "sur le canapé"],
	["nordique_", "sur le canapé"],
	["capitonne_", "sur le canapé"],
	["campagne_", "sur le canapé"],
	["moderne_", "sur le canapé"],
	["bergere", "dans la bergère"],
	["ancien_fauteuil", "dans le fauteuil"],
	["club", "dans le fauteuil"],
	["bibliotheque", "tout en haut de la bibliothèque"],
	["tapis/", "sur le tapis"],
]

var partie: Partie
var _h := RandomNumberGenerator.new()
var _chez := {maison = {}, jardin = {}}  ## ce qu'il y a dans chaque lieu : nom -> rayon
var _deux := true


func _init(p: Partie, a_deux: bool) -> void:
	partie = p
	_deux = a_deux
	for piece: Dictionary in p.foyer.pieces:
		var la: Dictionary = _chez["jardin" if piece.genre == Foyer.JARDIN else "maison"]
		for o: Dictionary in piece.objets:
			var nom := Foyer.nom_de(o)
			la[nom] = "tapis" if o.has("t") else str(Meubles.fiche(o.i).get("rayon", ""))


## De cet instant à cet autre : [{quand, qui, mots, image, note, ou, …}], dans l'ordre.
func ecrit(de: float, jusqu_a: float) -> Array[Dictionary]:
	_h.seed = int(de)
	var l: Array[Dictionary] = []
	var eux: Array = ["wisti", "bibou"] if _deux else ["wisti"]
	var libre := {}
	var ou := {}
	var fait := {}
	for qui: String in eux:
		libre[qui] = de + _h.randf_range(15.0, 45.0) * 60.0
		ou[qui] = "jardin" if partie.dehors.get(qui, false) else "maison"
	var fin := minf(jusqu_a, de + LONGTEMPS)
	while true:
		var qui: String = eux[0]
		for q: String in eux:
			if libre[q] < libre[qui]:
				qui = q
		var t: float = libre[qui]
		if t > fin:
			break
		var a := _choisit(t, ou[qui], fait)
		if a.is_empty():
			libre[qui] = t + 1800.0
			continue
		var autre: String = eux[1 - eux.find(qui)] if _deux else qui
		fait[ACTES.find(a)] = t
		var e := _raconte(a, t, qui, autre)
		l.append(e)
		var dure := _h.randf_range(45.0, 120.0) * 60.0 * (2.0 if a.image == "humeur:dort" else 1.0)
		libre[qui] = t + dure
		if a.has("rentre"):
			ou[qui] = "maison"
		elif _h.randf() < _bouge(t, ou[qui]):
			ou[qui] = "maison" if ou[qui] == "jardin" else "jardin"
		e.apres = ou[qui]
		if e.deux:
			libre[autre] = maxf(libre[autre], t + dure * 0.5)
	return l


## L'envie de changer de côté : ils rentrent la nuit et sous la pluie, ils sortent au soleil.
func _bouge(t: float, ou: String) -> float:
	var sort: bool = partie.foyer.pieces.any(
		func(p: Dictionary) -> bool:
			return p.genre != Foyer.JARDIN and not Sorties.la_chatiere(p).is_empty()
	)
	if not sort:
		return 1.0 if ou == "jardin" else 0.0
	var h := heure(t)
	var ciel := Meteo.a(t)
	var beau := 0.42 if ciel.genre in ["soleil", "nuages"] else 0.08
	if h > 23.0 or h < 6.0:
		beau *= 0.4
	return beau if ou == "maison" else 0.75


func _choisit(t: float, ou: String, fait: Dictionary) -> Dictionary:
	var h := heure(t)
	var ciel: String = Meteo.a(t).genre
	var comme: String = {orage = "pluie", brouillard = "nuages"}.get(ciel, ciel)
	var mois: float = Time.get_date_dict_from_unix_time(int(t)).month
	var poids := PackedFloat32Array()
	var l := []
	for i in ACTES.size():
		var a: Dictionary = ACTES[i]
		if a.ou != ou or not _dans(h, a.h) or (a.has("deux") and not _deux):
			continue
		if a.has("ciel") and not a.ciel in [ciel, comme]:
			continue
		if not a.has("ciel") and ou == "jardin" and comme in ["pluie", "neige"]:
			continue
		if a.has("mois") and not _dans(mois, a.mois):
			continue
		if a.has("balou") and not (Balou.existe() and partie.sait.has("balou")):
			continue  # on ne l'a pas encore rencontré
		if a.has("faut") and not _a(a.faut, ou):
			continue
		if not _deux and "{autre}" in "".join(a.mots):
			continue
		var p: float = a.pese
		if fait.has(i):  # pas deux fois la même histoire d'affilée
			p *= smoothstep(3.0, 30.0, (t - fait[i]) / 3600.0) * 0.8
		l.append(a)
		poids.append(p)
	if l.is_empty():
		return {}
	return l[maxi(_h.rand_weighted(poids), 0)]


func _raconte(a: Dictionary, t: float, qui: String, autre: String) -> Dictionary:
	var mots: String = a.mots[_h.randi() % a.mots.size()]
	var e := {quand = t, qui = qui, note = a.note, image = a.image, deux = a.has("deux"), ou = a.ou}
	if a.has("tresor"):
		var noms := Catalogue.TRESORS.keys()
		e.tresor = noms[_h.randi() % noms.size()]
		e.image = "objet_" + str(e.tresor)
		mots = mots.replace("{objet}", un(e.tresor))
	if a.has("pieces"):
		e.pieces = a.pieces
	if a.has("donne"):
		e.donne = a.donne
	if a.has("rentre"):
		e.rentre = true
	if "{lit}" in mots:
		mots = mots.replace("{lit}", _lit())
	mots = mots.replace("{lui}", Duo.NOMS[qui]).replace("{autre}", Duo.NOMS[autre])
	e.mots = mots
	if e.image.begins_with("humeur:"):
		var h: String = e.image.trim_prefix("humeur:")
		e.image = ("humeur_bibou_" if qui == "bibou" else "humeur_") + h
	return e


## Un endroit où dormir, parmi ce qu'il y a vraiment à la maison.
func _lit() -> String:
	var l := []
	for q: Array in LITS:
		if _a(q[0], "maison"):
			l.append(q[1])
	return "au milieu du parquet" if l.is_empty() else l[_h.randi() % l.size()]


func _a(quoi: String, ou: String) -> bool:
	if quoi.begins_with("="):
		return partie.a(quoi.substr(1)) > 0
	var la: Dictionary = _chez[ou]
	if quoi.begins_with("@"):
		return quoi.substr(1) in la.values()
	return la.keys().any(func(n: String) -> bool: return n.begins_with(quoi))


static func _dans(h: float, bornes: Array) -> bool:
	if bornes[0] < bornes[1]:
		return h >= bornes[0] and h < bornes[1]
	return h >= bornes[0] or h < bornes[1]


## L'heure qu'il est chez toi à cet instant, de 0 à 24.
static func heure(t: float) -> float:
	return fposmod(t / 3600.0 + float(Time.get_time_zone_from_system().bias) / 60.0, 24.0)


## « une plume bleue », « un bouchon »
static func un(tresor: String) -> String:
	var elle := tresor in ["feuille", "plume", "pigne", "coquille"]
	return ("une " if elle else "un ") + str(Catalogue.TRESORS[tresor].nom).to_lower()


## « ce matin », « cette nuit à 3 h », « hier soir »…
static func quand_dit(t: float, maintenant: float) -> String:
	var biais := float(Time.get_time_zone_from_system().bias) * 60.0
	var jours := floori((maintenant + biais) / 86400.0) - floori((t + biais) / 86400.0)
	var h := heure(t)
	var clair := "%d h %02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]
	if maintenant - t < 5400.0:
		return "Il y a %d min" % maxi(int((maintenant - t) / 60.0), 1)
	if h < 5.5:
		if jours == 0:
			return "Cette nuit, " + clair
		return "Dans la nuit, " + clair
	var quel := "matin" if h < 12.0 else "après-midi" if h < 18.0 else "soir"
	if jours == 0:
		return {matin = "Ce matin", soir = "Ce soir"}.get(quel, "Cet après-midi") + ", " + clair
	if jours == 1:
		return "Hier %s, %s" % [quel, clair]
	return "Il y a %d jours, %s" % [jours, clair]


## Au retour : ce qui s'est passé arrive vraiment. Rend ce qui vaut d'être raconté.
func au_retour(de: float, jusqu_a: float) -> Array[Dictionary]:
	var tout := ecrit(de, jusqu_a)
	for e in tout:
		if e.has("apres"):
			partie.dehors[e.qui] = e.apres == "jardin"
		for quoi: String in e.get("donne", {}):
			var b: Dictionary = partie.besoins[e.qui]
			b[quoi] = minf(float(b[quoi]) + float(e.donne[quoi]) * 0.5, 0.9)
	var belles := tout.duplicate()
	belles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _vaut(a) > _vaut(b))
	var vues := {}
	belles = belles.filter(  # pas deux fois la même aventure
		func(e: Dictionary) -> bool:
			var neuve := not vues.has(e.image)
			vues[e.image] = true
			return neuve
	)
	belles = belles.slice(0, PAGE)
	belles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.quand < b.quand)
	for e: Dictionary in belles:  # ce qu'ils ont trouvé, on ne l'a que si on le raconte
		if e.has("tresor"):
			partie.tresors[e.tresor] = int(partie.tresors.get(e.tresor, 0)) + 1
		partie.pieces += int(e.get("pieces", 0))
		partie.journal.append({t = e.quand, q = e.qui, m = e.mots, i = e.image})
	partie.journal = partie.journal.slice(-LIVRE)
	var l: Array[Dictionary] = []
	l.assign(belles)
	return l


static func _vaut(e: Dictionary) -> float:
	return float(e.note) + fposmod(e.quand * 0.013, 0.9)
