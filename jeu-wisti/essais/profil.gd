extends Node
## Wisti sur un tapis roulant, de profil ou de face, sur fond uni : pour comparer ses pattes
## à celles d'un vrai chat, image par image. Arguments : dossier, images par seconde, première,
## dernière, vue (cote, face, dos, trois, dessus), vitesse en m/s, virage.
## Réglages : CADRE, HAUT, AVANT, DEBUT.

const VUES := {
	cote = Vector3(1, 0.06, 0),
	face = Vector3(0, 0.12, 1),
	dos = Vector3(0, 0.15, -1),
	trois = Vector3(0.8, 0.25, 0.7),
	dessus = Vector3(0.01, 1, 0),
}


func _regle(quoi: String, sinon: float) -> float:
	return float(OS.get_environment(quoi)) if OS.has_environment(quoi) else sinon


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(3)
	DirAccess.remove_absolute("user://wisti.cfg")
	RenderingServer.render_loop_enabled = false
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.chat._attendu = false  # sans la scène des retrouvailles
	s.chat.place(Vector3.ZERO, 0.35)
	s.set_process(false)
	s.regle_qualite(int(_regle("QUALITE", 1)))
	s._bouton.visible = false
	s._menu.visible = false
	var chat: Chat = s.chat
	var al := chat.allure
	chat.automatique = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 0.64, 0.66)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fond := MeshInstance3D.new()
	fond.mesh = QuadMesh.new()
	fond.mesh.size = Vector2(6, 4)
	fond.material_override = mat
	fond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fond)
	var vue := a[4]
	var vit := float(a[5])
	var vire := float(a[6]) if a.size() > 6 else 0.0
	chat.position = Vector3(-1.3, 0, 0.6)
	al.pose_net("debout", Vector3(-1.3, 0, 0.6), PI / 2)
	chat.etat = "debout"
	var pas := int(60.0 / float(a[1]))
	var camera: Camera3D = s.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _regle("CADRE", 0.62)
	var debut := _regle("DEBUT", 0.0)
	for n in (int(a[3]) + 1) * pas:
		if n >= debut * 60.0 and chat.etat != "marche":
			chat.va("marche", 0.4)
		if vit > 0.0 and chat.etat == "marche":
			if vire != 0.0:
				var c := al.cap + vire * 0.6
				al.suit(PackedVector3Array([al.place + Vector3(sin(c), 0, cos(c)) * 0.8]), vit)
			else:
				al.suit(PackedVector3Array([Vector3(al.place.x + 1.0, 0, 0.6)]), vit)
			if al.place.x > 0.9 and vire == 0.0:  # tapis roulant
				var d := Vector3(-1.6, 0, 0)
				al.place += d
				for i in 4:
					al._sol[i] += d
					al._de[i] += d
					if al._vers[i].is_finite():
						al._vers[i] += d
				al._souple._avant += d
				chat.position += d
		await get_tree().process_frame
		if n % pas != 0 or n / pas < int(a[2]):
			continue
		var b := Basis(Vector3.UP, al.cap if vire != 0.0 else PI / 2)
		var cote: Vector3 = b * VUES[vue]
		var vise := al.place + b * Vector3(0, _regle("HAUT", 0.17), _regle("AVANT", 0.03))
		camera.look_at_from_position(
			vise + cote.normalized() * (0.55 if vue == "cote" else 0.9), vise
		)
		fond.global_transform = Transform3D(camera.global_basis, vise - cote.normalized() * 0.6)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		if n / pas == int(a[2]):
			get_tree().paused = true
			for k in 4:
				await RenderingServer.frame_post_draw
			get_tree().paused = false
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [a[0], n / pas])
	get_tree().quit()
