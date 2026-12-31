class_name Heure
extends RefCounted
## L'heure qu'il est chez Wisti : la même que chez toi. Le soleil se lève et se couche quand il
## le fait vraiment, à cette saison ; la lumière du salon et l'humeur de Wisti suivent.

## Les cinq lumières de la journée, dans l'ordre (atelier/piece/heures.py).
const ETATS: Array[String] = ["matin", "jour", "or", "soir", "nuit"]
const NOMS := {
	"": "La vraie heure",
	"matin": "Le matin",
	"jour": "Le plein jour",
	"or": "La fin d'après-midi",
	"soir": "Le soir",
	"nuit": "La nuit",
}
const LATITUDE := 47.0
## Ses pupilles, et ce dont il a plus ou moins envie : le jour il paresse au soleil, la nuit il
## dort ; à l'aube et quand le soir tombe, il est tout fou, comme tous les chats.
const PUPILLES := {
	"matin": 0.50, "jour": 0.42, "or": 0.56, "soir": 0.60, "nuit": 0.64, "noire": 0.70
}
## De combien l'œil s'habitue au peu de lumière, en regardant un chat noir.
const ADAPTE := {"matin": 1.0, "jour": 1.0, "or": 1.0, "soir": 1.45, "nuit": 2.3, "noire": 1.7}
const HUMEURS := {
	matin = {folie = 1.7, fenetre = 1.8, toilette = 1.4},
	jour = {soleil = 2.0, fauteuil = 1.6, folie = 0.7, coussin = 1.4},
	soir = {folie = 2.2, toi = 1.3, soleil = 0.8},
	nuit = {fauteuil = 3.2, coussin = 2.0, soleil = 1.8, folie = 0.6, fenetre = 0.6, tapis = 0.6},
}

static var choix := ""  ## le réglage du joueur ; vide : la vraie heure
static var forcee := -1.0  ## essais : l'heure qu'il est, au lieu de la vraie


## L'heure du téléphone, avec ses minutes (14.5 : quatorze heures trente).
static func maintenant() -> float:
	if forcee >= 0.0:
		return forcee
	var t := Time.get_time_dict_from_system()
	return t.hour + t.minute / 60.0 + t.second / 3600.0


## Quand le soleil se lève et se couche aujourd'hui (x, y).
static func soleil() -> Vector2:
	var d := Time.get_date_dict_from_system()
	var jour: float = (d.month - 1) * 30.44 + d.day
	var decalage: int = Time.get_time_zone_from_system().bias
	# à l'heure d'été, midi au soleil tombe une heure plus tard à la montre
	var midi := 12.8 if decalage <= 60 else (13.8 if decalage == 120 else 12.8)
	return Vector2(midi - demi_jour(jour), midi + demi_jour(jour))


## La moitié de la durée du jour, en heures.
static func demi_jour(jour: float) -> float:
	var penche := deg_to_rad(-23.44) * cos(TAU * (jour + 10.0) / 365.25)
	return acos(clampf(-tan(deg_to_rad(LATITUDE)) * tan(penche), -1.0, 1.0)) / TAU * 24.0


## Ce que vaut un réglage donné moment par moment, à cet instant.
static func selon(table: Dictionary) -> float:
	var m := moment()
	return lerpf(table[m.de], table[m.vers], m.k)


## Où en est la lumière : de quel moment vers quel autre, et de combien (k, de 0 à 1).
static func moment(h := -1.0, s := Vector2.ZERO) -> Dictionary:
	if choix != "":
		return {de = choix, vers = choix, k = 0.0}
	h = maintenant() if h < 0.0 else h
	s = soleil() if s == Vector2.ZERO else s
	# en hiver la journée est courte : le matin et la fin d'après-midi en prennent leur part
	var t := minf((s.y - s.x) / 12.0, 1.15)
	var reperes := [
		[s.x - 0.8, "nuit"],
		[s.x + 0.2, "matin"],
		[s.x + 2.3 * t, "matin"],
		[s.x + 3.3 * t, "jour"],
		[s.y - 3.4 * t, "jour"],
		[s.y - 2.4 * t, "or"],
		[s.y - 0.35, "or"],
		[s.y + 0.25, "soir"],
		[s.y + 0.8, "soir"],
		[s.y + 1.7, "nuit"],
	]
	for i in reperes.size() - 1:
		if h >= reperes[i][0] and h < reperes[i + 1][0]:
			var k := inverse_lerp(reperes[i][0], reperes[i + 1][0], h)
			var de: String = reperes[i][1]
			var vers: String = reperes[i + 1][1]
			return {de = de, vers = vers, k = 0.0 if de == vers else snappedf(k, 1.0 / 64.0)}
	return {de = "nuit", vers = "nuit", k = 0.0}


## La lumière qu'on voit vraiment : celle de l'heure, sous le ciel qu'il fait. Celle que tu choisis
## toi-même est toujours sous un beau ciel.
static func vu() -> Dictionary:
	var m := moment()
	if not sous_le_ciel():
		return m
	var temps := Meteo.nombres()
	if temps != Vector4.ZERO:
		m.temps = temps
	var brume := Meteo.brume()
	if brume > 0.0:
		m.brume = brume
	return m


## Suit-on le vrai temps qu'il fait ?
static func sous_le_ciel() -> bool:
	return Meteo.forcee != "" or (choix == "" and forcee < 0.0)


## Le moment qui domine.
static func etat() -> String:
	var m := moment()
	return m.vers if m.k >= 0.5 else m.de


## Combien il fait nuit : 0 en plein jour, 1 en pleine nuit.
static func nuit() -> float:
	var n := {"soir": 0.55, "nuit": 1.0}
	var m := moment()
	return lerpf(n.get(m.de, 0.0), n.get(m.vers, 0.0), m.k)


## La nuit, ses siestes sont de vraies nuits.
static func sommeil() -> float:
	return 1.0 + 1.8 * nuit()


static func penche(envies: Dictionary) -> void:
	var h: Dictionary = HUMEURS.get(etat(), {})
	for e: String in h:
		if envies.has(e):
			envies[e] *= h[e]
	if not sous_le_ciel():
		return
	var ciel: String = Meteo.ici().genre
	if ciel in ["pluie", "neige", "orage"]:  # rien de tel que de regarder tomber la pluie, bien au sec
		for e: String in envies:
			envies[e] *= {fenetre = 2.4, soleil = 0.2, coussin = 1.4}.get(e, 1.0)
