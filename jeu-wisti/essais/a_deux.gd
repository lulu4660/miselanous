extends Node
## Les deux chats jouent une scène à eux ; des images à des instants donnés, comptés depuis le
## moment où l'idée leur vient.
## Arguments : dossier, idée (Copains), pose de l'autre, instants. Réglages : VUES (« x,y,z »
## séparées par des espaces, vues du milieu d'eux deux), LOIN, AGES, GRAINE, SUIT (1 : dit tout).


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
	if OS.has_environment("AGES"):
		var ages := OS.get_environment("AGES").split_floats(" ")
		for i in 2:
			Croissance.grandit(s.duo.chats[i], ages[i])
	var c: Chat = s.duo.chats[int(_regle("QUI", 0))]
	var l := c.compagnon
	for q: Chat in [c, l]:
		q._attendu = false
		q.oublie()
		q.humeur.prend(
			Humeur.JOUEUR if a[1] in ["lutte", "embuscade", "poursuite"] else Humeur.CALME
		)
		q.humeur.reste = 90.0
	l.position = Vector3(-0.25, 0, 0.55)
	l.etat = a[2]
	l.allure.pose_net(a[2], l.position, _regle("CAP", 0.6))
	l._plan = [Envies.pose(a[2], 1.0, 9.0)]
	c.position = Vector3(0.55, 0, 1.15)
	c.etat = "debout"
	c.allure.pose_net("debout", c.position, -2.0)
	c.etage = Lieux.SOL
	l.etage = Lieux.SOL
	for i in 20:
		await get_tree().process_frame
	var cop: Copains = s.duo.copains
	for quoi: String in cop._t_idee:
		cop._t_idee[quoi] = 0.0
	if not cop.peut(c, a[1]):
		print("DIT il ne peut pas : ", a[1])
	c.oublie()
	c._plan = cop.plan(c, a[1], 0.6)
	var quand := []
	for m in a[3].split(" ", false):
		quand.append(int(float(m) * 60.0))
	var camera: Camera3D = s.camera
	camera.fov = _regle("ANGLE", 34.0)
	var vues := OS.get_environment("VUES").split(" ", false)
	if vues.is_empty():
		vues = PackedStringArray(["0.6,0.45,1.0"])
	var dit := ["", ""]
	var neuf := true
	for n in int(quand.max()) + 1:
		await get_tree().process_frame
		if _regle("SUIT", 0.0) > 0.0:
			for i in 2:
				var q: Chat = [c, l][i]
				var mot := "%s %s" % [q._etape.get("fais", "-"), q.etat]
				if mot != dit[i]:
					dit[i] = mot
					print("DIT %5.2f %s %s" % [n / 60.0, q.qui, mot])
		if n not in quand:
			continue
		var m := (c.position + l.position + c.visage() + l.visage()) * 0.25
		for i in vues.size():
			var v := vues[i].split_floats(",")
			var d := Vector3(v[0], v[1], v[2]).normalized()
			camera.look_at_from_position(m + d * _regle("LOIN", 1.5), m, Vector3.UP)
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			if neuf:
				neuf = false
				get_tree().paused = true
				for k in 4:
					await RenderingServer.frame_post_draw
				get_tree().paused = false
			RenderingServer.render_loop_enabled = false
			get_viewport().get_texture().get_image().save_png("%s/%05d_%d.png" % [a[0], n, i])
	get_tree().quit()
