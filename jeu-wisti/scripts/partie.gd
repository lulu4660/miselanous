class_name Partie
extends RefCounted
## Tout ce qui est gardé d'une fois sur l'autre : ses besoins, tes affaires, tes réglages.

const DESSIN := 34  ## on a changé la façon de dessiner : la finesse trouvée avant ne vaut plus
const CHEMIN := "user://wisti.cfg"
const SECOURS := "user://wisti.avant.cfg"  ## la sauvegarde d'avant, si la dernière est abîmée
const BROUILLON := "user://wisti.neuf.cfg"
## À augmenter quand une donnée change de sens, avec sa conversion dans _remonte().
const VERSION := 2
const HEURE := 3600.0
## En combien d'heures il passe de « tout va bien » à « au plus bas ». Jamais il n'en souffre.
const FAIM := 14.0
const SOIF := 11.0
const POIL := 60.0
const ENNUI := 11.0
const PLEIN := 100000
const ATTENDENT := 3  ## sans toi, ils ne grandissent pas de plus de jours que ça : tu ne rates rien

var foyer := Foyer.new()  ## la maison, et les meubles
var vu := 0.0  ## la dernière fois que tu es venu
var qui := "wisti"  ## celui dont on s'occupe
## Chacun ses besoins, de 0 à 1 (repu, désaltéré, le poil magnifique, bien amusé), et son amitié,
## de 0 à 100.
var besoins := {
	wisti = {affection = 0.0, ventre = 0.62, soif = 0.70, poil = 0.72, jeu = 0.62},
	bibou = {affection = 0.0, ventre = 0.66, soif = 0.74, poil = 0.80, jeu = 0.55},
}
## Ceux de celui dont on s'occupe.
var affection: float:
	get:
		return besoins[qui].affection
	set(v):
		besoins[qui].affection = v
var ventre: float:
	get:
		return besoins[qui].ventre
	set(v):
		besoins[qui].ventre = v
var soif: float:
	get:
		return besoins[qui].soif
	set(v):
		besoins[qui].soif = v
var poil: float:
	get:
		return besoins[qui].poil
	set(v):
		besoins[qui].poil = v
var jeu: float:
	get:
		return besoins[qui].jeu
	set(v):
		besoins[qui].jeu = v
var pieces := 120  ## et ce que donne Maisonnee.bienvenue()
## Ce qu'on a dès le début ; une mise à jour apporte ses cadeaux aux parties déjà commencées.
var affaires := {
	plumeau = 1,
	balle = 1,
	brosse = 1,
	eau = 1,
	croquettes = 3,
	friandise = 2,
	carton = 1,
	reflet = 1,
	herbe = 1,
}
var tresors := {}
var litiere := {}  ## t : la prochaine visite au bac (s) ; fois, propre : visites et nettoyages
var betises := {}  ## combien de fois il a fait chacune (voir Betises)
var carton := false  ## il y a un carton sur le tapis
var fermee := false  ## on passe à une autre : elle est rangée, on n'y écrit plus
var compteur := false  ## les images par seconde, dans un coin
var son := true
var musique := true
var vibrations := true
var nouvelles := false  ## les notifications, si tu les as voulues
var heure := ""  ## la lumière qu'on a choisie ; vide : la vraie heure (Heure.NOMS)
var sait_guider := false  ## on lui a déjà montré comment mener Wisti dehors
var sait := {}  ## les gestes qu'on a déjà faits, qu'il n'est plus utile de montrer
var nettete := 4
var reglee := false  ## cette finesse a déjà été cherchée sur ce téléphone
var reglee_dehors := false
var ronde := true  ## l'horloge à aiguilles
var nettete_dehors := 4
var jours := 1
var dernier_jour := ""
var grandi := -1  ## les jours passés depuis l'adoption ; -1 : ils étaient déjà grands (Croissance)
var dehors := {}  ## qui est passé au jardin par la chatière
var journal: Array = []  ## ce qu'ils ont fait sans toi : {t = quand, q = qui, m = mots, i = image}
var envies := {}  ## les trois envies du jour : {jour, l = [{i, q, n}]} (voir Aujourdhui)
var balades := 0
var repas := 0
var temps_cajole := 0.0

var _version_lue := 0
var _lu := ConfigFile.new()  ## tel qu'on l'a trouvé : ce qu'on n'y comprend pas est gardé


