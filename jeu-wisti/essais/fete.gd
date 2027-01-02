extends Node
## Une surprise en images : dossier, laquelle, lieu (salon, jardin), temps, moment, puis les
## instants (en images de jeu, trente par seconde) à garder.
## godot --path . --fixed-fps 30 res://essais/fete.tscn -- /tmp/v nouvel_an salon soleil nuit 40,55


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Fetes.actives = true
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 5)
	Partie.efface()
	if OS.has_environment("PARTIE"):
		DirAccess.copy_absolute(OS.get_environment("PARTIE"), Partie.CHEMIN)
	Meteo.forcee = a[3]
	Heure.choix = a[4]
	if a[4] == "nuit":
		Heure.forcee = 21.0
	if not OS.has_environment("HAUTE") and not OS.has_environment("NEUVE"):
		Foyer.depart = Foyer.salon_d_avant()
	if OS.has_environment("LETTRE"):
		Lettre.ou_est_elle = OS.get_environment("LETTRE")
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.ui._mots.passe_tout()
	if OS.has_environment("CHATONS"):
		for c: Chat in salon.duo.chats:
			Croissance.grandit(c, Croissance.ARRIVEE[c.qui])
	if a[2] == "jardin":
		salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	salon.finesse.fige()
	salon.regle_qualite(int(OS.get_environment("FIN")) if OS.has_environment("FIN") else 0)
	salon.ui.vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in 40:
		await get_tree().process_frame
	call(a[1], salon)
	var garde := Array(a[5].split(",")).map(func(t: String) -> int: return int(t))
	for i in int(garde.max()) + 1:  # on ne dessine que ce qu'on garde
		var utile := garde.any(func(g: int) -> bool: return g - i in [0, 1, 2])
		salon.ui.vue.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if utile else SubViewport.UPDATE_DISABLED
		)
		await get_tree().process_frame
		if i in garde:
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [a[0], i])
			var eux: Array = salon.duo.chats.map(
				func(c: Chat) -> String:
					return (
						"%s %s %s %s"
						% [c.qui, c.etat, c.position.snappedf(.1), str(c._plan).left(90)]
					)
			)
			print("%6.1f %s %s" % [i / 30.0, salon.vie.surprises.scene(), eux])
	get_tree().quit()


## Le 31 décembre, vingt secondes avant minuit ; ou au milieu du feu d'artifice (T0, en secondes).
func nouvel_an(salon: Node3D) -> void:
	var t0 := float(OS.get_environment("T0")) if OS.has_environment("T0") else -20.0
	if t0 > 0.0:
		var n: NouvelAn = salon.vie.surprises.nouvel_an
		n._an = 2027
		n._commence(t0)
		n._fait = NouvelAn.PARTITION.filter(func(p: Array) -> bool: return p[0] < t0).size()
		return
	var minuit := Time.get_unix_time_from_datetime_string("2027-01-01T00:00:00")
	var ici: float = Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0
	Fetes.decale = minuit + t0 - ici


## Cinq petits coups sur ses lunettes, dès qu'il a fini d'arriver.
func lunettes(salon: Node3D) -> void:
	salon.ui.luciano("Une question ? Touche l'ampoule, et j'arrive.", "salut")
	await get_tree().create_timer(1.0).timeout
	for i in 5:
		tape_ses_lunettes(salon.ui._mots)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(3.0).timeout
	salon.ui._mots.passe()


## Un doigt posé deux images de suite pour fermer un mot, une page ouverte derrière.
func doigt(salon: Node3D) -> void:
	salon.ui.ouvre_affaires()
	salon.ui.luciano("Bonjour !", "salut")
	for k in 45:
		await get_tree().process_frame
	for n in 3:
		for appuie: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = appuie
			e.position = Vector2(get_window().size) * Vector2(0.5, 0.9925)
			e.global_position = e.position
			Input.parse_input_event(e)
			for k in 2:
				await get_tree().process_frame
			var q := [salon._mode, salon._doigts, salon._patients, salon._sur_lui, salon.ui.pris()]
			print("doigt ", appuie, q, salon.chat.etat, salon.chat.porter.actif)
		for k in 20:
			await get_tree().process_frame


