extends Node
## Les surprises cachées, sans image. Une partie à la fois : nouvel_an, sons.
## godot --headless --fixed-fps 30 --path . res://essais/test_surprises.tscn -- nouvel_an

var salon: Node3D
var les: Surprises
var _echecs := 0


func _verifie(quoi: String, oui: bool) -> void:
	print("  ok    " if oui else "  RATÉ  ", quoi)
	_echecs += 0 if oui else 1


func _ready() -> void:
	var quoi := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "nouvel_an"
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 7)
	Partie.efface()
	Meteo.forcee = "soleil"
	await call("_" + quoi)
	print("ECHECS ", _echecs)
	get_tree().quit(mini(_echecs, 1))


func _process(delta: float) -> void:
	Fetes.suis_le_jeu(delta)


func _ouvre(moment := "nuit") -> void:
	Heure.choix = moment
	if moment == "nuit":
		Heure.forcee = 21.0
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	les = salon.vie.surprises
	await _attends(0.5)


func _attends(s: float) -> void:
	for i in ceili(s * 30.0):
		await get_tree().process_frame


func _jusqu_a(s: float, fini: Callable) -> bool:
	for i in ceili(s * 30.0):
		if fini.call():
			return true
		await get_tree().process_frame
	return fini.call()


## Il est cette heure-là, ce jour-là (heure d'ici).
func _on_est(quand: String) -> void:
	var ici: float = Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0
	Fetes.decale = Time.get_unix_time_from_datetime_string(quand) - ici
	Fetes.actives = true


## Chaque bruit dont parle le jeu existe bien.
func _sons() -> void:
	var cherche := RegEx.create_from_string('Bruitages\\.joue\\(\\s*"([a-z_0-9]+)"\\s*[,)]')
	var vus := {}
	var dossiers := ["res://scripts"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for q in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(q))
		for f in DirAccess.get_files_at(d):
			if f.get_extension() == "gd":
				for r in cherche.search_all(FileAccess.get_file_as_string(d.path_join(f))):
					vus[r.get_string(1)] = f
	_verifie("on a trouvé des bruits (%d)" % vus.size(), vus.size() > 15)
	for nom: String in vus:
		var n: int = Bruitages.VERSIONS.get(nom, 0)
		for i in maxi(n, 1):
			var ou := "res://sons/v_%s%s.wav" % [nom, str(i) if n else ""]
			if not ResourceLoader.exists(ou):
				_verifie("%s (%s)" % [ou, vus[nom]], false)
	await get_tree().process_frame


