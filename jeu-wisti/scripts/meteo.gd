class_name Meteo
## Le temps qu'il fait chez eux. Il se calcule à partir de la date, sans rien demander à personne :
## le jeu, leur journal et les nouvelles qu'ils envoient parlent donc toujours du même ciel.

const NOMS := {
	soleil = "Il fait beau", nuages = "Le ciel est couvert", pluie = "Il pleut", neige = "Il neige"
}
const JOUR := 86400.0

static var forcee := ""  ## « soleil », « nuages », « pluie », « neige » : pour les essais

static var _vu := {}
static var _quand := -1.0
static var _pour := ""


## {genre, nuages, pluie, neige, vent, degres} à cet instant (secondes depuis 1970).
static func a(quand: float) -> Dictionary:
	if forcee != "":
		return _force(forcee)
	var h := quand / 3600.0 + float(Time.get_time_zone_from_system().bias) / 60.0
	var d := Time.get_date_dict_from_unix_time(int(quand))
	var saison := cos(TAU * ((d.month - 1) * 30.4 + d.day - 20.0) / 365.0)  # 1 : le cœur de l'hiver
	var mouille := 0.52 * _onde(h / 9.0, 3) + 0.33 * _onde(h / 31.0, 17) + 0.15 * _onde(h / 3.0, 29)
	mouille += 0.035 * saison
	var tiede := 11.5 - 9.0 * saison - 3.0 * cos(TAU * (h - 3.0) / 24.0)
	tiede += 9.0 * (_onde(h / 53.0, 41) - 0.5)
	var tombe := smoothstep(0.60, 0.72, mouille)
	var neige := tombe * (1.0 - smoothstep(1.0, 3.0, tiede))
	return _dit(
		smoothstep(0.42, 0.60, mouille),
		tombe - neige,
		neige,
		clampf(0.15 + 0.85 * _onde(h / 7.0, 53), 0.0, 1.0),
		tiede
	)


static func ici() -> Dictionary:
	var t := Time.get_unix_time_from_system()
	if absf(t - _quand) > 20.0 or _pour != forcee:
		_quand = t
		_pour = forcee
		_vu = a(t)
		_vu.au_sol = _au_sol(t)
	return _vu


## Ce que lisent la lumière et les ombreurs : ciel couvert, pluie, neige qui tombe, neige par terre.
static func nombres() -> Vector4:
	var m := ici()
	var v := Vector4(m.nuages, m.pluie, m.neige, m.au_sol)
	return v.snappedf(0.125)


## La neige tombée ces dernières heures, moins celle qui a fondu.
static func _au_sol(t: float) -> float:
	if forcee != "":
		return 1.0 if forcee == "neige" else 0.0
	var reste := 0.0
	for h in range(30, -1, -1):
		var m := a(t - h * 3600.0)
		reste += m.neige * 0.30 - maxf(m.degres - 0.5, 0.0) * 0.05 - m.pluie * 0.35
		reste = clampf(reste, 0.0, 1.0)
	return reste


## Le petit dessin de ce temps-là.
static func image() -> String:
	var g: String = ici().genre
	if g == "soleil":
		return "vu_lune" if Heure.nuit() > 0.6 else "vu_soleil"
	return {nuages = "vu_nuage", pluie = "vu_goutte", neige = "vu_flocon"}[g]


static func _force(quoi: String) -> Dictionary:
	match quoi:
		"nuages":
			return _dit(1.0, 0.0, 0.0, 0.5, 13.0)
		"pluie":
			return _dit(1.0, 1.0, 0.0, 0.6, 11.0)
		"neige":
			return _dit(1.0, 0.0, 1.0, 0.3, -1.0)
	return _dit(0.0, 0.0, 0.0, 0.3, 19.0)


static func _dit(
	nuages: float, pluie: float, neige: float, vent: float, degres: float
) -> Dictionary:
	var genre := "soleil"
	if neige > 0.15 and neige >= pluie:
		genre = "neige"
	elif pluie > 0.15:
		genre = "pluie"
	elif nuages > 0.5:
		genre = "nuages"
	return {
		genre = genre, nuages = nuages, pluie = pluie, neige = neige, vent = vent, degres = degres
	}


## Une valeur entre 0 et 1 qui ondule, toujours la même au même endroit.
static func _onde(x: float, graine: int) -> float:
	var i := floori(x)
	var k := smoothstep(0.0, 1.0, x - i)
	return lerpf(_sort(i, graine), _sort(i + 1, graine), k)


static func _sort(i: int, graine: int) -> float:
	return float(hash(Vector2i(i, graine)) & 0xffff) / 65535.0
