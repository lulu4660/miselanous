class_name Meteo
## Le temps qu'il fait chez eux : celui qu'il fait vraiment, là où est la maison (scripts/releve.gd
## va le demander). Sans réseau, ou plus loin que le relevé, il se calcule à partir de la date : le
## jeu, leur journal et les nouvelles qu'ils envoient parlent donc toujours du même ciel.

const FICHIER := "user://ciel.json"
const HEURE := 3600.0
const JOUR := 86400.0
const FRAIS := 5400.0  ## la dernière mesure compte encore pour « maintenant » (s)
const PLUIES: Array[String] = ["pluie", "orage"]  ## on s'y mouille
const NOMS := {
	nuages = "Le ciel est couvert", brouillard = "Il y a du brouillard", orage = "Il y a de l'orage"
}
const FORCES := {
	soleil = [0.0, 0.0, 0.0, 0.3, 19.0],
	nuages = [1.0, 0.0, 0.0, 0.5, 13.0],
	pluie = [1.0, 1.0, 0.0, 0.6, 11.0],
	neige = [1.0, 0.0, 1.0, 0.3, -1.0],
	brouillard = [1.0, 0.0, 0.0, 0.05, 3.0, 1.0],
	orage = [1.0, 1.0, 0.0, 0.9, 16.0, 0.0, 1.0],
	vent = [0.35, 0.0, 0.0, 1.0, 9.0],
	givre = [0.0, 0.0, 0.0, 0.1, -7.0],
	bruine = [1.0, 0.25, 0.0, 0.3, 7.0, 0.25],
	flocons = [0.9, 0.0, 0.3, 0.15, 0.0],
	tempete = [1.0, 0.0, 1.0, 1.0, -4.0, 0.45],
}

static var forcee := ""  ## une clé de FORCES, pour les essais

static var _releve := {}  ## ce qu'on nous a répondu : {quand, source, direct, heures: [{t, …}]}
static var _lu := false
static var _vu := {}
static var _quand := -1.0
static var _pour := ""


## {genre, nuages, pluie, neige, vent, degres, brume, orage} à cet instant (secondes depuis 1970).
static func a(quand: float) -> Dictionary:
	if forcee != "":
		return _dit.callv(FORCES[forcee])
	var vrai := _releve_a(quand)
	return vrai if not vrai.is_empty() else _calcule(quand)


static func ici() -> Dictionary:
	var t := Time.get_unix_time_from_system()
	if absf(t - _quand) > 20.0 or _pour != forcee:
		_quand = t
		_pour = forcee
		_vu = _direct(t)
		_vu.au_sol = _au_sol(t)
		_vu.flaques = _flaques(t)
	return _vu


## Ce que lisent la lumière et les ombreurs : ciel couvert, pluie, neige qui tombe, neige par terre.
static func nombres() -> Vector4:
	var m := ici()
	var v := Vector4(maxf(m.nuages, 0.95 * m.brume), m.pluie, m.neige, m.au_sol)
	return v.snappedf(0.125)


## L'épaisseur du brouillard ; quand il neige fort, on n'y voit pas loin non plus.
static func brume() -> float:
	var m := ici()
	return snappedf(maxf(m.brume, 0.45 * smoothstep(0.4, 1.0, m.neige)), 0.125)


## Ce que lisent les feuillages, la pluie et les vitres : brouillard, vent, éclair, givre.
static func air() -> Vector4:
	var m := ici()
	return Vector4(brume(), snappedf(m.vent, 0.125), 0.0, smoothstep(-0.5, -5.0, m.degres))


static func mouille() -> bool:
	return ici().genre in PLUIES


## Le petit dessin de ce temps-là.
static func image(m := {}, noir := Heure.nuit() > 0.6) -> String:
	var g: String = (ici() if m.is_empty() else m).genre
	if g == "soleil":
		return "vu_lune" if noir else "vu_soleil"
	return {
		nuages = "vu_nuage",
		pluie = "vu_goutte",
		neige = "vu_flocon",
		brouillard = "vu_brouillard",
		orage = "vu_orage"
	}[g]


## En toutes lettres.
static func mots(m: Dictionary, noir := false) -> String:
	if m.genre == "neige":
		return "Il neige fort" if m.neige > 0.7 else "Il neige"
	if m.genre == "pluie":
		return (
			"Il pleut à verse"
			if m.pluie > 0.75
			else ("Il pleut" if m.pluie > 0.35 else "Il bruine")
		)
	if m.genre != "soleil":
		return NOMS[m.genre]
	if m.vent > 0.7:
		return "Il y a beaucoup de vent"
	var beau := "La nuit est claire" if noir else "Il fait beau"
	return "Quelques nuages passent" if m.nuages > 0.2 else beau


# ---------------------------------------------------------------- le vrai temps


## Où est la maison : {nom, lat, lon}. Reste hors du dépôt, comme les photos.
static func lieu() -> Dictionary:
	var ou := "res://prive/lieu.json"
	if not FileAccess.file_exists(ou):
		return {}
	var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(ou))
	return l if l is Dictionary else {}


## Un nouveau relevé. Les heures passées qu'on avait déjà restent : leur journal en parle.
static func apprend(r: Dictionary) -> void:
	_charge()
	var heures: Array = r.heures
	if heures.is_empty():
		return
	var avant: Array = _releve.get("heures", []).filter(
		func(h: Dictionary) -> bool: return h.t < heures[0].t and h.t > r.quand - 3.0 * JOUR
	)
	r.heures = avant + heures
	_releve = r
	_quand = -1.0
	var f := FileAccess.open(FICHIER, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(r))


## Quand on l'a su pour la dernière fois (0 : jamais).
static func su_a() -> float:
	_charge()
	return _releve.get("quand", 0.0)


static func source() -> String:
	return _releve.get("source", "")


static func est_vrai(quand: float) -> bool:
	return forcee == "" and not _releve_a(quand).is_empty()


static func oublie() -> void:
	_releve = {}
	_lu = true
	_quand = -1.0


static func _charge() -> void:
	if _lu:
		return
	_lu = true
	if not FileAccess.file_exists(FICHIER):
		return
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
	if r is Dictionary and r.get("heures") is Array and r.get("quand") is float:
		_releve = r


static func _direct(t: float) -> Dictionary:
	if forcee == "":
		_charge()
		var d: Dictionary = _releve.get("direct", {})
		if not d.is_empty() and absf(t - d.t) < FRAIS:
			return _depuis(d)
	return a(t)


static func _releve_a(quand: float) -> Dictionary:
	_charge()
	var l: Array = _releve.get("heures", [])
	if l.is_empty() or quand < l[0].t or quand > l[-1].t:
		return {}
	var de := 0
	var fin := l.size() - 1
	while fin - de > 1:
		var m := (de + fin) >> 1
		if l[m].t <= quand:
			de = m
		else:
			fin = m
	if l[fin].t - l[de].t > 3.5 * HEURE:  # un trou : on n'en sait rien
		return {}
	var k := inverse_lerp(l[de].t, l[fin].t, quand)
	var r := {}
	for q: String in l[de]:
		r[q] = lerpf(l[de][q], l[fin][q], k)
	return _depuis(r)


static func _depuis(h: Dictionary) -> Dictionary:
	var r := _dit(h.nuages, h.pluie, h.neige, h.vent, h.degres, h.brume, h.orage)
	if h.has("sol"):
		r.sol = h.sol
	return r


# ---------------------------------------------------------------- le temps qu'on imagine


static func _calcule(quand: float) -> Dictionary:
	var h := quand / HEURE + float(Time.get_time_zone_from_system().bias) / 60.0
	var d := Time.get_date_dict_from_unix_time(int(quand))
	var saison := cos(TAU * ((d.month - 1) * 30.4 + d.day - 20.0) / 365.0)  # 1 : le cœur de l'hiver
	var humide := 0.52 * _onde(h / 9.0, 3) + 0.33 * _onde(h / 31.0, 17) + 0.15 * _onde(h / 3.0, 29)
	humide += 0.035 * saison
	var tiede := 11.5 - 9.0 * saison - 3.0 * cos(TAU * (h - 3.0) / 24.0)
	tiede += 9.0 * (_onde(h / 53.0, 41) - 0.5)
	var tombe := smoothstep(0.60, 0.72, humide)
	var neige := tombe * (1.0 - smoothstep(1.0, 3.0, tiede))
	var vent := clampf(0.15 + 0.85 * _onde(h / 7.0, 53), 0.0, 1.0)
	# le brouillard : les matins calmes et frais ; l'orage : les grosses averses des soirs d'été
	var matin := smoothstep(5.5, 0.0, absf(fposmod(h, 24.0) - 7.0))
	var voile := matin * smoothstep(0.55, 0.75, _onde(h / 26.0, 71)) * (1.0 - tombe)
	voile *= smoothstep(-0.7, 0.2, saison) * smoothstep(0.6, 0.35, vent)
	var gronde := smoothstep(0.75, 0.95, tombe) * smoothstep(-0.35, -0.7, saison)
	return _dit(smoothstep(0.42, 0.60, humide), tombe - neige, neige, vent, tiede, voile, gronde)


## La neige tombée ces dernières heures, moins celle qui a fondu ; ou ce qu'on en a mesuré.
## L'eau qui reste dans les creux : elle monte sous la pluie et sèche en quelques heures.
static func flaques() -> float:
	return ici().flaques


static func _flaques(t: float) -> float:
	if forcee != "":
		return float(FORCES[forcee][1]) * (0.0 if forcee in ["neige", "tempete"] else 1.0)
	var reste := 0.0
	for h in range(14, -1, -1):
		var m := a(t - h * HEURE)
		var seche: float = 0.05 + 0.10 * (1.0 - m.nuages) + 0.06 * m.vent
		reste = clampf(reste + m.pluie * 0.45 - seche, 0.0, 1.0)
		if m.degres < -2.0:  # tout est gelé : plus une flaque
			reste = 0.0
	return reste


static func _au_sol(t: float) -> float:
	if forcee != "":
		return 1.0 if forcee in ["neige", "tempete"] else (0.4 if forcee == "flocons" else 0.0)
	var reste := 0.0
	for h in range(30, -1, -1):
		var m := a(t - h * HEURE)
		reste += m.neige * 0.30 - maxf(m.degres - 0.5, 0.0) * 0.05 - m.pluie * 0.35
		reste = clampf(reste, 0.0, 1.0)
	return maxf(reste, a(t).get("sol", 0.0))


static func _dit(
	nuages: float,
	pluie: float,
	neige: float,
	vent: float,
	degres: float,
	voile := 0.0,
	gronde := 0.0
) -> Dictionary:
	var genre := "soleil"
	if gronde > 0.5:
		genre = "orage"
	elif neige > 0.15 and neige >= pluie:
		genre = "neige"
	elif pluie > 0.15:
		genre = "pluie"
	elif voile > 0.4:
		genre = "brouillard"
	elif nuages > 0.5:
		genre = "nuages"
	return {
		genre = genre,
		nuages = nuages,
		pluie = pluie,
		neige = neige,
		vent = vent,
		degres = degres,
		brume = voile,
		orage = gronde
	}


## Une valeur entre 0 et 1 qui ondule, toujours la même au même endroit.
static func _onde(x: float, graine: int) -> float:
	var i := floori(x)
	var k := smoothstep(0.0, 1.0, x - i)
	return lerpf(_sort(i, graine), _sort(i + 1, graine), k)


static func _sort(i: int, graine: int) -> float:
	return float(hash(Vector2i(i, graine)) & 0xffff) / 65535.0
