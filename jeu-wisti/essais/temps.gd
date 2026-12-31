extends Node
## Le temps qu'il fait, en images : fichier, lieu (salon, jardin), temps (soleil, nuages,
## pluie, neige), moment (matin, jour, or, soir, nuit), et ce qui passe (herisson, ecureuil).
## godot --path . --fixed-fps 30 --resolution 540x1205 res://essais/temps.tscn -- /tmp/a.png jardin pluie jour


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(5)
	Partie.efface()
	Meteo.forcee = a[2]
	Heure.choix = a[3]
	if a[1] != "jardin":
		Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe()
	if a[1] == "jardin":
		var f: Foyer = salon.partie.foyer
		var plan := OS.get_environment("PLAN")
		if plan:  # un jardin déjà aménagé
			f.pieces[f.rang(Foyer.JARDIN)] = JSON.parse_string(FileAccess.get_file_as_string(plan))
		salon.maison._y_va(f.rang(Foyer.JARDIN))
	for c: Chat in salon.duo.chats:
		c.oublie()
	salon.finesse.fige()
	salon.regle_qualite(0)
	var v: Visiteurs = salon.piece.salle.jardin.passants.visiteurs if a[1] == "jardin" else null
	if a.size() > 4 and v:  # tout près de nous, pour bien le voir
		v.vient(a[4])
		for c: Chat in salon.duo.chats:
			c.visible = false
		var ou: Vector3 = (Lieux.centre() + Vector3(0, 0, 0.9)) * Vector3(1, 0, 1)
		v._chemin = PackedVector2Array([Vector2(ou.x - 0.3, ou.z), Vector2(ou.x + 2.0, ou.z)])
		v._grimpe = 0.0
		v._place(v._chemin[0], Vector2(1, 0.3), 1.0)
		v._pause = float(a[5]) if a.size() > 5 else 0.0
		var oeil := Camera3D.new()
		oeil.fov = 22.0
		salon.ui.vue.add_child(oeil)
		oeil.look_at_from_position(ou + Vector3(0.1, 0.35, 1.3), ou + Vector3(-0.15, 0.07, 0))
		oeil.current = true
	if OS.has_environment("OEIL"):  # x,y,z d'où l'on regarde, puis vers où
		var n := Array(OS.get_environment("OEIL").split(",")).map(func(t: String) -> float: return float(t))
		var loupe := Camera3D.new()
		loupe.fov = 40.0
		salon.ui.vue.add_child(loupe)
		loupe.look_at_from_position(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]))
		loupe.current = true
	for i in 45:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()
