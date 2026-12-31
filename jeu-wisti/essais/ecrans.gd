extends Node
## Images des écrans du jeu. Arguments : dossier, puis des écrans (« - » à la fin : sans image).

var _doigt := Vector2.ZERO


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 7)
	Meteo.forcee = OS.get_environment("CIEL")
	Partie.efface()
	if OS.has_environment("AGES"):  # « 3 6 » : tout petits
		var l := OS.get_environment("AGES").split(" ")
		Croissance.forces = {wisti = float(l[0]), bibou = float(l[1])}
	# PLAN : « vide », ou un fichier .json ; sinon le salon d'avant, tout meublé
	var plan := OS.get_environment("PLAN")
	Foyer.depart = Foyer.piece_vide() if plan == "vide" else Foyer.salon_d_avant()
	if plan.ends_with(".json"):
		Foyer.depart = JSON.parse_string(FileAccess.get_file_as_string(plan))
	Refuge.force = OS.has_environment("REFUGE")  # on commence par le refuge
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	# entre deux images, tout se dessine sauf la pièce, bien trop lente ici
	s.ui.vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.regle_qualite(int(OS.get_environment("QUALITE")) if OS.has_environment("QUALITE") else 4)
	# le rendu sans carte graphique lit trop loin, et plante, dans les tout petits niveaux de détail
	s.ui.vue.mesh_lod_threshold = 0.0
	s.chat._attendu = false
	if s.refuge == null:
		s.chat.place(s.chat.lieux.accessible(Vector3(0, 0, 0.1)), 0.25)
	s.partie.affection = 56.0
	s.chat.affection = 56.0
	if s.ui._mots.ouvert():
		s.ui._mots._ferme(true)
	s.partie.sait = Partie._tout_su()
	s.partie.sait.maison = true
	var n := 0
	var loupe := []
	for a in args.slice(1):
		var q := a.split(":")
		print("-- ", a, " ", Time.get_ticks_msec())
		match q[0]:
			"avec":
				s.ui.avec_wisti()
			"maison":
				s.ui.maison()
			"autre":  # le petit rond : on passe à l'autre chat
				s.ui.change_de_chat()
			"faim":  # l'autre a faim
				s.partie.besoins[s.duo.autre().qui].ventre = 0.1
				continue
			"amenage":  # le mode Aménager ; « fini » en sort
				s.partie.pieces = 640
				s.maison.commence()
			"fini":
				s.maison.finit()
			"rayon":
				PageAmenage._rayon = q[1]
				s.ui._page._remplit()
			"essaie":  # essaie:lit_simple:3 : le prend au catalogue, dans cette couleur
				s.maison.amenage.sort(q[1])
				if q.size() > 2:
					s.maison.amenage.colore(int(q[2]))
			"saisit":  # saisit:n : le n-ième meuble posé
				s.maison.amenage._met(s.piece.salle.meubles[int(q[1])])
				s.maison.amenage.change.emit()
			"glisse":  # glisse:x:z : le mène là
				_glisse(s, Vector3(float(q[1]), 0, float(q[2])))
			"dans":  # dans:o:n : appelle cette action du mode Aménager
				s.maison.amenage.callv(q[1], [] if q.size() < 3 else [str_to_var(q[2])])
			"porte":  # ils passent la porte
				s.maison.sorties.passe()
			"palette":
				s.ui._page._ouvre_la_palette()
			"plan":
				s.ui.va(PagePlan.new.bind(s.ui))
				if q.size() > 1:
					s.ui._page._genre = q[1]
					s.ui._page._remplit()
			"piece":  # construit celle-là, et y va
				if not s.partie.foyer.a_la_piece(q[1]):
					s.partie.foyer.pieces.append(Foyer.piece_vide(q[1]))
				if q.size() > 2:
					s.maison._y_va(s.partie.foyer.rang(q[1]))
			"mottes":  # mottes:5 : de quoi nettoyer
				for i in int(q[1]):
					Bac.ajoute(Litiere.bacs(s.partie.foyer)[0], Vector2.INF, [0.0, 0.3, 1.0][i % 3])
			"nettoie":
				s.maison.litiere.nettoie()
			"y_va":  # l'un d'eux va au bac, là, maintenant
				s.partie.litiere.t = 0.0
			"trace":  # trace:x:z:x:z… : le doigt glisse sur le bac, d'un point à l'autre
				await _trace(s, q.slice(1))
			"defis":
				s.partie.envies.l = [
					{i = "balade", q = "bibou", n = 1.0},
					{i = "balle", q = "wisti", n = 12.0},
					{i = "jardin", q = "wisti", n = 0.0}
				]
				s.ui.va(PageDefis.new.bind(s.ui))
				s.ui._page._ouvre(q.size() < 2)
			"cadeau":
				s.maison.offre(q[1], "Il y avait dans le paquet")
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
			"parties":
				s.partie.jours = 12
				s.partie.compteur = true
				s.applique()
				s.sauve()
				Parties.neuve(2)
				var p := Partie.new()
				p.charge()
				p.grandi = 3
				p.sauve()
				Parties.reprend(1)
				s.ui.va(PageParties.new.bind(s.ui))
			"ciel":
				s.ui.va(PageMeteo.new.bind(s.ui))
			"infos":
				s.ui.va(PageInfos.new.bind(s.ui))
			"betises":  # le carnet ; un numéro : cette page-là
				for b: String in Betises.TOUTES.keys().slice(0, 13):
					s.partie.betises[b] = 1
				s.ui.va(PageBetises.new.bind(s.ui))
				if q.size() > 1:
					await get_tree().process_frame
					s.ui._page._tourne(int(q[1]))
			"heure":  # la lumière qu'il est, puis la page où on la choisit
				if q.size() > 1:
					Heure.choix = q[1]
					s.partie.heure = q[1]
					s.piece.reprend()
				if q.size() < 3:
					s.ui.va(PageHeure.new.bind(s.ui))
			"journal":  # « retour » : ce qu'on lit en revenant
				Meteo.forcee = "soleil"
				var t := Time.get_unix_time_from_system()
				var l := Chronique.new(s.partie, true).au_retour(t - 26.0 * 3600.0, t)
				var lignes: Array = s.partie.journal.slice(-l.size()) if q.size() > 1 else []
				s.ui.va(PageJournal.new.bind(s.ui, lignes))
			"tourne":
				s.ui._page._tourne(1)
			"merci":
				s.ui._page._merci()
			"moments":
				s.ui._page._moments()
			"balade":
				s.ui.va(PageCarte.new.bind(s.ui))
			"trace":  # de croisement en croisement
				for c in q.slice(1):
					if c == "-":
						continue
					var but := PlanQuartier.CROISEMENTS[int(c)]
					var t: Trajet = s.ui._page._trajet
					for p in t._allees.get_point_path(t.points[-1], int(c)):
						t.vers(p)
					t.vers(but)
				s.ui._page._montre()
			"part":
				s.ui._page._en_route()
				while s.ui.rideau.ferme:
					s.finesse.recommence()
					await get_tree().process_frame
			"va":  # il est déjà là : x, z, cap
				s.chat.oublie()
				s.promenade._change(Promenade.SUIT)
				s.chat.automatique = false
				s.chat.va("debout")
				s.chat.place(Vector3(float(q[1]), 0, float(q[2])), float(q[3]))
				s.promenade._filme(0.0)
				continue
			"doigt":  # le doigt posé là, en part de l'image
				var d: Vector2 = Vector2(float(q[1]), float(q[2])) * s.ui.cadre.size
				_doigt = d
				var e := InputEventScreenTouch.new()
				e.position = s.ui.depuis_piece(d)
				e.pressed = true
				s.promenade.geste(e)
				continue
			"rideau":  # le noir du chargement
				s.ui.rideau.change("On y va, Wisti ?", func() -> bool: return false, Callable())
			"titre":  # l'écran du titre, le rideau levé
				s.ouvre(false, true)
				while s.ui.rideau.ferme:
					await get_tree().process_frame
			"titre_la":  # son nom est arrivé
				await get_tree().create_timer(1.4).timeout
			"chat_du_titre":  # un petit coup sur le chat du titre, puis tant de secondes
				var ti: Titre = s.ui.ouverture._titre
				ti.touche(ti.get_transform() * (Titre.TETE.get_center() * Titre.DE))
				await get_tree().create_timer(float(q[1])).timeout
			"attend_titre":
				await get_tree().create_timer(float(q[1])).timeout
			"commence":  # on touche le titre
				s.ui.ouverture._t = 1.0
				s.ui.ouverture.commence()
				continue
			"leve_le_rideau":
				while s.ui.rideau.ferme:
					await get_tree().process_frame
				s.ui.ouverture._t = 1.0
				continue
			"drague":  # une phrase de Luciano, toute écrite
				s.ui._mots.passe_tout()
				var d: Array = Luciano.DOUX[int(q[1])]
				s.ui.luciano(d[1], d[0])
				await get_tree().process_frame
				s.ui._mots._lui.finit_sa_phrase()
			"suite":  # au refuge : on lit la phrase d'après
				s.ui.ouverture._suite()
			"enclos":
				s.ui.ouverture.va(int(q[1]) - s.refuge.ici)
				for c: Chat in s.refuge._eux[s.refuge.ici]:
					print(c.qui, " ", c.position, " ", c.etat)
			"secret":  # l'enclos qui a l'air vide : on touche pour la suite
				s.ui.ouverture._suite_du_secret()
			"adopte":
				s.ui.ouverture.adopte.emit()
				continue
			"chez_toi":  # le rideau s'est levé sur la maison
				while s.refuge or s.ui.rideau.ferme:
					await get_tree().process_frame
			"adoption":  # une partie d'avant : on accepte de vivre l'adoption
				Refuge.y_va(s)
				while s.ui.rideau.ferme:
					await get_tree().process_frame
			"ignore":  # un nouveau joueur : la main montre les gestes ; ceux-là sont déjà faits
				s.partie.sait = {}
				for g in q.slice(1):
					s.partie.sait[g] = true
				continue
			"envie":  # un endroit : il y est déjà, et fait ce qu'il aime y faire
				var l: Dictionary = Lieux.tire(q[1])
				s.chat.oublie()
				s.chat.etat = "debout"
				s.chat.etage = l.etage
				s.chat.place(l.ou, l.cap)
				s.chat.va_vers(q[1])
				continue
			"pose":  # laquelle : elle est prise tout de suite
				s.chat.automatique = false
				s.chat.va(q[1])
				continue
			"image":
				pass
			"loupe":  # de quel côté (0 : de face), hauteur (radians), distance, hauteur visée
				loupe = Array(q.slice(1)).map(func(v: String) -> float: return float(v))
				continue
			"gros":  # le gros plan du jeu : la finesse du poil est choisie d'après sa caméra à lui
				s.gros_plan(true)
			"leve":
				var e := InputEventScreenTouch.new()
				s.promenade.geste(e)
				continue
			"arrive":  # sorte : on l'y amène, et ça commence
				var r := {
					quoi = q[1], ou = Vector2.ZERO, vu = true, fait = false, contient = "plume"
				}
				for l: Array in PlanQuartier.LIEUX + [["tresor", PlanQuartier.TRESORS[0]]]:
					if l[0] == q[1]:
						r.ou = l[1]
				var p: Promenade = s.promenade
				p.rencontres.installe(r)
				p.rencontres.liste = [r] as Array[Dictionary]
				s.chat.oublie()
				s.chat.va("debout")
				var de: Vector3 = p.sur_terre(Vector3(r.ou.x, 0, r.ou.y) + Vector3(-0.9, 0, 0.9))
				s.chat.place(de, 2.3)
				p._filme(0.0)
				p.rencontres._commence(r)
				continue
			"rentre":
				s.revient_de_balade()
				while s.ui.rideau.ferme:
					await get_tree().process_frame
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
			"attrape":  # le doigt se pose sur lui et ne bouge plus
				_doigt = s.camera.unproject_position(s.chat._pres("dos3", Vector3(0, -0.04, 0)))
				_touche(s, true)
				continue
			"mene":  # le doigt glisse jusque-là (en part de l'image), en tant de secondes
				var de := _doigt
				var but: Vector2 = Vector2(float(q[1]), float(q[2])) * s.ui.cadre.size
				var duree := int(float(q[3]) * 60.0)
				for k in duree:
					var e := InputEventScreenDrag.new()
					var ici := de.lerp(but, smoothstep(0.0, 1.0, (k + 1.0) / duree))
					e.position = s.ui.depuis_piece(ici)
					e.relative = ici - _doigt
					_doigt = ici
					s._unhandled_input(e)
					s.finesse.recommence()
					await get_tree().process_frame
				continue
			"ouvre":
				_touche(s, false)
				continue
			"attend":
				for k in int(float(q[1]) * 60.0):
					s.finesse.recommence()
					await get_tree().process_frame
				continue
		for k in 0 if q[0] == "instant" else 50:
			s.finesse.recommence()
			await get_tree().process_frame
		if q[-1] == "-":
			continue
		s.ui.vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if loupe:
			var oeil := Camera3D.new()
			oeil.fov = 30.0
			s.camera.get_parent().add_child(oeil)
			oeil.current = true
			for k in 5:
				_au_plus_pres(oeil, s.chat, loupe)
				await RenderingServer.frame_post_draw
		for k in 5 if n == 0 else 3:
			if not loupe:
				await RenderingServer.frame_post_draw
		s.ui.vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var de_pres := OS.has_environment("VUE")
		var ou: Viewport = s.ui.vue if de_pres else get_viewport()
		var im := ou.get_texture().get_image()
		print("image ", a, " ", Time.get_ticks_msec())
		for x: Chat in s.duo.chats:
			print(
				(
					"  poil : %s, %d points par mètre, peau %d, densité %.2f"
					% [x.name, x._grand, x._palier, x._densite]
				)
			)
		if not s.promenade:
			var c: Chat = s.chat
			print(
				(
					"  %s étage %d %.2v vu de %.2v, détour %.2v"
					% [c.etat, c.etage, c.position, s.camera.position, s._detour_voulu]
				)
			)
		im.save_png("%s/%02d_%s.png" % [args[0], n, a.replace(":", "_")])
		n += 1
	get_tree().quit()


