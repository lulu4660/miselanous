extends Node
## Eux deux, les vrais, pour l'intro : douze images d'un pas de profil, puis assis, de face. Sur fond noir et
## sur fond gris : marcheurs.py en tire la découpe. Leurs couleurs viennent des photos : tout va dans prive/.
## godot --path . --resolution 720x540 res://atelier/ecrans/marcheurs.tscn -- wisti|bibou dossier

const HAUT := 0.74  ## ce que l'image montre, de haut en bas (m)
const RECUL := 3.4  ## de loin, avec une longue-vue : presque sans perspective

var _env: Environment
var _ou := ""


func _ready() -> void:
	seed(3)
	var a := OS.get_cmdline_user_args()
	_ou = a[1]
	Heure.choix = "jour"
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
	RenderingServer.render_loop_enabled = false
	for n in s.find_children("*", "WorldEnvironment", true, false):
		_env = n.environment
	for i in 90:  # la lumière de la pièce s'installe
		await get_tree().process_frame
	var oeil: Camera3D = s.camera
	oeil.fov = rad_to_deg(2.0 * atan(HAUT * 0.5 / RECUL))
	Duo.met(chat, "debout", Vector3.ZERO, 0.0)
	chat.automatique = true
	chat.place(Vector3(-1.25, 0, 0.45), PI * 0.5)
	chat._plan.append({fais = "va", vers = Vector3(1.45, 0, 0.45), allure = 0.72, queue = 0.8})
	var n := -1
	var avant := 0.0
	for i in 900:
		await get_tree().process_frame
		_sage(chat)
		var milieu := chat.position + Vector3(0.045, 0.250, 0)
		oeil.look_at_from_position(milieu + Vector3(0, 0.12, RECUL), milieu)
		chat._regard_libre = chat.position + Vector3(3, 0.28, 0)
		chat._t_regard = 9.0
		chat._t_flane = 9.0
		var p := chat.allure.phase
		if n < 0 and chat.position.x > -0.55 and avant > 0.8 and p < 0.2:
			n = 0
		avant = p
		if n < 0 or p < n / 12.0:
			continue
		await _prend(s, "pas_%02d" % n)
		print("PAS ", n, " x ", chat.position.x, " t ", i / 60.0)
		n += 1
		if n == 12:
			break
	chat.automatique = false
	chat._plan.clear()
	Duo.met(chat, "assis", Vector3(0, 0, 0.45), 0.0)
	for k in 60:
		_sage(chat)
		chat.vivant.regard_force = Vector2.ZERO
		await get_tree().process_frame
	oeil.look_at_from_position(Vector3(0, 0.36, 0.45 + RECUL), Vector3(0, 0.26, 0.45))
	await _prend(s, "assis")
	get_tree().quit()


func _sage(c: Chat) -> void:
	c._cligne = 3.0
	c._t_voix = 99.0


## La même image deux fois : le fond change, pas lui.
func _prend(s: Node3D, nom: String) -> void:
	get_tree().paused = true
	_env.glow_enabled = false
	_env.fog_enabled = false
	_env.background_mode = Environment.BG_COLOR
	for mi in s.piece.find_children("*", "VisualInstance3D", true, false):
		if not mi is Light3D:
			mi.visible = false
	RenderingServer.render_loop_enabled = true
	for f: Array in [["noir", Color.BLACK], ["gris", Color(0.5, 0.5, 0.5)]]:
		_env.background_color = f[1]
		for k in 2:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_ou, nom, f[0]])
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
