class_name Releve
extends Node
## Va demander le temps qu'il fait vraiment à la maison, de temps en temps. Deux services publics
## et gratuits, sans compte : si le premier ne répond pas, on demande au second. On ne leur envoie
## que le nom du jeu et l'endroit de la maison, au kilomètre près.

signal su

const SOUVENT := 20.0 * 60.0  ## une fois toutes les vingt minutes (s)
const APRES_ECHEC := 4.0 * 60.0
const PATIENCE := 14.0
const UNE_HEURE := 3600.0
const NOM := "User-Agent: Calicats/1.0"
const OPEN_METEO := (
	"https://api.open-meteo.com/v1/forecast?latitude=%.2f&longitude=%.2f"
	+ "&current=temperature_2m,precipitation,snowfall,weather_code,cloud_cover,"
	+ "wind_speed_10m,wind_gusts_10m"
	+ "&hourly=temperature_2m,precipitation,snowfall,snow_depth,weather_code,cloud_cover,"
	+ "visibility,wind_speed_10m,wind_gusts_10m"
	+ "&past_days=2&forecast_days=3&timeformat=unixtime&timezone=GMT"
)
const MET_NORWAY := "https://api.met.no/weatherapi/locationforecast/2.0/complete?lat=%.2f&lon=%.2f"

var _demande := HTTPRequest.new()
var _t := 0.0
var _second := false
var _en_cours := false


func _init() -> void:
	name = "Releve"
	_demande.timeout = PATIENCE
	_demande.use_threads = true
	_demande.request_completed.connect(_repond)
	add_child(_demande)


## Seulement dans la vraie application : les essais ne dérangent personne.
static func permis() -> bool:
	return OS.has_feature("template") and not Meteo.lieu().is_empty()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		va()


## On revient dans le jeu après une absence : le ciel a pu changer.
func reveille() -> void:
	if absf(Time.get_unix_time_from_system() - Meteo.su_a()) > SOUVENT * 0.5:
		_t = 0.0


func va(second := false) -> void:
	_t = SOUVENT
	if _en_cours:
		return
	_second = second
	var l := Meteo.lieu()
	var ou := (MET_NORWAY if second else OPEN_METEO) % [l.lat, l.lon]
	_en_cours = _demande.request(ou, [NOM]) == OK
	if not _en_cours:
		_t = APRES_ECHEC


func _repond(resultat: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	_en_cours = false
	var r := {}
	if resultat == HTTPRequest.RESULT_SUCCESS and code == 200:
		var lu: Variant = JSON.parse_string(corps.get_string_from_utf8())
		if lu is Dictionary:
			var t := Time.get_unix_time_from_system()
			r = de_met_norway(lu, t) if _second else d_open_meteo(lu, t)
	if r.is_empty():
		if _second:
			_t = APRES_ECHEC
		else:
			va.call_deferred(true)
		return
	Meteo.apprend(r)
	su.emit()


# ---------------------------------------------------------------- lire les réponses


static func d_open_meteo(lu: Dictionary, quand: float) -> Dictionary:
	if not (lu.get("hourly") is Dictionary and lu.hourly.get("time") is Array):
		return {}
	var h: Dictionary = lu.hourly
	var heures := []
	for i: int in h.time.size():
		var v := func(quoi: String, defaut := 0.0) -> float:
			var l: Variant = h.get(quoi)
			return float(l[i]) if l is Array and i < l.size() and l[i] != null else defaut
		if h.get("temperature_2m", [null])[i] == null:
			continue
		var m := _heure(
			h.time[i],
			v.call("temperature_2m"),
			v.call("cloud_cover"),
			v.call("precipitation"),
			v.call("snowfall"),
			int(v.call("weather_code")),
			maxf(v.call("wind_speed_10m"), 0.6 * v.call("wind_gusts_10m")),
			v.call("visibility", 24000.0)
		)
		m.sol = smoothstep(0.0, 0.07, v.call("snow_depth"))
		heures.append(m)
	if heures.is_empty():
		return {}
	var r := {quand = quand, source = "Open-Meteo", heures = heures}
	var c: Variant = lu.get("current")
	if c is Dictionary and c.has_all(["time", "temperature_2m", "weather_code"]):
		var fois: float = UNE_HEURE / maxf(float(c.get("interval", 900.0)), 60.0)
		var loin := 24000.0
		for i: int in h.time.size():  # la mesure ne dit pas jusqu'où l'on voit
			if h.time[i] <= c.time and h.get("visibility") is Array and h.visibility[i] != null:
				loin = h.visibility[i]
		r.direct = _heure(
			c.time,
			c.temperature_2m,
			_ou(c, "cloud_cover"),
			_ou(c, "precipitation") * fois,
			_ou(c, "snowfall") * fois,
			int(c.weather_code),
			maxf(_ou(c, "wind_speed_10m"), 0.6 * _ou(c, "wind_gusts_10m")),
			loin
		)
	return r


static func de_met_norway(lu: Dictionary, quand: float) -> Dictionary:
	var l: Variant = lu.get("properties", {}).get("timeseries")
	if not l is Array:
		return {}
	var heures := []
	for e: Dictionary in l:
		var d: Dictionary = e.data.instant.details
		var suite: Dictionary = e.data.get("next_1_hours", {})
		if suite.is_empty():
			break
		var ciel: String = suite.summary.symbol_code
		var mm := _ou(suite.details, "precipitation_amount")
		var code := 0
		if "thunder" in ciel:
			code = 95
		elif "snow" in ciel or "sleet" in ciel:
			code = 73
		elif "fog" in ciel or _ou(d, "fog_area_fraction") > 60.0:
			code = 45
		elif "rain" in ciel:
			code = 61
		heures.append(
			_heure(
				Time.get_unix_time_from_datetime_string(String(e.time).trim_suffix("Z")),
				d.air_temperature,
				_ou(d, "cloud_area_fraction"),
				mm,
				mm if "snow" in ciel else (mm * 0.5 if "sleet" in ciel else 0.0),
				code,
				_ou(d, "wind_speed") * 3.6,
				24000.0
			)
		)
	if heures.is_empty():
		return {}
	return {quand = quand, source = "MET Norway", heures = heures}


static func _ou(d: Dictionary, quoi: String) -> float:
	var v: Variant = d.get(quoi)
	return float(v) if v != null else 0.0


## Une heure telle que le jeu la comprend : tout entre 0 et 1, sauf la température.
## nuages en %, eau en mm par heure, neige en cm par heure, vent en km/h, vue en mètres.
static func _heure(
	t: float,
	degres: float,
	nuages: float,
	eau: float,
	neige: float,
	code: int,
	vent: float,
	vue: float
) -> Dictionary:
	var flocons := neige > 0.0 or code in [71, 73, 75, 77, 85, 86]
	var gouttes := not flocons and (eau > 0.0 or code >= 51)
	var brume := smoothstep(4000.0, 300.0, vue) * 0.6
	if code in [45, 48]:
		brume = maxf(brume, lerpf(0.65, 1.0, smoothstep(1000.0, 150.0, vue)))
	return {
		t = t,
		degres = degres,
		nuages = smoothstep(30.0, 95.0, nuages),
		pluie = clampf(0.18 + 0.82 * sqrt(eau / 6.0), 0.0, 1.0) if gouttes else 0.0,
		neige = clampf(0.20 + 0.80 * sqrt(maxf(neige, eau) / 2.0), 0.0, 1.0) if flocons else 0.0,
		vent = clampf(vent / 55.0, 0.0, 1.0),
		brume = brume,
		orage = 1.0 if code >= 95 else 0.0
	}
