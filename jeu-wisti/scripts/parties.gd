class_name Parties
extends RefCounted
## Plusieurs parties sur le même téléphone. Celle qu'on joue est toujours à la même place
## (Partie.CHEMIN) ; les autres attendent, chacune dans sa boîte. À chaque étape, une partie est
## écrite entière avant que quoi que ce soit ne soit remplacé : même coupé net, rien ne se perd.

const COMBIEN := 3
const BOITE := "user://partie_%d.cfg"
const COPIE := "user://partie.neuf.cfg"


## Le numéro de celle qu'on joue.
static func ici() -> int:
	var f := ConfigFile.new()
	if f.load(Partie.CHEMIN) != OK:
		return 1
	return clampi(int(f.get_value("partie", "place", 1)), 1, COMBIEN)


## Ce qu'on en montre : {jours, pieces, mois = {wisti, bibou}}, ou rien si la place est libre.
static func resume(n: int) -> Dictionary:
	var f := Partie.lit(Partie.CHEMIN if n == ici() else BOITE % n)
	if f == null:
		return {}
	var p := Partie.new()
	p.grandi = int(f.get_value("moments", "grandi", -1))
	return {
		jours = maxi(int(f.get_value("moments", "jours", 1)), 1),
		pieces = maxi(int(f.get_value("affaires", "pieces", 0)), 0),
		mois = {wisti = p.mois("wisti"), bibou = p.mois("bibou")},
	}


## Met de côté celle qu'on joue. Faux si elle n'a pas pu être écrite : alors on ne touche à rien.
static func _range() -> bool:
	var f := Partie.lit(Partie.CHEMIN)
	if f == null:  # elle n'est pas encore commencée
		return true
	return _ecrit(f, BOITE % ici())


## Reprend celle qui attend à cette place.
static func reprend(n: int) -> bool:
	if n == ici():
		return false
	var f := Partie.lit(BOITE % n)
	if f == null or not _range():
		return false
	_garde_les_reglages(f)
	f.set_value("partie", "place", n)
	return _ecrit(f, Partie.SECOURS) and _ecrit(f, Partie.CHEMIN)


## Tout recommence, au refuge ; celle qu'on jouait attend dans sa boîte.
static func neuve(n: int) -> bool:
	if n == ici() or not resume(n).is_empty() or not _range():
		return false
	var f := ConfigFile.new()  # rien d'autre que les réglages : pour le jeu, c'est la première fois
	_garde_les_reglages(f)
	f.set_value("partie", "place", n)
	DirAccess.remove_absolute(Partie.SECOURS)
	return _ecrit(f, Partie.CHEMIN)


## La dernière qu'on a jouée, parmi celles qui attendent ; 0 s'il n'y en a pas.
static func derniere() -> int:
	var mieux := 0
	var quand := 0.0
	for n in range(1, COMBIEN + 1):
		var f := Partie.lit(BOITE % n) if n != ici() else null
		if f and float(f.get_value("wisti", "vu", 0.0)) > quand:
			quand = f.get_value("wisti", "vu", 0.0)
			mieux = n
	return mieux


## Ce que l'ancienne partie laissait en mémoire.
static func oublie() -> void:
	PageAmenage.oublie()
	PageCarte.oublie()
	Attention.oublie()


static func jette(n: int) -> void:
	if n != ici():
		DirAccess.remove_absolute(BOITE % n)


## Le son, la finesse, l'heure... : c'est le téléphone, pas la partie.
static func _garde_les_reglages(f: ConfigFile) -> void:
	var avant := ConfigFile.new()
	if avant.load(Partie.CHEMIN) != OK or not avant.has_section("reglages"):
		return
	for quoi in avant.get_section_keys("reglages"):
		if quoi != "qui":
			f.set_value("reglages", quoi, avant.get_value("reglages", quoi))


## D'abord à côté, puis relue, et seulement alors à sa place, d'un seul coup.
static func _ecrit(f: ConfigFile, ou: String) -> bool:
	if f.save(COPIE) != OK:
		return false
	var relue := ConfigFile.new()
	if relue.load(COPIE) != OK or relue.encode_to_text() != f.encode_to_text():
		return false
	return DirAccess.rename_absolute(COPIE, ou) == OK
