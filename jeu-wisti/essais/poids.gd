extends Node
## Ce qui remplit la mémoire graphique : les plus grosses images, une fois la pièce ouverte.
## godot --path . --rendering-method mobile --resolution 216x482 res://essais/poids.tscn -- [jardin]


func _ready() -> void:
	seed(3)
	Partie.efface()
	Meteo.forcee = "soleil"
	Heure.choix = "or"
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.finesse.fige()
	salon.regle_qualite(0)
	if "jardin" in OS.get_cmdline_user_args():
		salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	for i in 20:
		await get_tree().process_frame
	var l := []
	_fouille("res://", l)
	for v: Viewport in get_tree().root.find_children("*", "SubViewport", true, false):
		l.append([v.size.x * v.size.y * 8 / 1e6, v.size, "vue", str(v.get_path()).right(60)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var total := 0.0
	for x: Array in l:
		total += x[0]
	print("images retrouvées : %.0f Mo en %d" % [total, l.size()])
	for x: Array in l.slice(0, 40):
		print("%6.1f Mo %-14s %-10s %s" % x)
	for q: Array in [["tout", 5], ["images", 3], ["formes", 4]]:
		print("%s : %.0f Mo" % [q[0], RenderingServer.get_rendering_info(q[1]) / 1e6])
	get_tree().quit()


func _fouille(d: String, l: Array) -> void:
	for f in DirAccess.get_files_at(d):
		var c := d.path_join(f).trim_suffix(".import")
		if not f.ends_with(".import") or not ResourceLoader.has_cached(c):
			continue
		var t := load(c) as Texture2D
		if t:
			var i := t.get_image()
			var g: int = i.get_format()
			l.append([i.get_data_size() / 1e6, t.get_size(), "f%d" % g, c.trim_prefix("res://")])
	for f in DirAccess.get_directories_at(d):
		if f not in ["android", "atelier", ".godot", "essais"]:
			_fouille(d.path_join(f), l)
