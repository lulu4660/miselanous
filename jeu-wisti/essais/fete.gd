extends Node
## Une surprise en images : dossier, laquelle, lieu (salon, jardin), temps, moment, puis les
## instants (en images de jeu, trente par seconde) à garder.
## godot --path . --fixed-fps 30 res://essais/fete.tscn -- /tmp/v nouvel_an salon soleil nuit 40,55


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Fetes.actives = true
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 5)
	Partie.efface()
	Meteo.forcee = a[3]
	Heure.choix = a[4]
	if a[4] == "nuit":
		Heure.forcee = 21.0
	if not OS.has_environment("HAUTE"):
		Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	if a[2] == "jardin":
		salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	salon.finesse.fige()
	salon.regle_qualite(0)
	for i in 40:
		await get_tree().process_frame
	call(a[1], salon)
	var garde := Array(a[5].split(",")).map(func(t: String) -> int: return int(t))
	for i in int(garde.max()) + 1:  # on ne dessine que ce qu'on garde
		var utile := garde.any(func(g: int) -> bool: return g - i in [0, 1, 2])
		salon.ui.vue.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if utile else SubViewport.UPDATE_DISABLED
		)
		await get_tree().process_frame
		if i in garde and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [a[0], i])
			var eux: Array = salon.duo.chats.map(
				func(c: Chat) -> String:
					return "%s %s %s" % [c.qui, c.etat, c.position.snappedf(.1)]
			)
			print("%6.1f %s" % [i / 30.0, eux])
	get_tree().quit()


## Le 31 décembre, vingt secondes avant minuit ; ou au milieu du feu d'artifice (T0, en secondes).
func nouvel_an(salon: Node3D) -> void:
	var t0 := float(OS.get_environment("T0")) if OS.has_environment("T0") else -20.0
	if t0 > 0.0:
		var n: NouvelAn = salon.vie.surprises.nouvel_an
		n._an = 2027
		n._commence(t0)
		n._fait = NouvelAn.PARTITION.filter(func(p: Array) -> bool: return p[0] < t0).size()
		return
	var minuit := Time.get_unix_time_from_datetime_string("2027-01-01T00:00:00")
	var ici: float = Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0
	Fetes.decale = minuit + t0 - ici


func _process(delta: float) -> void:
	Fetes.suis_le_jeu(delta)
