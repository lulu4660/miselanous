extends SceneTree
## Range les sondes de lumière (3_peinture.py reste) en trois textures 3D : rouge, vert, bleu.
## (il faut une vraie image : xvfb-run) godot --path . -s atelier/piece/sondes.gd


func _init() -> void:
	var octets := FileAccess.get_file_as_bytes("res://atelier/out/sondes.bin")
	var t := Vector3i(19, 18, 8)
	var tranche := t.x * t.y * 8
	for c in 3:
		var images: Array[Image] = []
		for k in t.z:
			var debut := (c * t.z + k) * tranche
			var im := octets.slice(debut, debut + tranche)
			images.append(Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBAH, im))
		var tex := ImageTexture3D.new()
		tex.create(Image.FORMAT_RGBAH, t.x, t.y, t.z, false, images)
		print(ResourceSaver.save(tex, "res://decor/sondes_%s.res" % "rvb"[c]))
	quit()
