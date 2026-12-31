extends Node
## Wisti joue tout seul avec un jouet, pendant qu'un doigt imaginaire le lance ou l'agite.
## Arguments : dossier, jouet, durée, puis les moments à photographier « tape:0.2,0.3 roule:2 ».
## Sans moment : seulement le récit. Réglages : GRAINE VUES CADRE HAUT (hauteur du doigt) RECIT,
## IDEE (ce qu'il fait du jouet dès qu'il le tient).

const VUES := {
	cote = Vector3(1, 0.12, 0.05),
	gauche = Vector3(-1, 0.12, 0.05),
	face = Vector3(0, 0.2, 1),
	trois = Vector3(0.8, 0.3, 0.7),
	quart = Vector3(0.45, 0.22, 0.9),
	dessus = Vector3(0.3, 1.4, 0.3),
}

var s: Node3D
var chat: Chat
var _moments := {}
var _dossier := ""
var _n := 0


func _regle(quoi: String, sinon: float) -> float:
	return float(OS.get_environment(quoi)) if OS.has_environment(quoi) else sinon


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_dossier = a[0]
	seed(int(_regle("GRAINE", 3)))
	Partie.efface()
	var voit := a.size() > 3
	if voit:
		RenderingServer.render_loop_enabled = false
	Foyer.depart = Foyer.salon_d_avant()
	s = load("res://salon.tscn").instantiate()
	add_child(s)
	if voit:
		PleinEcran.montre(s)
	s.ui._mots.passe_tout()
	chat = s.chat
	chat._attendu = false
	chat.energie = 1.0
	chat.position = Vector3(0, 0, -0.2)
	chat.allure.pose_net("assis", chat.position, 0.3)
	for m in a.slice(3):
		var p := m.split(":")
		_moments[p[0]] = Array(p[1].split(",")).map(func(x: String) -> float: return float(x))
	s.sort_objet(a[1])
	var o: Objets = s.objets
	var avant := ""
	var depuis := 0.0
	var tour := 0.0
	var d := 1.0 / 60.0
	for i in int(float(a[2]) * 60.0):
		var t := i * d
		if a[1] == "plumeau":
			_agite(o, t)
		elif chat.jeu.fait in ["", "attend"] and o._vit.length() < 0.05 and o._interet < 30.0:
			o._interet = 40.0
			o._vit = Vector3(randf_range(-1.5, 1.5), 1.2, randf_range(-1.6, 0.6))
		await get_tree().process_frame
		var j0 := chat.jeu
		if (
			j0.fait == "tient"
			and chat.etat == "joue"
			and j0._t > 0.6
			and OS.has_environment("IDEE")
		):
			j0._passe(OS.get_environment("IDEE"), 5.0)
		var ici := chat.jeu.fait if chat.allure.saut <= 0.0 else "vol"
		if ici != avant:
			if OS.has_environment("RECIT"):
				print(
					(
						"%6.2f  %-8s %-7s jouet à %.2f m, haut %.2f, %.2f m/s"
						% [t, ici, chat.etat, chat.jeu._dist, chat.jeu._ou.y, chat.jeu._file]
					)
				)
			avant = ici
			depuis = t
		tour = t - depuis
		if ici == "" and OS.has_environment("RECIT") and tour > 1.5 and i % 45 == 0:
			var ou := Vector2(chat.jeu._ou.x, chat.jeu._ou.z)
			print(
				(
					"      … %s %s, à %.2f m, angle %.1f, va %.2f, mur à %.2f"
					% [
						chat.jeu._idee,
						chat.etat,
						chat.jeu._dist,
						chat.jeu._angle,
						chat.allure.vitesse,
						Lieux.air(ou)
					]
				)
			)
		if _moments.has(ici) and not _moments[ici].is_empty() and tour >= _moments[ici][0]:
			await _photo("%s%.2f" % [ici, _moments[ici].pop_front()])
	var j := chat.jeu
	print(
		"BILAN coups %d, prises %d, rapporte %d, " % [j.coups, j.prises, j.rapporte], j.vus.keys()
	)
	get_tree().quit()


## Un doigt qui promène le plumeau : il s'arrête, repart, monte et descend.
func _agite(o: Objets, t: float) -> void:
	var h := _regle("HAUT", 0.42)
	o._tenu = true
	o._interet = 40.0
	var lent := t * 0.55
	o._but = Vector3(
		sin(lent) * 0.45 + 0.10 * sin(t * 2.9),
		h + 0.07 + 0.16 * sin(lent * 1.7) + 0.05 * sin(t * 3.7),
		0.30 + 0.20 * cos(lent * 1.3)
	)


func _photo(nom: String) -> void:
	var camera: Camera3D = s.camera
	camera.fov = 30.0
	var milieu := (chat.visage() + chat.croupe() + chat.jeu._ou) / 3.0
	var b := Basis(Vector3.UP, chat.rotation.y)
	var noms := OS.get_environment("VUES").split(" ", false)
	s.set_process(false)
	get_tree().paused = true
	for vue in noms if not noms.is_empty() else PackedStringArray(["trois"]):
		var cote: Vector3 = b * VUES[vue].normalized()
		var haut := b * Vector3.BACK if vue == "dessus" else Vector3.UP
		camera.look_at_from_position(milieu + cote * _regle("CADRE", 1.5), milieu, haut)
		RenderingServer.render_loop_enabled = true
		for k in 3 if _n == 0 else 2:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_png(
			"%s/%03d_%s_%s.png" % [_dossier, _n, nom, vue]
		)
		_n += 1
	get_tree().paused = false
	s.set_process(true)