func _touche(s: Node3D, bas: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = s.ui.depuis_piece(_doigt)
	e.pressed = bas
	s._unhandled_input(e)


func _au_plus_pres(oeil: Camera3D, chat: Chat, l: Array) -> void:
	var but := chat.global_position + Vector3(0, l[3], 0)
	if l.size() > 4:  # et de combien devant lui
		but += chat.global_basis.z * l[4]
	var cap: float = chat.rotation.y + l[0]
	var vers := Vector3(sin(cap) * cos(l[1]), sin(l[1]), cos(cap) * cos(l[1]))
	oeil.look_at_from_position(but + vers * l[2], but)


## Comme un doigt qui prend le meuble choisi et le lâche là.
func _glisse(s: Node3D, ou: Vector3) -> void:
	var a: Amenage = s.maison.amenage
	var de: Vector2 = s.camera.unproject_position(a._pied())
	var vers: Vector2 = s.camera.unproject_position(ou)
	a._doigts[0] = de
	a._depart = de
	a._prend()
	for i in 6:
		a._glisse(de.lerp(vers, (i + 1) / 6.0))
	a._doigts.clear()
	a._pose()


## Un doigt qui glisse, au rythme de quelqu'un ; les points sont ceux du bac (m).
func _trace(s: Node3D, l: PackedStringArray) -> void:
	var jeu: Nettoyage = s.maison.litiere.jeu
	var avant := Vector2.INF
	for i in range(0, l.size() - 1, 2):
		var p := Vector2(float(l[i]), float(l[i + 1]))
		var n := 1 if avant == Vector2.INF else maxi(ceili(avant.distance_to(p) / 0.010), 1)
		for k in n:
			var ici := p if avant == Vector2.INF else avant.lerp(p, (k + 1.0) / n)
			var monde := jeu.to_global(Vector3(ici.x, Bac.SABLE + 0.02, ici.y))
			var e: InputEvent
			if avant == Vector2.INF:
				e = InputEventScreenTouch.new()
				e.pressed = true
			else:
				e = InputEventScreenDrag.new()
			e.position = s.ui.depuis_piece(s.camera.unproject_position(monde))
			jeu.geste(e)
			await get_tree().process_frame
		avant = p
	if l.size() % 2 == 1:  # un dernier mot : « leve »
		var e := InputEventScreenTouch.new()
		e.position = Vector2.ZERO
		jeu.geste(e)