static func tape_ses_lunettes(m: Message) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	var i: TextureRect = m._lui._image
	e.position = m._lui.position + i.position + i.size * Luciano.VERRES.get_center()
	m._gui_input(e)


## Le carton est là, et ce n'est pas un chat.
func carton(salon: Node3D) -> void:
	if not salon.carton.pose():
		salon.carton.bascule()
	salon.carton.deja_la()
	salon.vie.surprises.carton.commence()


## La caresse secrète : ils se tapent dans les pattes.
func patte(salon: Node3D) -> void:
	salon.ui.avec_wisti()
	for k in 30:
		await get_tree().process_frame
	salon.vie.surprises.tape_la.commence()


## Le reflet de Wisti lui fait un clin d'œil. MEUBLE : dans quoi il se regarde.
func miroir(salon: Node3D) -> void:
	var quoi := OS.get_environment("MEUBLE") if OS.has_environment("MEUBLE") else "miroir_pied"
	var b: Rect2 = salon.piece.salle.bornes
	var o := {i = quoi, c = 0, x = 0.0, z = b.position.y + 0.35, a = 0.0}
	salon.partie.foyer.ici().objets.append(o)
	salon.maison._y_va(salon.partie.foyer.ou)
	var c: Chat = salon.duo.chats[0]
	Duo.met(c, "assis", Vector3(0.1, 0, b.position.y + 1.3), PI)
	print("miroir ", salon.vie.surprises.miroir.commence())


## Un soir de pleine lune, au jardin : ils chantent.
func lune(salon: Node3D) -> void:
	for c: Chat in salon.maison.allees.tous:
		salon.maison.allees.dehors[c.qui] = true
		salon.maison.allees._apparait(c)
	print("lune ", salon.vie.surprises.lune.commence())


## Un matin, Balou dort au jardin avec eux.
func balou(salon: Node3D) -> void:
	print("balou ", salon.vie.surprises.matin.commence())
	await get_tree().create_timer(1.0).timeout
	var corps: CorpsBalou = salon.maison.balou.corps
	print("museau %.3f, tête %.3f" % [corps.museau().y, corps.visage().y])
	if OS.has_environment("REVEIL"):
		salon.vie.surprises.matin._u = MatinDeBalou.DORT
	if OS.has_environment("VUE"):  # lacet en plus, tangage, recul
		var v := OS.get_environment("VUE").split_floats(",")
		salon._lacet_voulu += v[0]
		salon._tangage_voulu = v[1]
		salon.vie.surprises.matin.en_cours = true
		salon._recul_voulu = v[2]


## Il a neigé : le chat de neige est là.
func neige(salon: Node3D) -> void:
	salon.vie.surprises.neige.apparait()
	await get_tree().create_timer(1.5).timeout
	if OS.has_environment("DOIGT"):
		salon.vie.surprises.neige.touche(
			salon.camera.unproject_position(
				salon.vie.surprises.neige.la.position + Vector3(0, 0.4, 0)
			)
		)


## Il pleut : l'un va boire à une flaque et y trempe la patte.
func flaque(salon: Node3D) -> void:
	var c: Chat = salon.chat
	c.allure.stoppe()
	c.oublie()
	print("flaques ", Lieux.les("flaque").size(), " envie ", Envies.gouts(c).get("flaque", -1))
	c._plan.append_array(Envies.vers(c, "flaque", 0.5))
	salon._recul_voulu = 1.7


## Leur nœud de fête.
func noeud(salon: Node3D) -> void:
	for c: Chat in salon.duo.chats:
		var n := Harnais.new(c, "noeud")
		c.squelette.add_child(n)
		n.porte(true)
	var c: Chat = salon.chat
	var pose := OS.get_environment("POSE") if OS.has_environment("POSE") else "assis"
	salon.duo.met(c, pose, Vector3(-0.25, 0, 0.3), 0.35)
	c._plan = [{fais = "reste", dure = 99.0}]
	salon.duo.met(c.compagnon, pose, Vector3(0.25, 0, 0.25), -0.25)
	c.compagnon._plan = [{fais = "reste", dure = 99.0}]
	salon._recul_voulu = 1.35


