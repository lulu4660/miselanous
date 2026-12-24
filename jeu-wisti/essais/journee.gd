extends Node
## Filme le vrai jeu, avec sa vraie caméra, pendant que Wisti suit un petit programme.
## Arguments : dossier, images par seconde, première image, dernière image, puis temps:action …
## Actions : vers/ENDROIT, sol/x/z, toi, folie, plumeau, range, vue/tour/hauteur, zoom/recul.
## À lancer avec --fixed-fps 60.

var _t_plumeau := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var pas := int(60.0 / float(args[1]))
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 7)
	DirAccess.remove_absolute("user://wisti.cfg")
	RenderingServer.render_loop_enabled = false
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.chat._attendu = false  # sans la scène des retrouvailles
	s.chat.place(Vector3.ZERO, 0.35)
	s.regle_qualite(int(OS.get_environment("QUALITE")) if OS.has_environment("QUALITE") else 3)
	s._bouton.visible = OS.has_environment("BOUTONS")
	s._menu.visible = false
	var chat: Chat = s.chat
	var programme := args.slice(4)
	for n in (int(args[3]) + 1) * pas:
		while not programme.is_empty() and n >= float(programme[0].get_slice(":", 0)) * 60.0:
			_fais(s, chat, programme[0].get_slice(":", 1).split("/"))
			programme.remove_at(0)
		if s.plumeau_actif:  # un doigt imaginaire promène le plumeau
			var t := n / 60.0 - _t_plumeau
			s._but_plumeau = Vector3(
				0.75 * sin(t * 0.8), 0.22 + 0.10 * sin(t * 2.1), 0.45 + 0.35 * cos(t * 0.55)
			)
		if n % pas != 0 or n / pas < int(args[2]):
			await get_tree().process_frame
			continue
		RenderingServer.render_loop_enabled = true
		# les matières finissent de se préparer pendant les premières images
		await RenderingServer.frame_post_draw
		if n / pas == int(args[2]):
			get_tree().paused = true
			for k in 4:
				await RenderingServer.frame_post_draw
			get_tree().paused = false
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [args[0], n / pas])
	get_tree().quit()


func _fais(s: Node3D, chat: Chat, a: PackedStringArray) -> void:
	match a[0]:
		"vers":
			chat.va_vers(a[1], float(a[2]) if a.size() > 2 else Chat.MARCHE)
		"sol":
			chat.appelle(Lieux.SOL, Vector3(float(a[1]), 0, float(a[2])))
		"toi":
			chat.va_vers("toi", Chat.MARCHE)
		"folie":
			chat.va_vers("folie", Chat.COURSE)
		"vue":
			s._lacet_voulu = float(a[1])
			s._tangage_voulu = float(a[2])
			s._t_vue = 0.0
		"pose":
			chat.oublie()
			chat._plan.append(Envies.pose(a[1], 0.6, 60.0))
		"chair":  # essai : force une forme de peau
			Allure._bases[a[1]][0][Corps.CHAIR + int(a[2])] = float(a[3])
		"cap":
			chat.place(chat.position, float(a[1]))
		"plumeau":
			_t_plumeau = Engine.get_process_frames() / 60.0
			s.sort_plumeau(true)
		"range":
			s.sort_plumeau(false)
		"menu":
			s._menu.visible = true
			s._menu._panneau.visible = true
		"zoom":
			s._recul_voulu = float(a[1])