## Faux si c'est la toute première fois.
func charge() -> bool:
	var f := _ouvre(CHEMIN)
	if f == null:
		f = _ouvre(SECOURS)
	if f == null:  # avant la 0.24, il n'y avait pas de marque de fin
		f = _ouvre(CHEMIN, false)
	if f == null:
		_neuve()
		return false
	_lu = f
	_remonte(f, int(_valeur(f, "fin", "version", 0)))
	vu = _valeur(f, "wisti", "vu", 0.0)
	for c: String in besoins:
		var b: Dictionary = besoins[c]
		var ou := "besoins" if c == "wisti" else c  # Bibou n'est arrivé qu'à la 0.28
		b.affection = _borne(f, c, "affection", b.affection, 100.0)
		for quoi: String in ["ventre", "soif", "poil", "jeu"]:
			b[quoi] = _borne(f, ou, quoi, b[quoi])
	qui = _valeur(f, "reglages", "qui", qui)
	if not besoins.has(qui):
		qui = "wisti"
	pieces = clampi(_valeur(f, "affaires", "pieces", pieces), 0, PLEIN)
	affaires = _compte(_valeur(f, "affaires", "liste", affaires))
	if not f.has_section_key("affaires", "carton"):  # il vient d'avant la 0.25
		affaires.merge({carton = 1, reflet = 1, herbe = 1})
	tresors = _compte(_valeur(f, "affaires", "tresors", tresors))
	for quoi: String in ["t", "fois", "propre"]:
		if f.has_section_key("litiere", quoi):
			litiere[quoi] = maxf(_valeur(f, "litiere", quoi, 0.0), 0.0)
	betises = _compte(_valeur(f, "moments", "betises", betises))
	carton = _valeur(f, "affaires", "carton", carton)
	foyer.lit(_valeur(f, "maison", "foyer", {}))
	if _version_lue < 2:  # il vient d'avant la maison : ses meubles l'attendent dans la réserve
		foyer.rend_l_ancien_salon()
	_regle(f)
	sait_guider = _valeur(f, "moments", "sait_guider", false)
	# avant la 0.22, on ne notait pas encore les gestes : qui a déjà joué les connaît
	sait = _valeur(f, "moments", "sait", _tout_su())
	if _version_lue < 2:  # la maison, il ne la connaît pas encore
		sait.erase("amenager")
	reglee_dehors = reglee and _valeur(f, "moments", "balades", 0) > 0
	dehors = _valeur(f, "moments", "dehors", {})
	jours = maxi(_valeur(f, "moments", "jours", jours), 1)
	dernier_jour = _valeur(f, "moments", "dernier_jour", dernier_jour)
	grandi = maxi(_valeur(f, "moments", "grandi", -1), -1)
	journal = _valeur(f, "moments", "journal", []).filter(
		func(l: Variant) -> bool: return l is Dictionary and l.has_all(["t", "q", "m", "i"])
	)
	envies = _valeur(f, "moments", "envies", {})
	if not _envies_saines(envies.get("l")):
		envies = {}
	balades = maxi(_valeur(f, "moments", "balades", 0), 0)
	repas = maxi(_valeur(f, "moments", "repas", 0), 0)
	temps_cajole = maxf(_valeur(f, "moments", "caresses", 0.0), 0.0)
	if not sait.has("chatiere"):  # la maison d'avant n'en avait pas
		sait["chatiere"] = true
		foyer.perce_la_chatiere()
	# le temps a passé sans toi : il s'est débrouillé, mais il t'attend un peu
	passe(clampf(Time.get_unix_time_from_system() - vu, 0.0, 200.0 * HEURE), 0.12)
	return true


## Une partie toute neuve sur un téléphone déjà réglé (voir Parties).
func _neuve() -> void:
	var f := ConfigFile.new()
	if f.load(CHEMIN) == OK and f.has_section_key("partie", "place"):
		_lu = f
		_regle(f)


