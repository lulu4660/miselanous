extends SceneTree
## Écrit les triangles de chaque meuble posé par terre, pour volumes.py.
## godot --headless --path . -s atelier/maison/mailles.gd -- DOSSIER


func _init() -> void:
	var ou: String = OS.get_cmdline_user_args()[0]
	for i: String in Meubles.tout():
		var ce := Meubles.fiche(i)
		if ce.get("pose", "sol") != "sol" or (ce.taille[1] as float) < 0.06:
			continue
		var f := FileAccess.open(ou.path_join(i + ".bin"), FileAccess.WRITE)
		f.store_buffer(Meubles.maille(i).get_faces().to_byte_array())
	quit()
