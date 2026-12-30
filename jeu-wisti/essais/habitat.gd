extends Node3D
## Ce que les chats comprennent d'une pièce : où ils montent, où ils dorment, où ils jouent.
## -- plan ...    « vide », « avant » ou un fichier .json


func _ready() -> void:
	Heure.choix = "or"
	for quoi in OS.get_cmdline_user_args():
		var plan := Foyer.piece_vide()
		if quoi == "avant":
			plan = Foyer.salon_d_avant()
		elif quoi != "vide":
			plan = JSON.parse_string(FileAccess.get_file_as_string(quoi))
		var piece := Piece.new()
		add_child(piece)
		piece.habite(plan)
		var t := Time.get_ticks_usec()
		piece.amenagee()
		print(
			(
				"== %s  %.0f ms  centre %s"
				% [quoi, (Time.get_ticks_usec() - t) * 0.001, Lieux.centre()]
			)
		)
		for id: int in Lieux.perches:
			var p: Dictionary = Lieux.perches[id]
			print(
				(
					"%d %s %s y %.2f ou (%.2f %.2f) cap %.2f de (%.2f %.2f) vers (%.2f %.2f) bord %.2f depuis %d%s"
					% [
						id,
						p.m.o.i,
						p.genre,
						p.y,
						p.ou.x,
						p.ou.z,
						p.cap,
						p.monte.de.x,
						p.monte.de.z,
						p.monte.vers.x,
						p.monte.vers.z,
						p.monte.bord,
						p.depuis,
						" petit" if p.petit else ""
					]
				)
			)
		for nom: String in Lieux.coins.tous:
			var s := ""
			for l: Dictionary in Lieux.les(nom):
				s += " [%.2f %.2f %.2f cap %.2f e%d]" % [l.ou.x, l.ou.y, l.ou.z, l.cap, l.etage]
			print(nom, s)
		print(
			"chaud ",
			Lieux.au_chaud,
			"  gobelet ",
			Lieux.bords.gobelet.get("ou"),
			"  rouleau ",
			Lieux.bords.rouleau.get("ou")
		)
		piece.queue_free()
		await get_tree().process_frame
	get_tree().quit()
