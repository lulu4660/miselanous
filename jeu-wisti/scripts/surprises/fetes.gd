class_name Fetes
## Les jours pas comme les autres : le Nouvel An, les soirs de pleine lune.

const LUNAISON := 29.530588853
const PLEINE := 6.2  ## la lune avance de 12° par jour : une seule nuit passe aussi près (degrés)

## Essais : le jour qu'il est ne change rien.
static var actives := not OS.has_feature("editor") or OS.has_environment("FETES")
static var _vu := 0
static var decale := 0.0  ## essais : de combien on avance l'horloge (s)


static func la() -> float:
	return Time.get_unix_time_from_system() + decale


## Le jour et l'heure d'ici : {year, month, day, hour, minute, second}.
static func date() -> Dictionary:
	if decale == 0.0:
		return Time.get_datetime_dict_from_system()
	var ici: float = la() + Time.get_time_zone_from_system().bias * 60.0
	return Time.get_datetime_dict_from_unix_time(int(ici))


## Le jour, en un mot : 2027-01-01.
static func jour(d := date()) -> String:
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


## Combien il reste avant la nouvelle année (s) ; négatif : on n'est pas le 31 décembre.
static func avant_minuit(d := date()) -> float:
	if d.month != 12 or d.day != 31:
		return -1.0
	return 86400.0 - (d.hour * 3600.0 + d.minute * 60.0 + d.second + fposmod(la(), 1.0))


## De combien la lune est loin d'être pleine, à cet instant (degrés). Les grands termes de la
## théorie de Meeus suffisent : l'erreur reste bien plus petite qu'une nuit.
static func lune(t := la()) -> float:
	var s := (t / 86400.0 + 2440587.5 - 2451545.0) / 36525.0
	var d := deg_to_rad(297.8501921 + 445267.1114034 * s)
	var m := deg_to_rad(357.5291092 + 35999.0502909 * s)
	var n := deg_to_rad(134.9633964 + 477198.8675055 * s)
	var e := rad_to_deg(d) + 6.289 * sin(n) - 2.100 * sin(m) + 1.274 * sin(2.0 * d - n)
	e += 0.658 * sin(2.0 * d) + 0.214 * sin(2.0 * n) + 0.110 * sin(d)
	return absf(wrapf(e - 180.0, -180.0, 180.0))


## Est-ce la nuit de la pleine lune ? On la juge à minuit, la même toute la nuit.
static func pleine_lune(t := la()) -> bool:
	var h: float = fposmod(t / 3600.0 + Time.get_time_zone_from_system().bias / 60.0, 24.0)
	var minuit: float = t + (24.0 - h if h >= 12.0 else -h) * 3600.0
	return lune(minuit) < PLEINE


## Essais : le temps du calendrier passe aussi vite que celui du jeu.
static func suis_le_jeu(delta: float) -> void:
	var t := Time.get_ticks_usec()
	if _vu > 0:
		decale += delta - (t - _vu) / 1e6
	_vu = t
