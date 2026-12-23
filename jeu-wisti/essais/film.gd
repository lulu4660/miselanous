extends Node
## Filme Wisti image par image, la caméra tournant autour de lui.
## Arguments : dossier, images par seconde, première image, dernière image, puis état:secondes …


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var pas := int(30.0 / float(args[1]))
	var s: Node3D = load("res://salon.tscn").instantiate()
	RenderingServer.render_loop_enabled = false
	add_child(s)
	s.set_process(false)
	s.regle_qualite(int(OS.get_environment("QUALITE")) if OS.has_environment("QUALITE") else 3)
	s._bouton.visible = false
	s._menu.visible = false
	var chat: Chat = s.chat
	chat.automatique = false
	chat.position = Vector3.ZERO
	var ouverture: float = s.camera.fov
	var total := 0.0
	for plan in args.slice(4):
		total += float(plan.get_slice(":", 1))
	var n := 0
	var image := 0
	for plan in args.slice(4):
		chat.va(plan.get_slice(":", 0), 0.0 if n == 0 else 0.45)
		for i in int(float(plan.get_slice(":", 1)) * 30.0):
			var angle := 0.55 + TAU * float(n) / (total * 30.0)
			var vise := Vector3(0, 0.19, 0)
			# devant le fauteuil, la caméra s'approche en ouvrant son angle : Wisti garde sa taille
			var recul := 1.45 - 0.42 * exp(-pow((angle - 1.6) / 0.55, 2.0))
			s.camera.fov = 2.0 * rad_to_deg(atan(tan(deg_to_rad(ouverture * 0.5)) * 1.45 / recul))
			var place := vise + Vector3(sin(angle), 0.21, cos(angle)) * recul
			chat.position = Vector3.ZERO
			chat.rotation.y = 0.0
			chat.vivant.cible = Vector3(0.5, 0.35, 2.0)
			s.camera.look_at_from_position(place, vise)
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