func _nouvel_an() -> void:
	await _ouvre()
	var n := les.nouvel_an
	_on_est("2026-12-31T18:00:00")
	salon.partie.sait["appelle"] = true
	var dit: bool = await _jusqu_a(
		20.0, func() -> bool: return salon.partie.sait.has("nouvel_an_dit")
	)
	_verifie("le soir du 31, on t'en parle", dit)
	_verifie("mais rien ne commence", not n.en_cours)
	var l := Nouvelles.a_venir(salon.partie, true, Fetes.la())
	var h := Fetes.la() + Fetes.avant_minuit()
	var une := l.filter(func(q: Dictionary) -> bool: return absf(q.quand - h + 600.0) < 5.0)
	_verifie("une nouvelle, dix minutes avant minuit", une.size() == 1)
	# l'un des deux est dehors, et on garde toujours le plein jour chez soi : ça ne change rien
	Heure.choix = "jour"
	salon.partie.heure = "jour"
	var bibou: Chat = salon.maison.allees.l_autre()
	salon.maison.allees.dehors[bibou.qui] = true
	salon.maison.allees._disparait(bibou)
	_on_est("2026-12-31T23:59:12")
	_verifie("il rentre à temps", await _jusqu_a(24.0, func() -> bool: return bibou.visible))
	salon.ui.ouvre_affaires()  # une page est ouverte : elle se referme
	_on_est("2026-12-31T23:59:37")
	var parti: bool = await _jusqu_a(4.0, func() -> bool: return n.en_cours)
	_verifie("un peu avant minuit, tout se prépare", parti)
	if not parti:
		return
	_verifie("la page s'est refermée", salon.ui.a_la_maison())
	_verifie("les autres mots attendent", salon.ui.occupe() and not salon.ui.pris())
	await _jusqu_a(30.0, func() -> bool: return n._t > -9.0)
	_verifie("on a éteint", salon.piece.eteint)
	_verifie("on compte", n._decompte.get_child_count() > 0)
	await _jusqu_a(30.0, func() -> bool: return n._t > 0.1)
	_verifie("bonne année", int(salon.partie.sait.get("nouvel_an", 0)) == 2027)
	await _jusqu_a(30.0, func() -> bool: return n._t > 6.0)
	var v: Dictionary = salon.piece.salle.vitres()[0]
	for c: Chat in salon.duo.chats:
		var loin: Vector3 = (
			(c.position - salon.piece.salle.sur_le_mur(v.m, v.u, 0.0)) * Vector3(1, 0, 1)
		)
		_verifie("%s est assis devant la vitre" % c.qui, c.etat == "assis" and loin.length() < 1.6)
	_verifie("ils regardent le ciel", salon.chat._regard_libre.y > 0.8)
	_verifie("la pièce en prend la couleur", await _jusqu_a(8.0, _ca_luit))
	# une envie, un jeu à deux : il oublie qu'il regardait le ciel, puis il revient
	salon.chat.oublie()
	salon.chat._plan.append(Envies.pose("toilette", 0.6, 60.0))
	await _attends(0.4)
	_verifie(
		"il revient à sa place",
		await _jusqu_a(12.0, func() -> bool: return salon.chat.etat == "assis")
	)
	# on change de pièce, puis on revient : le ciel suit
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	await _attends(4.0)
	_verifie(
		"au jardin aussi", n.en_cours and n.feu.position.z < salon.piece.salle.bornes.position.y - 5
	)
	salon.maison._y_va(0)
	await _attends(3.0)
	_verifie("et de retour à la fenêtre", n.en_cours and salon.piece.eteint)
	var fini: bool = await _jusqu_a(100.0, func() -> bool: return not n.en_cours)
	_verifie("tout a été tiré", fini and n._fait == NouvelAn.PARTITION.size())
	_verifie("la lumière d'avant est revenue", Heure.choix == "jour")
	_verifie("on a rallumé", not salon.piece.eteint and not salon.ui.fete)
	_verifie("Luciano présente ses vœux", salon.ui._mots.ouvert())
	salon.ui._mots.passe_tout()
	await _attends(3.0)
	_verifie("une seule fois", not n.en_cours)
	# le lendemain soir, pour qui dormait
	salon.partie.sait.erase("nouvel_an")
	_on_est("2027-01-01T20:10:00")
	_verifie("le soir du 1er aussi", await _jusqu_a(5.0, func() -> bool: return n.en_cours))
	salon.ui.fete = true
	n._finit(false)
	salon.partie.sait.erase("nouvel_an")
	_on_est("2027-01-02T20:10:00")
	await _attends(3.0)
	_verifie("le 2, c'est fini", not n.en_cours)
	await _sans_fenetre(n)


func _ca_luit() -> bool:
	var v: Vector3 = salon.ui.cadre.material.get_shader_parameter("lueur")
	return v.length() > 0.1


## Une pièce sans une seule fenêtre : on regarde du jardin.
func _sans_fenetre(n: NouvelAn) -> void:
	salon.ui._mots.passe_tout()
	salon.partie.foyer.pieces[0].trous = []
	salon.maison._y_va(0)
	await _attends(0.5)
	if not salon.piece.salle.vitres().is_empty():
		print("  (il reste une vitre)")
	_on_est("2027-01-01T20:10:00")
	var ici: bool = await _jusqu_a(5.0, func() -> bool: return n.en_cours)
	var dehors: bool = salon.maison.allees.au_jardin()
	_verifie("sans fenêtre, on sort", ici and dehors == salon.piece.salle.vitres().is_empty())
	n._finit(false)
