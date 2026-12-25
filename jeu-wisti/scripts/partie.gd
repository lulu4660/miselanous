class_name Partie
extends RefCounted
## Tout ce qui est gardé d'une fois sur l'autre : ses besoins, tes affaires, tes réglages.

const CHEMIN := "user://wisti.cfg"
const HEURE := 3600.0
## En combien d'heures il passe de « tout va bien » à « au plus bas ». Jamais il n'en souffre.
const FAIM := 14.0
const SOIF := 11.0
const POIL := 60.0
const PLEIN := 100000

var vu := 0.0  ## la dernière fois que tu es venu
var affection := 0.0
var ventre := 0.62  ## 1 : repu, 0 : affamé
var soif := 0.70  ## 1 : désaltéré
var poil := 0.72  ## 1 : magnifique
var pieces := 120
var affaires := {plumeau = 1, balle = 1, brosse = 1, eau = 1, croquettes = 3, friandise = 2}
var tresors := {}
var son := true
var musique := true
var vibrations := true
var sait_guider := false  ## on lui a déjà montré comment mener Wisti dehors
var sait := {}  ## les gestes qu'on a déjà faits, qu'il n'est plus utile de montrer
var nettete := 4
var ronde := true  ## l'horloge à aiguilles
var nettete_dehors := 4
var jours := 1
var dernier_jour := ""
var balades := 0
var repas := 0
var temps_cajole := 0.0


func charge() -> bool:
	var f := ConfigFile.new()
	if f.load(CHEMIN) != OK:
		return false
	vu = float(f.get_value("wisti", "vu", 0.0))
	affection = _borne(f, "wisti", "affection", affection, 100.0)
	ventre = _borne(f, "besoins", "ventre", ventre)
	soif = _borne(f, "besoins", "soif", soif)
	poil = _borne(f, "besoins", "poil", poil)
	pieces = clampi(int(f.get_value("affaires", "pieces", pieces)), 0, PLEIN)
	affaires = _dico(f, "affaires", "liste", affaires)
	tresors = _dico(f, "affaires", "tresors", tresors)
	son = bool(f.get_value("reglages", "son", son))
	musique = bool(f.get_value("reglages", "musique", musique))
	vibrations = bool(f.get_value("reglages", "vibrations", vibrations))
	sait_guider = bool(f.get_value("moments", "sait_guider", false))
	# avant la 0.22, on ne notait pas encore les gestes : qui a déjà joué les connaît
	sait = _dico(f, "moments", "sait", _tout_su())
	nettete = int(f.get_value("reglages", "nettete", nettete))
	nettete_dehors = int(f.get_value("reglages", "nettete_dehors", nettete))
	ronde = bool(f.get_value("reglages", "ronde", ronde))
	jours = maxi(int(f.get_value("moments", "jours", jours)), 1)
	dernier_jour = str(f.get_value("moments", "dernier_jour", dernier_jour))
	balades = maxi(int(f.get_value("moments", "balades", 0)), 0)
	repas = maxi(int(f.get_value("moments", "repas", 0)), 0)
	temps_cajole = maxf(float(f.get_value("moments", "caresses", 0.0)), 0.0)
	# le temps a passé sans toi : il s'est débrouillé, mais il t'attend un peu
	passe(clampf(Time.get_unix_time_from_system() - vu, 0.0, 200.0 * HEURE), 0.12)
	return true


func sauve() -> void:
	vu = Time.get_unix_time_from_system()
	var f := ConfigFile.new()
	f.set_value("wisti", "affection", affection)
	f.set_value("wisti", "vu", vu)
	f.set_value("besoins", "ventre", ventre)
	f.set_value("besoins", "soif", soif)
	f.set_value("besoins", "poil", poil)
	f.set_value("affaires", "pieces", pieces)
	f.set_value("affaires", "liste", affaires)
	f.set_value("affaires", "tresors", tresors)
	f.set_value("reglages", "son", son)
	f.set_value("reglages", "musique", musique)
	f.set_value("reglages", "vibrations", vibrations)
	f.set_value("reglages", "nettete", nettete)
	f.set_value("reglages", "nettete_dehors", nettete_dehors)
	f.set_value("reglages", "ronde", ronde)
	f.set_value("moments", "sait_guider", sait_guider)
	f.set_value("moments", "sait", sait)
	f.set_value("moments", "jours", jours)
	f.set_value("moments", "dernier_jour", dernier_jour)
	f.set_value("moments", "balades", balades)
	f.set_value("moments", "repas", repas)
	f.set_value("moments", "caresses", temps_cajole)
	f.save(CHEMIN)


func _borne(f: ConfigFile, ou: String, quoi: String, defaut: float, fin := 1.0) -> float:
	return clampf(float(f.get_value(ou, quoi, defaut)), 0.0, fin)


static func _tout_su() -> Dictionary:
	var su := {}
	for nom: String in Guide.PAS:
		su[nom] = true
	return su


func _dico(f: ConfigFile, ou: String, quoi: String, defaut: Dictionary) -> Dictionary:
	var d: Variant = f.get_value(ou, quoi, defaut)
	return d if d is Dictionary else defaut


func passe(secondes: float, fond := 0.0) -> void:
	var h := secondes / HEURE
	ventre = maxf(ventre - h / FAIM, minf(ventre, fond))
	soif = maxf(soif - h / SOIF, minf(soif, fond))
	poil = maxf(poil - h / POIL, minf(poil, fond))


## Vrai si c'est un nouveau jour ensemble.
func nouveau_jour() -> bool:
	var j := Time.get_date_string_from_system()
	if j == dernier_jour:
		return false
	var premier := dernier_jour == ""
	dernier_jour = j
	if premier:
		return false
	jours += 1
	return true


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


func mot_lien() -> String:
	return mot(
		1.0 - affection / 100.0,
		["Il te découvre", "Bon copain", "Grand ami", "Inséparables", "Pour la vie"]
	)
