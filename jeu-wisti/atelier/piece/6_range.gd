extends SceneTree
## Range pour le jeu ce que 3_peinture.py reste a préparé (out/heure_*.bin) : pour chaque moment de
## la journée, les sondes de lumière, la pièce vue par ses yeux, par son poil et par le parquet.
## godot --headless --path . -s atelier/piece/6_range.gd


func _init() -> void:
	for etat in ["matin", "jour", "or", "soir", "nuit", "noire"]:
		var lu := FileAccess.get_file_as_bytes("res://atelier/out/heure_%s.bin" % etat)
		var octets := lu.to_float32_array()
		var r := Resource.new()
		var ou := 0
		var tailles := {
			sondes = 3 * 19 * 18 * 8 * 4,
			tour = 256 * 128 * 3,
			murs = 128 * 64 * 3,
			reflet = 256 * 128 * 3,
			teintes = 15,
		}
		for quoi: String in tailles:
			r.set_meta(quoi, octets.slice(ou, ou + tailles[quoi]))
			ou += tailles[quoi]
		var vers := "res://decor/heures/etat_%s.res" % etat
		print(vers, " ", ou == octets.size(), " ", ResourceSaver.save(r, vers, 32))
	quit()
