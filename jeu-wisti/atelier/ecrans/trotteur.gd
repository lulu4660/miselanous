extends SceneTree
## Wisti marche de profil, tout noir sur blanc : douze images d'un pas complet, pour le rideau.
## godot --path . --rendering-method mobile --fixed-fps 60 --script CE_FICHIER -- DOSSIER

const TAILLE := Vector2i(720, 540)


func _initialize() -> void:
	seed(3)
	await process_frame
	var vue := SubViewport.new()
	vue.size = TAILLE
	vue.msaa_3d = Viewport.MSAA_4X
	vue.own_world_3d = true
	vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vue)
	var ciel := WorldEnvironment.new()
	ciel.environment = Environment.new()
	ciel.environment.background_mode = Environment.BG_COLOR
	ciel.environment.background_color = Color.WHITE
	vue.add_child(ciel)
	var chat := Chat.new()
	vue.add_child(chat)
	chat._attendu = false
	chat.etat = "debout"
	chat.place(Vector3(-1.25, 0, 0.45), PI * 0.5)
	var noir := StandardMaterial3D.new()
	noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	noir.albedo_color = Color.BLACK
	for mi: MeshInstance3D in chat.squelette.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("Wisti") or mi.name.begins_with("Oeil"):
			mi.material_override = noir
		else:
			mi.visible = false
	var oeil := Camera3D.new()
	oeil.projection = Camera3D.PROJECTION_ORTHOGONAL
	oeil.size = 0.74
	vue.add_child(oeil)
	oeil.current = true
	chat.camera = oeil
	chat._plan.append({fais = "va", vers = Vector3(1.45, 0, 0.45), allure = 0.72, queue = 0.8})
	var n := -1
	var avant := 0.0
	for i in 900:
		await process_frame
		var milieu := chat.position + Vector3(0.045, 0.250, 0)
		oeil.look_at_from_position(milieu + Vector3(0, 0, 3), milieu)
		chat._regard_libre = chat.position + Vector3(3, 0.28, 0)
		chat._t_regard = 9.0
		chat._t_flane = 9.0
		var p := chat.allure.phase
		if n < 0 and chat.position.x > -0.55 and avant > 0.8 and p < 0.2:
			n = 0
		avant = p
		if n < 0 or n >= 12 or p < n / 12.0:
			continue
		vue.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		vue.get_texture().get_image().save_png("%s/%02d.png" % [OS.get_cmdline_user_args()[0], n])
		print(n, " phase ", p, " vitesse ", chat.allure.vitesse)
		n += 1
		if n == 12:
			break
	quit()
