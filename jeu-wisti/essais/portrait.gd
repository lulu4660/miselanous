extends Node
## Photographie un chat du jeu sur deux fonds unis, pour son portrait (atelier/ecrans/portrait.py).
## godot --path . --resolution 1024x1024 res://essais/portrait.tscn -- wisti|bibou dossier


func _ready() -> void:
	seed(7)
	var a := OS.get_cmdline_user_args()
	Heure.choix = "or"
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	var chat: Chat = s.chat
	for c: Chat in s.duo.chats:
		c.automatique = false
		c._attendu = false
		if c.qui == a[0]:
			chat = c
		else:
			c.visible = false
			c.process_mode = PROCESS_MODE_DISABLED
	s.duo.process_mode = PROCESS_MODE_DISABLED
	s.set_process(false)
	PleinEcran.montre(s)
	Duo.met(chat, "assis", Vector3(0, 0, 0.1), 0.10)
	RenderingServer.render_loop_enabled = false
	for k in 60:
		chat._cligne = 3.0
		chat._t_voix = 99.0
		chat.vivant.regard_force = Vector2(0.0, 0.0)
		await get_tree().process_frame
	var tete := chat.visage() + Vector3(0, -0.02, 0)
	s.camera.fov = 30.0
	s.camera.look_at_from_position(tete + Vector3(0.0, 0.02, 0.60), tete)
	get_tree().paused = true
	var env: Environment = null
	for n in s.find_children("*", "WorldEnvironment", true, false):
		env = n.environment
	env.glow_enabled = false
	env.fog_enabled = false
	for mi in s.piece.find_children("*", "VisualInstance3D", true, false):
		if not mi is Light3D:
			mi.visible = false
	env.background_mode = Environment.BG_COLOR
	for f: Array in [["noir", Color.BLACK], ["gris", Color(0.5, 0.5, 0.5)]]:
		env.background_color = f[1]
		RenderingServer.render_loop_enabled = true
		for k in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[1], f[0]])
	get_tree().quit()
