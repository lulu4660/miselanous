extends Node3D
## Les petites bêtes du jardin, côte à côte, dans plusieurs attitudes : une image, en quelques
## secondes. godot --path . --resolution 1500x700 res://essais/betes.tscn -- /tmp/betes.png


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("plein_air", 1.0)
	RenderingServer.global_shader_parameter_set("dehors", 1.0)
	var soleil := DirectionalLight3D.new()
	add_child(soleil)
	soleil.look_at_from_position(Vector3(-0.6, 1.0, 0.9), Vector3.ZERO)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("86a860")
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	for i in 5:
		var n := PetitesBetes.ecureuil(self)
		n.position = Vector3(-0.62 + 0.31 * i, 0.20, 0)
		n.rotation.y = [1.57, 0.6, 1.57, 1.57, 2.6][i]
		PetitesBetes.bouge_ecureuil(
			n, [0.0, 0.0, 0.2, 0.7, 0.0][i], [1.0, 1.0, 0.0, 0.0, 1.0][i], 0.0
		)
		var h := PetitesBetes.herisson(self)
		h.position = Vector3(-0.62 + 0.31 * i, -0.09, 0)
		h.rotation.y = [1.57, 0.4, 1.57, 2.4, 0.9][i]
		PetitesBetes.marche_herisson(h, [0.0, 1.0, 2.5, 4.0, 0.0][i], [0.0, 0.0, 0.0, 0.0, 1.0][i])
	for i in 4:
		var o := Bestioles.oiseau(self)
		o.position = Vector3(-0.3 + 0.2 * i, 0.02, 0.35)
		o.rotation.y = [1.57, 0.4, 2.6, -0.8][i]
		Bestioles.ailes(o, 0.02, [1.0, 1.0, 1.0, 0.0][i])
	var oeil := Camera3D.new()
	oeil.fov = 24.0
	add_child(oeil)
	oeil.look_at_from_position(Vector3(0, 0.55, 1.7), Vector3(0, 0.12, 0))
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
