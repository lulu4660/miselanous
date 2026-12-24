extends Node
## Images des écrans du jeu. Arguments : dossier, puis des écrans (« - » à la fin : sans image).


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 7)
	DirAccess.remove_absolute("user://wisti.cfg")
	RenderingServer.render_loop_enabled = false
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.regle_qualite(int(OS.get_environment("QUALITE")) if OS.has_environment("QUALITE") else 4)
	s.chat._attendu = false
	s.chat.place(Vector3(0, 0, 0.1), 0.25)
	s.partie.affection = 56.0
	s.chat.affection = 56.0
	s.ui._mots._ferme(true)
	var n := 0
	for a in args.slice(1):
		var q := a.split(":")
		match q[0]:
			"avec":
				s.ui.avec_wisti()
			"maison":
				s.ui.maison()
			"affaires":
				s.ui.ouvre_affaires()
			"liste":
				s.partie.tresors = {plume = 1, ruban = 2, coquille = 1, marron = 3, feuille = 2}
				s.ui.va(PageListe.new.bind(s.ui, q[1], q[2] if q.size() > 2 else ""))
			"decrit":
				s.ui._page._explique(q[1])
			"fiche":
				s.ui.ouvre_fiche()
			"sortir":
				s.ui.ouvre_sortir()
			"magasin":
				s.ui.va(PageMagasin.new.bind(s.ui))
			"infos":
				s.ui.va(PageInfos.new.bind(s.ui))
			"merci":
				s.ui._page._merci()
			"moments":
				s.ui._page._moments()
			"balade":
				s.part_en_balade()
				s.ui.va(PageBalade.new.bind(s.ui))
			"rentre":
				s.revient_de_balade()
			"conseil":
				s.ui.conseil()
			"choisit":
				s.ui._page._choisit(q[1])
			"oui":
				s.ui._mots._ferme(true)
			"portrait":
				s.ui.gros_plan()
			"besoin":
				s.partie.ventre = 0.15
			"chiffres":
				s.partie.ronde = false
			"sort":
				s.sort_objet(q[1])
			"tourne":
				s._lacet_voulu = float(q[1])
				s._tangage_voulu = float(q[2])
				s._recul_voulu = float(q[3])
				s._t_vue = -999.0
			"mange":  # quoi, puis ce qu'il en reste
				s.partie.ventre = 0.15
				s.partie.soif = 0.15
				s.objets.sort(q[1])
				var cap := Objets.CAP_REPAS
				var ou: Vector3 = Objets.POSTE - Vector3(sin(cap), 0, cos(cap)) * Envies.AU_BOL
				s.chat.place(ou, cap)
				s.objets.niveau = float(q[2])
				s.objets._montre_niveau()
				s.chat.va_manger(Objets.POSTE, cap, q[1], 60.0)
			"attend":
				for k in int(float(q[1]) * 60.0):
					s._essais = 0
					await get_tree().process_frame
				continue
		for k in 50:
			s._essais = 0
			await get_tree().process_frame
		if q[-1] == "-":
			continue
		RenderingServer.render_loop_enabled = true
		for k in 5 if n == 0 else 3:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var de_pres := OS.has_environment("VUE")
		var ou: Viewport = s.ui.vue if de_pres else get_viewport()
		var im := ou.get_texture().get_image()
		im.save_png("%s/%02d_%s.png" % [args[0], n, a.replace(":", "_")])
		n += 1
	get_tree().quit()
