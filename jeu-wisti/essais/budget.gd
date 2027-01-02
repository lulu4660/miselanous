extends Node
## Ce que coûte chaque moment du jeu : triangles, appels de dessin, mémoire, calculs par image.
## godot --path . --rendering-method mobile --resolution 216x482 res://essais/budget.tscn
## Avec « -- maison avec visage porte balade menu » : seulement ces moments-là.
## Les triangles, les appels et la mémoire sont les vrais ; les durées ne valent qu'entre elles.

const MOMENTS := ["maison", "avec", "visage", "porte", "menu", "balade"]
const IMAGES := 2
## À ne pas dépasser : triangles vus, appels de dessin, triangles d'ombre. Une nouveauté qui dépasse
## doit s'alléger, ou on relève la limite en sachant pourquoi. La 0.31 est à 10 % en dessous : les
## chats ont moins de points de loin (la 0.30 : 307 000 dans la pièce, 158 000 d'ombre ;
## 274 000 en balade, 49 000 d'ombre). Le gros plan du visage est le plus cher. En balade, trois
## oiseaux posés dans l'allée ajoutent neuf dessins.
const LIMITES := {
	"": [205000, 48, 90000],
	"balade": [205000, 52, 12000],
	"refuge": [205000, 48, 90000],
	"enclos": [205000, 48, 90000],
}
const REDESSINE := 12  ## sur 60 images où rien ne presse, combien fabriquent de quoi redessiner
const PASSES := {
	"vu": RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
	"ombre": RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
	"dessin": RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,
}

var salon: Node3D
var echecs := 0


func _ready() -> void:
	seed(3)
	Engine.max_fps = 0
	Partie.efface()
	Meteo.forcee = OS.get_environment("CIEL") if OS.has_environment("CIEL") else "soleil"
	Heure.choix = OS.get_environment("HEURE")  # sans rien : la fin d'après-midi
	var t := Time.get_ticks_usec()
	Foyer.depart = Foyer.salon_d_avant()
	Refuge.force = "refuge" in OS.get_cmdline_user_args() or "enclos" in OS.get_cmdline_user_args()
	if OS.has_environment("PLAN"):  # une autre pièce : un fichier .json
		Foyer.depart = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("PLAN")))
	var scene: PackedScene = load("res://salon.tscn")
	var lu := Time.get_ticks_usec()
	salon = scene.instantiate()
	add_child(salon)
	var pret := Time.get_ticks_usec()
	# la fenêtre d'essai est petite : les chats, eux, sont comptés comme sur un écran de 1080 points
	Robe.loupe = maxf(1.0, 1080.0 / maxf(1.0, salon.ui.vue.size.x))
	print("ouverture : lire %.0f ms, installer %.0f ms" % [(lu - t) / 1e3, (pret - lu) / 1e3])
	salon.chat._attendu = false
	salon.chat.place(Vector3.ZERO, 0.35)
	salon.chat.automatique = false
	var quoi := Array(OS.get_cmdline_user_args())
	print(
		(
			"%-8s %21s %21s %15s %8s %8s %8s"
			% [
				"moment",
				"vu tri/appels",
				"ombre tri/appels",
				"2D appels",
				"calculs",
				"image",
				"mémoire"
			]
		)
	)
	for nom: String in MOMENTS if quoi.is_empty() else quoi:
		RenderingServer.render_loop_enabled = false  # se mettre en place sans rien dessiner
		await _va(nom)
		var dessinees := Engine.get_frames_drawn()
		for i in 60:  # le dessin est coupé : le moteur n'en fait que si le jeu jette et refait des choses
			await _image()
		_limite(
			nom, "objets refaits à chaque image", Engine.get_frames_drawn() - dessinees, REDESSINE
		)
		salon.regle_qualite(6)
		if nom == "enclos":  # à mi-chemin : quatre chats à l'image
			salon.refuge.va(1)
			for i in 22:
				await _image()
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await _image()
		await _mesure(nom)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _limite(nom: String, quoi: String, vaut: int, plafond: int) -> void:
	if vaut > plafond:
		echecs += 1
		print("ECHEC %s : %s, %d au lieu de %d au plus" % [nom, quoi, vaut, plafond])


func _image() -> void:
	salon.finesse.fige()  # la finesse ne bouge pas pendant la mesure
	await get_tree().process_frame


func _va(nom: String) -> void:
	salon.regle_qualite(0)  # se mettre en place au plus vite ; on mesure ensuite au plus beau
	match nom:
		"maison":
			salon.ui.maison()
		"avec":
			salon.ui.avec_wisti()
		"visage":
			salon.ui.avec_wisti()
			salon.gros_plan(true)
		"porte":
			salon.gros_plan(false)
			salon.chat.porter.prend()
		"menu":
			salon.chat.porter.pose()
			salon.ui.maison()
			for i in 40:
				await _image()
			salon.ui.ouvre_affaires()
		"jardin":
			salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
			salon.ui.avec_wisti()
		"enclos":  # la caméra glisse d'un enclos à l'autre
			salon.refuge.va(2)
		"balade":
			salon.chat.porter.pose()
			var t := Trajet.new()
			for k: int in [1, 4, 6]:
				t.vers(PlanQuartier.CROISEMENTS[k])
			salon.part_en_balade(t.complet(), Rencontres.tire())
			var n := 0
			while salon.promenade == null or salon.ui.rideau.ferme:
				n += 1
				if n % 4 == 0:  # le rideau attend que des images se dessinent
					RenderingServer.force_draw(false)
				await _image()
			for i in 150:  # quelques pas : le quartier s'ouvre devant lui
				await _image()
	for i in 45:
		await _image()


func _mesure(nom: String) -> void:
	var piece: RID = salon.ui.vue.get_viewport_rid()
	var ecran := get_viewport().get_viewport_rid()
	var l := {}
	for k: String in PASSES:
		var v := ecran if k == "dessin" else piece
		for q in [
			RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME,
			RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
		]:
			l[k + str(q)] = RenderingServer.viewport_get_render_info(v, PASSES[k], q)
	var l_max: Array = LIMITES.get(nom, LIMITES[""])
	_limite(nom, "triangles", l.vu1, l_max[0])
	_limite(nom, "appels de dessin", l.vu2, l_max[1])
	_limite(nom, "triangles d'ombre", l.ombre1, l_max[2])
	var calculs := 0.0
	var debut := Time.get_ticks_usec()
	for i in IMAGES:
		await _image()
		calculs += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 / IMAGES
	var duree := (Time.get_ticks_usec() - debut) / 1000.0 / IMAGES
	var mo := (
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6
	)
	print(
		(
			"%-8s %12d %8d %12d %8d %15d %5.2f ms %5.0f ms %5.0f Mo"
			% [nom, l.vu1, l.vu2, l.ombre1, l.ombre2, l.dessin2, calculs, duree, mo]
		)
	)