## Ce qui tient au téléphone, et pas à la partie.
func _regle(f: ConfigFile) -> void:
	son = _valeur(f, "reglages", "son", son)
	musique = _valeur(f, "reglages", "musique", musique)
	vibrations = _valeur(f, "reglages", "vibrations", vibrations)
	nouvelles = _valeur(f, "reglages", "nouvelles", nouvelles)
	compteur = _valeur(f, "reglages", "compteur", compteur)
	ronde = _valeur(f, "reglages", "ronde", ronde)
	heure = _valeur(f, "reglages", "heure", heure)
	if not Heure.NOMS.has(heure):
		heure = ""
	# sinon la finesse a été trouvée avec un dessin plus lourd
	reglee = _valeur(f, "reglages", "dessin", 0) == DESSIN
	if reglee:
		nettete = _valeur(f, "reglages", "nettete", nettete)
		nettete_dehors = _valeur(f, "reglages", "nettete_dehors", nettete)


func sauve() -> void:
	if fermee:
		return
	vu = Time.get_unix_time_from_system()
	var f := _lu
	f.set_value("wisti", "vu", vu)
	for c: String in besoins:
		f.set_value(c, "affection", besoins[c].affection)
		for quoi: String in ["ventre", "soif", "poil", "jeu"]:
			f.set_value("besoins" if c == "wisti" else c, quoi, besoins[c][quoi])
	f.set_value("reglages", "qui", qui)
	f.set_value("affaires", "pieces", pieces)
	f.set_value("affaires", "liste", affaires)
	f.set_value("affaires", "tresors", tresors)
	f.set_value("affaires", "carton", carton)
	for quoi: String in litiere:
		f.set_value("litiere", quoi, float(litiere[quoi]))
	f.set_value("maison", "foyer", foyer.ecrit())
	f.set_value("reglages", "son", son)
	f.set_value("reglages", "musique", musique)
	f.set_value("reglages", "vibrations", vibrations)
	f.set_value("reglages", "nouvelles", nouvelles)
	f.set_value("reglages", "compteur", compteur)
	f.set_value("reglages", "heure", heure)
	f.set_value("reglages", "dessin", DESSIN if reglee else 0)
	f.set_value("reglages", "nettete", nettete)
	f.set_value("reglages", "nettete_dehors", nettete_dehors)
	f.set_value("reglages", "ronde", ronde)
	f.set_value("moments", "sait_guider", sait_guider)
	f.set_value("moments", "sait", sait)
	f.set_value("moments", "betises", betises)
	f.set_value("moments", "dehors", dehors)
	f.set_value("moments", "journal", journal)
	f.set_value("moments", "envies", envies)
	f.set_value("moments", "jours", jours)
	f.set_value("moments", "dernier_jour", dernier_jour)
	f.set_value("moments", "grandi", grandi)
	f.set_value("moments", "balades", balades)
	f.set_value("moments", "repas", repas)
	f.set_value("moments", "caresses", temps_cajole)
	# en dernier : sans cette marque, on sait que l'écriture s'est arrêtée en route
	if f.has_section("fin"):
		f.erase_section("fin")
	f.set_value("fin", "version", maxi(VERSION, _version_lue))
	# d'abord à côté ; elle ne prend sa place qu'une fois entière, d'un seul coup
	if f.save(BROUILLON) != OK or _ouvre(BROUILLON) == null:
		return
	if _ouvre(CHEMIN):
		DirAccess.copy_absolute(CHEMIN, SECOURS)
	DirAccess.rename_absolute(BROUILLON, CHEMIN)


## Tout oublier (pour les essais). AGES="3 6" : ils y sont petits.
static func efface() -> void:
	var ages := OS.get_environment("AGES").split_floats(" ", false)
	if ages.size() == 2:
		Croissance.forces = {wisti = ages[0], bibou = ages[1]}
	for f: String in [CHEMIN, SECOURS, BROUILLON]:
		DirAccess.remove_absolute(f)
	for n in range(1, Parties.COMBIEN + 1):
		DirAccess.remove_absolute(Parties.BOITE % n)


## Une partie telle qu'elle est écrite ; rien si elle est abîmée ou pas commencée.
static func lit(chemin: String) -> ConfigFile:
	return _ouvre(chemin)


## Une sauvegarde entière, ou rien.
static func _ouvre(chemin: String, entiere := true) -> ConfigFile:
	if not FileAccess.file_exists(chemin):
		return null
	var f := ConfigFile.new()
	if f.load(chemin) != OK or not f.has_section_key("wisti", "vu"):
		return null
	if entiere and not f.has_section_key("fin", "version"):
		return null
	return f


## Les sauvegardes d'une ancienne version, mises au goût du jour, étape par étape.
func _remonte(_f: ConfigFile, version: int) -> void:
	_version_lue = version
	# if version < 3: … (convertir ici ce qui a changé de sens)


