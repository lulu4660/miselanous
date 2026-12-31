extends Node
## L'intro, image par image : dossier, heure (matin, jour, or, soir, nuit ; « neuve » : personne n'a
## encore joué), puis des instants, en
## images à 20 par seconde. « touche » : à partir de là, on a touché l'écran pour la passer.
## godot --path . --fixed-fps 20 --resolution 540x1205 res://essais/intro.tscn -- dossier nuit 30 80


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Partie.efface()
	var f := ConfigFile.new()
	f.set_value("reglages", "heure", a[1])
	f.set_value("wisti", "vu", 1.0)
	f.set_value("fin", "version", 1)
	if a[1] != "neuve":
		f.save(Partie.CHEMIN)
	var intro: Intro = load("res://intro.tscn").instantiate()
	add_child(intro)
	var n := 0
	for q in a.slice(2):
		if q == "touche":
			intro._presse = true
			continue
		while n < int(q):
			n += 1
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [a[0], n])
		if is_instance_valid(intro):
			print("INTRO ", n, " ", intro._etape, " pret ", intro.pret)
	get_tree().quit()
