extends Node
## Filme Wisti image par image, la caméra tournant autour de lui.
## Arguments : dossier, images par seconde, première image, dernière image, puis état:secondes …
## À lancer avec --fixed-fps 60.
## PORTRAIT=1 : plan serré sur son visage (calme, puis joueur, puis câlin).


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var pas := int(60.0 / float(args[1]))
	var portrait := OS.has_environment("PORTRAIT")
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	seed(7)
	RenderingServer.render_loop_enabled = false
	add_child(s)
	s.chat._attendu = false  # sans la scène des retrouvailles
	s.chat.place(Vector3.ZERO, 0.35)
	s.set_process(false)
	s.regle_qualite(int(OS.get_environment("QUALITE")) if OS.has_environment("QUALITE") else 3)
	PleinEcran.montre(s)
	var chat: Chat = s.chat
	chat.automatique = false
	chat.place(Vector3.ZERO, 0.0)
	var ouverture: float = s.camera.fov
	var total := 0.0
	for plan in args.slice(4):
		total += float(plan.get_slice(":", 1))
	var n := 0
	var image := 0
	for plan in args.slice(4):
		var nom: String = plan.get_slice(":", 0)
		if nom == "marche":
			chat.allure.suit(PackedVector3Array([chat.position + Vector3(0, 0, 9.0)]), Chat.MARCHE)
		else:
			chat.allure.stoppe()
		chat.va(nom, 0.0 if n == 0 else 0.6)
		for i in int(float(plan.get_slice(":", 1)) * 60.0):
			# un aller-retour devant lui : son visage reste presque toujours visible
			var angle := 0.30 - 1.25 * cos(TAU * float(n) / (total * 60.0))
			var vise := Vector3(0, 0.19, 0)
			# devant le fauteuil, la caméra s'approche en ouvrant son angle : Wisti garde sa taille
			var recul := 1.75 - 0.72 * exp(-pow((angle - 1.6) / 0.55, 2.0))
			s.camera.fov = 2.0 * rad_to_deg(atan(tan(deg_to_rad(ouverture * 0.5)) * 1.75 / recul))
			vise += chat.position
			var place := vise + Vector3(sin(angle), 0.21, cos(angle)) * recul
			chat.vivant.cible = Vector3(0.5, 0.35, 2.0)
			if portrait:
				var u := float(n) / (total * 60.0)
				vise = chat.visage() + Vector3(0, -0.012, 0)
				angle = 0.30 + 0.75 * sin(TAU * u)
				place = vise + Vector3(sin(angle), 0.10, cos(angle)) * 1.45
				s.camera.fov = 11.5
				chat.vivant.cible = place
				chat.excitation = smoothstep(0.30, 0.38, u) * (1.0 - smoothstep(0.58, 0.66, u))
				chat.plaisir = smoothstep(0.70, 0.80, u)
			s.camera.look_at_from_position(place, vise)
			if portrait:
				s.piece.eclaire(s.chat)
			n += 1
			if n % pas != 0:
				await get_tree().process_frame
				continue
			if image >= int(args[2]) and image <= int(args[3]):
				RenderingServer.render_loop_enabled = true
				# les matières finissent de se préparer pendant les premières images
				for k in 5 if image == int(args[2]) else 1:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [args[0], image])
			else:
				await get_tree().process_frame
			image += 1
	get_tree().quit()