## Ce qui est écrit, si c'est bien du même genre que ce qu'on attend.
static func _valeur(f: ConfigFile, ou: String, quoi: String, defaut: Variant) -> Variant:
	var v: Variant = f.get_value(ou, quoi, defaut)
	if v is float and not is_finite(v):
		return defaut
	if typeof(v) == typeof(defaut):
		return v
	if defaut is float and v is int:
		return float(v)
	if defaut is int and v is float:
		return int(v)
	return defaut


static func _envies_saines(l: Variant) -> bool:
	if not l is Array:
		return false
	for e: Variant in l:
		if not (e is Dictionary and e.has_all(["i", "q", "n"]) and Aujourdhui.TOUTES.has(e.i)):
			return false
	return true


## Des quantités : on laisse tomber ce qui n'en est pas.
static func _compte(d: Dictionary) -> Dictionary:
	var bon := {}
	for k: Variant in d:
		if (k is String or k is StringName) and (d[k] is int or d[k] is float):
			bon[k] = clampi(int(d[k]), 0, PLEIN)
	return bon


func _borne(f: ConfigFile, ou: String, quoi: String, defaut: float, fin := 1.0) -> float:
	return clampf(_valeur(f, ou, quoi, defaut), 0.0, fin)


static func _tout_su() -> Dictionary:
	var su := {}
	for nom: String in Guide.PAS:
		su[nom] = true
	return su


func passe(secondes: float, fond := 0.0) -> void:
	var h := secondes / HEURE
	for b: Dictionary in besoins.values():
		b.ventre = maxf(b.ventre - h / FAIM, minf(b.ventre, fond))
		b.soif = maxf(b.soif - h / SOIF, minf(b.soif, fond))
		b.poil = maxf(b.poil - h / POIL, minf(b.poil, fond))
		b.jeu = maxf(b.jeu - h / ENNUI, minf(b.jeu, fond))


static func _jours_entre(a: String, b: String) -> int:
	var d := Time.get_unix_time_from_datetime_string(b) - Time.get_unix_time_from_datetime_string(a)
	return int(d / 86400)


## Vrai si c'est un nouveau jour ensemble.
func nouveau_jour() -> bool:
	var j := Time.get_date_string_from_system()
	if j == dernier_jour:
		return false
	var premier := dernier_jour == ""
	var passes := 1 if premier else _jours_entre(dernier_jour, j)
	dernier_jour = j
	if premier:
		return false
	jours += 1
	if grandi >= 0:
		grandi += clampi(passes, 1, ATTENDENT)
	return true


## Un moment à garder dans leur journal.
func note(mots: String, image: String, eux := "wisti") -> void:
	journal.append({t = Time.get_unix_time_from_system(), q = eux, m = mots, i = image})


## Son âge, en mois.
func mois(lui: String) -> float:
	if Croissance.forces.has(lui):
		return Croissance.forces[lui]
	if grandi < 0:
		return Croissance.ADULTE
	return Croissance.ARRIVEE[lui] + grandi * Croissance.PAR_JOUR


## Ce qu'il peut marcher : un peu plus loin à chaque sortie (m).
func souffle() -> float:
	return minf(62.0 + 6.0 * balades, 120.0)


func a(quoi: String) -> int:
	return int(affaires.get(quoi, 0))


func ajoute(quoi: String, n := 1) -> void:
	affaires[quoi] = clampi(a(quoi) + n, 0, 99)


static func mot(v: float, mots: Array) -> String:
	return mots[clampi(int((1.0 - v) * mots.size()), 0, mots.size() - 1)]


func mot_faim() -> String:
	return mot(ventre, ["Bien repu", "Ça va", "A faim", "Affamé"])


func mot_soif() -> String:
	return mot(soif, ["Désaltéré", "Ça va", "A soif", "Assoiffé"])


func mot_poil() -> String:
	return mot(poil, ["Magnifique", "Bien propre", "Ça va", "Ébouriffé", "En bataille"])


func mot_jeu() -> String:
	return mot(jeu, ["S'amuse bien", "Ça va", "S'ennuie", "S'ennuie ferme"])


func mot_lien() -> String:
	return mot(
		1.0 - affection / 100.0,
		["Il te découvre", "Bon copain", "Grand ami", "Inséparables", "Pour la vie"]
	)
