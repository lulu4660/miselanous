extends Node
## Photos du jeu sans écran.
## Arguments : sortie,etat,temps,lacet,tangage,recul,hauteur[,cap,plaisir,excitation,os,jouet x:y:z]


func _ready() -> void:
	var s: Node3D = load("res://salon.tscn").instantiate()
	RenderingServer.render_loop_enabled = false
	add_child(s)
	s.set_process(false)
	var niveau := OS.get_environment("QUALITE")
	s.regle_qualite(int(niveau) if niveau != "" else 6)
	if OS.has_environment("PELAGE"):
		var q := OS.get_environment("PELAGE").split(":")
		s.chat.pelage(int(q[0]), int(q[1]))
	var plans := OS.get_cmdline_user_args()
	var chat: Chat = s.chat
	chat.automatique = false
	for ligne in plans:
		var a := ligne.split(",")
		chat.position = Vector3.ZERO
		chat.rotation.y = float(a[7]) if a.size() > 7 else 0.0
		chat.va(a[1], 0.0)
		chat.anim.seek(float(a[2]), true)
		chat.plaisir = float(a[8]) if a.size() > 8 else 0.0
		chat.excitation = float(a[9]) if a.size() > 9 else 0.0
		var vise := Vector3(0, float(a[6]), 0.02)
		if a.size() > 10:
			vise = chat._os(a[10]) + Vector3(0, float(a[6]), 0)
		var dir := Vector3(
			sin(float(a[3])) * cos(float(a[4])),
			sin(float(a[4])),
			cos(float(a[3])) * cos(float(a[4]))
		)
		s.camera.look_at_from_position(vise + dir * float(a[5]), vise)
		if OS.has_environment("FOCALE"):
			s.camera.fov = float(OS.get_environment("FOCALE"))
		s.met_au_point()
		s._bouton.visible = false
		s._menu.visible = false
		chat.vivant.cible = s.camera.global_position
		chat._cligne = 3.0
		chat._t_regard = 99.0
		chat._regard_libre = Vector3.INF
		if OS.has_environment("REGARD"):
			var v := OS.get_environment("REGARD").split_floats(":")
			chat._regard_libre = Vector3(v[0], v[1], v[2])
		chat.anim.speed_scale = 0.0
		chat.plumeau = Vector3.INF
		if a.size() > 11:
			var j := a[11].split_floats(":")
			chat.plumeau = Vector3(j[0], j[1], j[2])
			chat.vivant.cible = chat.plumeau
		# la tête et les yeux se posent sans rien dessiner, puis deux images réelles
		# (quatre pour la première : les matériaux se préparent au démarrage)
		RenderingServer.render_loop_enabled = false
		for i in 62:
			if i == (58 if ligne == plans[0] else 60):
				RenderingServer.render_loop_enabled = true
			get_viewport().scaling_3d_scale = 1.0 if i == 61 else 0.25
			chat._cligne = 3.0
			if a.size() > 8:
				chat.plaisir = float(a[8])
				chat._caresse = float(a[8])
			var t0 := Time.get_ticks_msec()
			await get_tree().process_frame
			if OS.has_environment("CHRONO") and Time.get_ticks_msec() - t0 > 300:
				print("image ", i, " ", Time.get_ticks_msec() - t0, " ms")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0])
		print("photo ", a[0])
	get_tree().quit()
