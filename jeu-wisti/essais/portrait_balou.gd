extends Node
## Photographie Balou sur deux fonds unis, pour son portrait dans les messages.
## godot --path . --resolution 1024x1024 res://essais/portrait_balou.tscn -- dossier


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Heure.choix = "jour"
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	for c: Chat in s.duo.chats:
		c.visible = false
		c.process_mode = PROCESS_MODE_DISABLED
	s.duo.process_mode = PROCESS_MODE_DISABLED
	s.set_process(false)
	PleinEcran.montre(s)
	var b := CorpsBalou.new()
	s.ui.vue.add_child(b)
	b.position = Vector3(0, 0, 0.1)
	b.replante()
	b.pose = "assis"
	b.vite_pose = 40.0
	b.souffle = 0.75
	b.oreilles = -0.1
	RenderingServer.render_loop_enabled = false
	var tete := Vector3.ZERO
	for k in 90:
		tete = b.visage()
		b.regarde = tete + Vector3(0.55, 0.0, 2.0)
		await get_tree().process_frame
	s.camera.fov = 30.0
	s.camera.look_at_from_position(tete + Vector3(0.42, 0.05, 0.86), tete + Vector3(0, 0.0, 0.03))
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
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], f[0]])
	get_tree().quit()
