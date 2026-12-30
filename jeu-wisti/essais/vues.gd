extends Node
## Wisti sous plusieurs angles à des instants donnés, sur fond uni.
## Arguments : dossier, plan « posture:instant … », instants.
## Réglages : VUES CADRE HAUT AVANT DUREE VITESSE VIRAGE GRAINE AGE QUI.

const VUES := {
	cote = Vector3(1, 0.10, 0),
	gauche = Vector3(-1, 0.10, 0),
	face = Vector3(0, 0.12, 1),
	dos = Vector3(0, 0.15, -1),
	trois = Vector3(0.8, 0.25, 0.7),
	quart = Vector3(0.45, 0.15, 0.9),
	arriere = Vector3(0.7, 0.3, -0.7),
	dessus = Vector3(0.01, 1, 0),
}


func _regle(quoi: String, sinon: float) -> float:
	return float(OS.get_environment(quoi)) if OS.has_environment(quoi) else sinon


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(_regle("GRAINE", 3)))
	Partie.efface()
	RenderingServer.render_loop_enabled = false
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.set_process(false)
	s.regle_qualite(int(_regle("QUALITE", 1)))
	PleinEcran.montre(s)
	if OS.get_environment("QUI") == "bibou":
		s.duo.prend(s.duo.autre())
	var chat: Chat = s.chat
	if s.duo.deux():  # un seul à la fois
		s.duo.autre().visible = false
		s.duo.autre().process_mode = PROCESS_MODE_DISABLED
		s.duo.process_mode = PROCESS_MODE_DISABLED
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
	var camera: Camera3D = s.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _regle("CADRE", 0.62)
	var plan := []
	for m in a[1].split(" ", false):
		var p := m.split(":")
		plan.append([p[0], int(float(p[1]) * 60.0)])
	var quand := []
	for m in a[2].split(" ", false):
		quand.append(int(float(m) * 60.0))
	if OS.has_environment("AGE"):  # en mois : un chaton
		Croissance.grandit(chat, _regle("AGE", 12.0))
	var debut: String = plan[0][0]
	chat.position = Vector3(-0.6, 0, 0.6)
	al.pose_net("debout" if debut == "marche" else debut, chat.position, PI / 2)
	chat.etat = "debout" if debut == "marche" else debut
	var vit := _regle("VITESSE", 0.62)
	var vire := _regle("VIRAGE", 0.0)
	var neuf := true
	for n in int(quand.max()) + 1:
		for p: Array in plan:
			if p[1] == n and n > 0 or (n == 1 and p[1] == 0 and p[0] == "marche"):
				match p[0]:
					"baille", "babines", "ebroue", "penche", "hume":
						al.gestes.fait(p[0], {baille = 2.2, babines = 0.75}.get(p[0], 1.0))
					"petrit", "reve", "sursaut", "sourit", "caquette":
						al.gestes.fait(p[0], _regle("GESTE", 8.0))
					"entend":  # OREILLES : le point qu'elles écoutent, vu de lui
						var o := OS.get_environment("OREILLES").split_floats(",")
						var ou := chat.to_global(Vector3(o[0], o[1], o[2]))
						chat.attention.guette(ou, 9.0)
						if o.size() > 3:  # sans tourner la tête
							chat.attention._retard = 99.0
					"halte":
						al.halte(3.0, true)
					"miaule":
						al.gestes.miaule(0.6)
					"stop":
						al.stoppe()
						vit = 0.0
						chat.va("debout", 0.7)
					"saute":  # VITESSE : jusqu'où, HAUTEUR : d'où il tombe
						al.saute(al.place + Vector3(_regle("LOIN", 0.6), 0, 0), PI / 2)
					"pousse":
						al.choc(Vector3(0, 0, _regle("FORCE", 0.8)))
					_:
						chat.va(p[0], _regle("DUREE", 0.7))
		if chat.etat == "marche" and vit > 0.0:
			var c := al.cap + vire * 0.6 if vire != 0.0 else PI / 2
			al.suit(PackedVector3Array([al.place + Vector3(sin(c), 0, cos(c)) * 1.0]), vit)
		await get_tree().process_frame
		if n not in quand:
			continue
		var b := Basis(Vector3.UP, al.cap)
		var noms := OS.get_environment("VUES").split(" ", false)
		for vue in noms if not noms.is_empty() else PackedStringArray(["cote"]):
			var libre := vue.split_floats(",")  # une vue à soi : « x,y,z »
			var cote: Vector3 = (
				b * (VUES[vue] if VUES.has(vue) else Vector3(libre[0], libre[1], libre[2]))
			)
			var vise := al.place + b * Vector3(0, _regle("HAUT", 0.17), _regle("AVANT", 0.03))
			var haut := b * Vector3.BACK if vue == "dessus" else Vector3.UP
			camera.look_at_from_position(vise + cote.normalized() * 0.8, vise, haut)
			fond.global_transform = Transform3D(camera.global_basis, vise - cote.normalized() * 0.6)
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			if neuf:
				neuf = false
				get_tree().paused = true
				for k in 4:
					await RenderingServer.frame_post_draw
				get_tree().paused = false
			RenderingServer.render_loop_enabled = false
			get_viewport().get_texture().get_image().save_png("%s/%05d_%s.png" % [a[0], n, vue])
	get_tree().quit()
