extends Node
## La visite de Balou en images : dossier, lieu (salon, jardin), temps, moment, puis les instants
## (en images de jeu, trente par seconde) à garder. Et un journal de ce qu'il fait.
## godot --path . --fixed-fps 30 res://essais/visite.tscn -- /tmp/v jardin soleil jour 40,55,60


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 5)
	Partie.efface()
	Meteo.forcee = a[2]
	Heure.choix = a[3]
	if a[3] == "nuit":
		Heure.forcee = 21.0
	if not OS.has_environment("HAUTE"):
		Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	if a[1] == "jardin":
		salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	salon.finesse.fige()
	salon.regle_qualite(int(OS.get_environment("FIN")) if OS.has_environment("FIN") else 0)
	for i in 40:
		await get_tree().process_frame
	var b: Balou = salon.maison.balou
	print("arrive : ", b.arrive())
	if OS.has_environment("HAUTE"):  # une fenêtre à appui
		for v: Dictionary in salon.piece.salle.vitres():
			if v.bas > 0.4 and v.m == 0:
				b._vitre = v
				print(v.u, " ", v.bas)
	var garde := Array(a[4].split(",")).map(func(t: String) -> int: return int(t))
	var avant := ""
	for i in int(garde.max()) + 1:  # on ne dessine que ce qu'on garde
		var utile := garde.any(func(g: int) -> bool: return g - i in [0, 1, 2])
		salon.ui.vue.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if utile else SubViewport.UPDATE_DISABLED
		)
		await get_tree().process_frame
		if OS.has_environment("TOUCHE") and i == int(OS.get_environment("TOUCHE")):
			print("touché : ", b.touche(salon.camera.unproject_position(b.corps.visage())))
		if b.corps == null:
			if avant != "":
				print("%5.1f parti" % (i / 30.0))
				avant = ""
		else:
			var e: String = b._etapes[0].get_method() if b._etapes else "-"
			if e != avant:
				avant = e
				var eux: Array = salon.duo.chats.map(
					func(c: Chat) -> String: return "%s %s %s" % [c.qui, c.etat, c.visible]
				)
				print("%5.1f %-22s %s %s" % [i / 30.0, e, b.corps.position.snappedf(0.01), eux])
		if i in garde and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [a[0], i])
	get_tree().quit()