## La Saint-Valentin (ou une autre fête : JOUR=mois,jour), à la maison.
func valentin(salon: Node3D) -> void:
	Fetes.actives = true
	if OS.has_environment("DATES"):
		JourDeFete.ou_sont_les_dates = OS.get_environment("DATES")
	var q := (OS.get_environment("JOUR") if OS.has_environment("JOUR") else "2,14").split(",")
	var d := Time.get_datetime_dict_from_system()
	d.month = int(q[0])
	d.day = int(q[1])
	d.year = 2027
	Fetes.decale = Time.get_unix_time_from_datetime_dict(d) - Time.get_unix_time_from_system()
	if OS.has_environment("DOIGT"):
		salon.partie.sait["appelle"] = true
	else:
		salon.partie.sait["fete_vue"] = Fetes.jour()
	if OS.has_environment("BALLONS"):
		await get_tree().create_timer(1.0).timeout
		var f: JourDeFete = salon.vie.surprises.fete
		get_tree().process_frame.connect(
			func() -> void: salon.vie.surprises.montre(f._ballons.position + Vector3(0, 0.6, 0))
		)
	if OS.has_environment("VUE"):
		var v := OS.get_environment("VUE").split_floats(",")
		salon.ui._bulle.hide()
		salon._lacet_voulu = v[0]
		salon._tangage_voulu = v[1]
		salon._recul_voulu = v[2]


## La lettre en morceaux : COMBIEN on en a déjà ; le dernier vient d'être ramassé (DOIGT), ou non.
func lettre(salon: Node3D) -> void:
	var l: Lettre = salon.vie.surprises.lettre
	salon.partie.sait["fete_vue"] = Fetes.jour()
	var n := int(OS.get_environment("COMBIEN"))
	salon.partie.sait["lettre"] = Lettre.BOUTS.slice(0, n)
	if OS.has_environment("DOIGT"):
		l.ouvre(Lettre.BOUTS[n - 1], l._et_apres)
	else:
		l.range_tout()
		l._regarde()
		print(l._nom, l._la.position)
		salon.duo.met(salon.chat, "assis", l._la.position + Vector3(0.05, 0, 0.62), 2.9)
		salon._recul_voulu = 1.6
		salon.chat._plan.clear()
		salon.chat._plan.append({fais = "reste", dure = 99.0})
		for c: Chat in salon.duo.chats:
			c.visible = false
		get_tree().process_frame.connect(
			func() -> void: salon.vie.surprises.montre(l._la.position + Vector3(0, 0.1, 0))
		)


## Rien : la vue, telle quelle.
func rien(salon: Node3D) -> void:
	if OS.has_environment("AUTRE"):
		salon.occupe_toi_de(salon.duo.autre())
	if OS.has_environment("CAM"):  # lacet, tangage, recul : tourner la vue
		var c := OS.get_environment("CAM").split_floats(",")
		salon._lacet_voulu = c[0]
		salon._tangage_voulu = c[1]
		salon._recul_voulu = c[2]


## Son portrait en roi, au mur : [où il est sur le mur du fond], et la vue s'en approche.
func roi(salon: Node3D) -> void:
	var u := float(OS.get_environment("U")) if OS.has_environment("U") else 0.0
	var o := {
		i = "portrait_roi",
		c = 0,
		x = u,
		y = 1.5,
		z = salon.piece.salle.bornes.position.y + 0.02,
		a = 0.0
	}
	salon.partie.foyer.ici().objets.append(o)
	salon.maison._y_va(salon.partie.foyer.ou)
	var c := Camera3D.new()
	salon.camera.get_parent().add_child(c)
	c.fov = 24.0
	var but := Vector3(o.x, o.y, o.z)
	c.look_at_from_position(but + Vector3(0.25, -0.02, 2.0), but)
	c.make_current()
	if OS.has_environment("CLIN"):  # tout de suite
		for t: Node in get_tree().root.find_children("*", "", true, false):
			if t is Toile:
				t._clin = 0.27
				t.set_process(false)
				t.m.set_shader_parameter("clin", 1.0)


func _process(delta: float) -> void:
	Fetes.suis_le_jeu(
		delta * (float(OS.get_environment("VITE")) if OS.has_environment("VITE") else 1.0)
	)
