extends Node
## Le vrai temps qu'il fait : on comprend les réponses des deux services, le jeu s'en souvient, et
## sans réseau il continue. Le ciel vivant : brouillard, vent, éclair.
## godot --headless --path . res://essais/test_ciel.tscn

const T0 := 1798700400.0  ## une heure pile

var _echecs := 0


func _verifie(quoi: String, oui: bool) -> void:
	print("  ok    " if oui else "  RATÉ  ", quoi)
	_echecs += 0 if oui else 1


func _ready() -> void:
	Meteo.oublie()
	_open_meteo()
	_met_norway()
	_memoire()
	_sans_reseau()
	_mauvaises_reponses()
	await _dans_le_jeu()
	print("ECHECS ", _echecs)
	get_tree().quit(mini(_echecs, 1))


## Une réponse telle que leur documentation la décrit : des listes, une case par heure.
static func _reponse(code: int, suite := {}) -> Dictionary:
	var h := {time = []}
	var defaut := {
		temperature_2m = 2.0,
		precipitation = 0.0,
		snowfall = 0.0,
		snow_depth = 0.0,
		weather_code = float(code),
		cloud_cover = 100.0,
		visibility = 24000.0,
		wind_speed_10m = 10.0,
		wind_gusts_10m = 20.0
	}
	for q: String in defaut:
		h[q] = []
	for i in 72:
		h.time.append(T0 + (i - 48) * 3600.0)
		for q: String in defaut:
			h[q].append(suite.get(q, defaut[q]))
	return {
		latitude = 46.0,
		hourly = h,
		current =
		{
			time = T0 + 900.0,
			interval = 900.0,
			temperature_2m = suite.get("temperature_2m", 2.0),
			precipitation = suite.get("precipitation", 0.0) / 4.0,
			snowfall = suite.get("snowfall", 0.0) / 4.0,
			weather_code = float(code),
			cloud_cover = 100.0,
			wind_speed_10m = 10.0,
			wind_gusts_10m = 20.0
		}
	}


func _open_meteo() -> void:
	print("## Open-Meteo")
	var cas := {
		"soleil": [0, {cloud_cover = 5.0}],
		"nuages": [3, {}],
		"brouillard": [45, {visibility = 120.0}],
		"pluie": [63, {precipitation = 3.0}],
		"neige": [73, {precipitation = 1.0, snowfall = 0.7, snow_depth = 0.12}],
		"orage": [95, {precipitation = 6.0}]
	}
	for genre: String in cas:
		var lu: Dictionary = JSON.parse_string(
			JSON.stringify(_reponse(cas[genre][0], cas[genre][1]))
		)
		var r := Releve.d_open_meteo(lu, T0 + 1000.0)
		_verifie(genre + " : 72 heures et une mesure", r.heures.size() == 72 and r.has("direct"))
		Meteo.oublie()
		Meteo.apprend(r)
		var m := Meteo.a(T0 + 1800.0)
		_verifie("%s : compris (%s)" % [genre, m.genre], m.genre == genre)
		var d := Meteo._depuis(r.direct)
		if genre != "soleil":
			_verifie("%s : la mesure dit pareil (%s)" % [genre, d.genre], d.genre == genre)
	var fine := Releve.d_open_meteo(_reponse(71, {snowfall = 0.1, precipitation = 0.1}), T0)
	var forte := Releve.d_open_meteo(_reponse(75, {snowfall = 3.0, precipitation = 3.0}), T0)
	_verifie(
		"la neige : légère %.2f, forte %.2f" % [fine.heures[0].neige, forte.heures[0].neige],
		fine.heures[0].neige < 0.45 and forte.heures[0].neige > 0.9
	)
	var trous := _reponse(3)
	trous.hourly.visibility[5] = null
	trous.hourly.temperature_2m[70] = null
	_verifie("un trou n'arrête rien", Releve.d_open_meteo(trous, T0).heures.size() == 71)


func _met_norway() -> void:
	print("## MET Norway")
	var lu: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://essais/ciel_metno.json")
	)
	var r := Releve.de_met_norway(lu, T0)
	var genres: Array = r.heures.map(func(h: Dictionary) -> String: return Meteo._depuis(h).genre)
	print("  ", genres)
	_verifie("huit heures, puis il s'arrête", r.heures.size() == 8)
	_verifie(
		"la neige, le brouillard, l'orage",
		genres[3] == "neige" and genres[4] == "brouillard" and genres[5] == "orage"
	)
	_verifie("l'heure est la bonne", r.heures[1].t - r.heures[0].t == 3600.0)


func _memoire() -> void:
	print("## la mémoire")
	Meteo.oublie()
	var r := Releve.d_open_meteo(_reponse(73, {snowfall = 1.0, precipitation = 1.0}), T0)
	Meteo.apprend(r)
	Meteo._lu = false
	Meteo._releve = {}
	_verifie("retrouvé après avoir quitté", Meteo.a(T0).genre == "neige" and Meteo.su_a() == T0)
	_verifie("c'est le vrai", Meteo.est_vrai(T0) and not Meteo.est_vrai(T0 + 40 * 3600.0))
	_verifie("tout est blanc", Meteo._au_sol(T0) > 0.9)
	# le lendemain : les heures d'hier restent
	var n := Releve.d_open_meteo(_reponse(0, {cloud_cover = 0.0}), T0 + 86400.0)
	for h: Dictionary in n.heures:
		h.t += 3 * 86400.0
	n.quand = T0 + 86400.0
	Meteo.apprend(n)
	_verifie("hier, il neigeait", Meteo.a(T0 - 3600.0).genre == "neige")


func _sans_reseau() -> void:
	print("## sans réseau")
	Meteo.oublie()
	var genres := {}
	for h in 24 * 365:
		var m := Meteo.a(T0 + h * 3600.0)
		genres[m.genre] = genres.get(m.genre, 0) + 1
	print("  une année imaginée : ", genres)
	_verifie("tous les temps y passent", genres.size() == 6)
	_verifie("le plus souvent, il fait beau ou gris", genres.soleil + genres.nuages > 5000)


func _mauvaises_reponses() -> void:
	print("## n'importe quoi en réponse")
	for lu: Dictionary in [{}, {error = true, reason = "x"}, {hourly = {}}, {hourly = {time = []}}]:
		_verifie("Open-Meteo %s" % lu, Releve.d_open_meteo(lu, T0).is_empty())
	for lu: Dictionary in [{}, {properties = {}}, {properties = {timeseries = []}}]:
		_verifie("MET Norway %s" % lu, Releve.de_met_norway(lu, T0).is_empty())
	_verifie("les essais ne dérangent personne", not Releve.permis())


func _dans_le_jeu() -> void:
	print("## dans le jeu")
	Partie.efface()
	Meteo.forcee = "brouillard"
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	for i in 30:
		await get_tree().process_frame
	_verifie("le ciel est là", s.ciel != null and s.ciel.releve == null)
	_verifie("le brouillard se voit", s.ciel._dit.x == 1.0)
	_verifie("la lumière le sait", Heure.vu().get("brume", 0.0) == 1.0)
	var clair := HeureDehors.new({de = "jour", vers = "jour", k = 0.0})
	var pris := HeureDehors.new({de = "jour", vers = "jour", k = 0.0, brume = 1.0})
	_verifie("au loin, tout se fond", pris.vaut("air").w > 0.95 and clair.vaut("air").w < 0.8)
	Meteo.forcee = "orage"
	s.ciel.eclair(1.0)
	var fort := 0.0
	for i in 60:
		await get_tree().process_frame
		fort = maxf(fort, s.ciel._dit.z)
	_verifie("l'éclair luit, puis s'éteint", fort > 0.8 and s.ciel._dit.z == 0.0)
	for quoi: String in Meteo.FORCES:
		Meteo.forcee = quoi
		var p := PageMeteo.new(s.ui)
		_verifie(
			"la page : %s, %s" % [quoi, Meteo.mots(Meteo.ici())], p.corps.get_child_count() > 6
		)
		p.free()
	Meteo.forcee = ""
	s.queue_free()
