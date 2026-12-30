extends Node
## Photographie les passages d'une posture à l'autre : sortie.png puis de>vers …

const QUAND := [4, 8, 12, 16]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	RenderingServer.render_loop_enabled = false
	add_child(s)
	s.chat._attendu = false  # sans la scène des retrouvailles
	s.chat.place(Vector3.ZERO, 0.35)
	s.set_process(false)
	s.regle_qualite(1)
	PleinEcran.montre(s)
	var chat: Chat = s.chat
	chat.automatique = false
	var rangs: Array[Image] = []
	for passage in args.slice(1):
		var p := passage.split(">")
		chat.etat = p[0]
		chat.place(Vector3.ZERO, 0.0)
		await _tourne(50, chat)
		chat.va(p[1], 0.7)
		if p[1] == "marche":
			chat.allure.suit(PackedVector3Array([Vector3(0, 0, 1.0)]), Chat.MARCHE)
		var n := 0
		for q: int in QUAND:
			await _tourne(q - n - 1, chat)
			n = q
			var vise := chat.position + Vector3(0, 0.18, 0)
			s.camera.look_at_from_position(vise + Vector3(-1.35, 0.25, 0.75), vise)
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			rangs.append(get_viewport().get_texture().get_image())
	var w := rangs[0].get_width()
	var h := rangs[0].get_height()
	var planche := Image.create(w * QUAND.size(), h * (args.size() - 1), false, Image.FORMAT_RGBA8)
	for i in rangs.size():
		rangs[i].convert(Image.FORMAT_RGBA8)
		planche.blit_rect(
			rangs[i], Rect2i(0, 0, w, h), Vector2i(i % QUAND.size() * w, i / QUAND.size() * h)
		)
	planche.save_png(args[0])
	get_tree().quit()


func _tourne(n: int, chat: Chat) -> void:
	for i in n:
		chat.vivant.cible = Vector3(-1.35, 0.4, 0.75)
		await get_tree().process_frame
