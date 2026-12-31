extends Node
## Un chat passe la chatière, filmé de près : dossier, lieu (salon, jardin), sens (sort, rentre),
## puis une image tous les tant, et combien. Sans images (en --headless) : dit seulement où il en est.
## godot --path . --fixed-fps 60 --resolution 480x640 res://essais/chatiere.tscn -- dossier salon sort 10 12

var salon: Node3D


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	seed(5)
	Partie.efface()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	var f: Foyer = salon.partie.foyer
	if a[1] == "jardin":
		salon.maison._y_va(f.rang(Foyer.JARDIN))
	var al: Allees = salon.maison.allees
	var c: Chat = al.tous[1]
	await _images(4)
	var t := Sorties.la_chatiere(f.ici())
	var s: Salle = salon.piece.salle
	Duo.met(c, "debout", c.lieux.accessible(Sorties.devant(s, t, 1.3)), 0.4)
	Duo.met(al.tous[0], "assis", c.lieux.accessible(Lieux.centre()), 0.2)
	if a[2] == "rentre":
		al.dehors[c.qui] = not al.au_jardin()
		al._disparait(c)
		al.revient(c)
	else:
		al.envoie(c)
	var oeil := Camera3D.new()
	oeil.fov = 34.0
	salon.ui.vue.add_child(oeil)
	var n: Vector3 = Salle.VERS[int(t.m)]
	var seuil := s.sur_le_mur(int(t.m), t.u, 0.18)
	oeil.look_at_from_position(
		seuil + n * 1.55 + n.rotated(Vector3.UP, PI * 0.5) * 0.95 + Vector3(0, 0.55, 0),
		seuil + n * 0.2
	)
	oeil.current = true
	salon.finesse.fige()
	salon.regle_qualite(0)
	var n_im := 0
	var pris := 0
	while pris < int(a[4]) and n_im < 900:
		await get_tree().process_frame
		n_im += 1
		if n_im % 30 == 0:
			var d := (c.allure.place - s.sur_le_mur(int(t.m), t.u, 0.0)).dot(n)
			prints("ALLEE", n_im, snappedf(d, 0.01), c.etat, c.visible, al.en_travers())
		if not al.en_travers():
			continue
		if n_im % int(a[3]) == 0 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			salon.ui.vue.get_texture().get_image().save_png("%s/%04d.png" % [a[0], n_im])
			pris += 1
	get_tree().quit()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame
