extends Node
## Filme le chat du jeu depuis l'angle exact de chaque photo, pour les superposer.
## Arguments : fichier JSON des caméras, dossier de sortie, noms des photos.


func _ready() -> void:
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.chat._attendu = false  # sans la scène des retrouvailles
	s.chat.place(Vector3.ZERO, 0.35)
	s.set_process(false)
	var args := OS.get_cmdline_user_args()
	var cameras: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var chat: Chat = s.chat
	if s.duo.deux():  # un seul à la fois devant l'appareil
		if OS.get_environment("QUI") == "bibou":
			s.duo.prend(s.duo.autre())
			chat = s.chat
		s.duo.autre().visible = false
		s.duo.autre().process_mode = PROCESS_MODE_DISABLED
		s.duo.process_mode = PROCESS_MODE_DISABLED
	chat.automatique = false
	PleinEcran.montre(s)
	for n in s.get_children():
		if n is VisualInstance3D and not n is Light3D:
			n.visible = false
		elif n is WorldEnvironment:
			n.environment.background_color = Color(0.0, 0.45, 0.75)
	chat.etat = "assis"
	chat.place(Vector3.ZERO, 0.0)
	chat.plumeau = Vector3.INF
	for nom in args.slice(2):
		var c: Dictionary = cameras[nom]
		RenderingServer.render_loop_enabled = false
		for i in 46:
			chat._cligne = 3.0
			chat._t_regard = 99.0
			chat._regard_libre = Vector3.INF
			chat.excitation = c.get("excitation", 0.0)
			chat.penombre = c.get("pupille", 0.30)
			chat.vivant.attention = 0.0
			if c.has("yeux"):  # -0.34 : écarquillés, 1 : fermés
				chat.vivant.paupieres = c.yeux
			chat.vivant._regard = Vector2.ZERO
			chat.vivant._vitesse = Vector2.ZERO
			chat.vivant.ecoute_forcee = true
			chat.vivant.ecoute = PackedFloat32Array([c.oreilles[0], c.oreilles[1]])  # il écoute
			chat.vivant.dressees = c.oreilles[2]
			chat.vivant.regard_force = Vector2(c.regard[0], c.regard[1])
			# échauffement en très basse définition, seule la dernière image est nette
			if i == (39 if nom == args[2] else 44):
				RenderingServer.render_loop_enabled = true
			get_viewport().scaling_3d_scale = 1.0 if i == 45 else 0.25
			var os := chat.squelette.find_bone("tete")
			var repos := chat.squelette.get_bone_global_rest(os).affine_inverse()
			var tete := chat.squelette.global_transform * chat.squelette.get_bone_global_pose(os)
			var b := Basis(_v(c.x), _v(c.y), _v(c.z))
			s.camera.global_transform = (
				(tete * repos).orthonormalized() * Transform3D(b, _v(c.position))
			)
			s.camera.set_frustum(c.taille, Vector2(c.decale[0], c.decale[1]), 0.05, 12.0)
			s.piece.eclaire(chat)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[1] + "/jeu_" + nom + ".png")
		print("photo ", nom)
	get_tree().quit()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
