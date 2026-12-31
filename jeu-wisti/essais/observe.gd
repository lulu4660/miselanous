extends Node
## Regarde vivre les deux chats, sans rien toucher : ce qu'ils font, combien de temps, dans quel
## ordre. Arguments : minutes, graine, « recit » pour tout lire. AGES="3 6" : chatons.
## À lancer avec --headless --fixed-fps 30.


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var minutes := float(a[0]) if a.size() > 0 else 5.0
	seed(int(a[1]) if a.size() > 1 else 1)
	var bavard := a.size() > 2
	if OS.has_environment("AGES"):
		var l := OS.get_environment("AGES").split(" ")
		Croissance.forces = {wisti = float(l[0]), bibou = float(l[1])}
	Partie.efface()
	Heure.choix = OS.get_environment("HEURE") if OS.has_environment("HEURE") else "or"
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	for c: Chat in salon.duo.chats:
		c._attendu = false
	var temps := [{}, {}]
	var gestes := [{}, {}]
	var avant := ["", ""]
	var geste := ["", ""]
	var heurts := Heurts.new(salon.duo)
	for n in int(minutes * 60 * 30):
		await get_tree().process_frame
		while salon.ui._mots.ouvert():
			salon.ui._mots.passe_tout()
		heurts.releve("%.0f s" % (n / 30.0))
		for k in salon.duo.chats.size():
			var c: Chat = salon.duo.chats[k]
			var quoi := c.etat
			if c.etat == "marche":
				var v := c.allure.vitesse
				quoi = "arrêt" if v < 0.05 else ("marche" if v < 0.9 else "court")
			temps[k][quoi] = temps[k].get(quoi, 0.0) + 1.0 / 30.0
			var g: String = c.allure.gestes._nom if c.allure.gestes.occupe() else ""
			if g != geste[k]:
				geste[k] = g
				if g != "":
					gestes[k][g] = gestes[k].get(g, 0) + 1
			var ici := "%s@%s%s" % [quoi, c.endroit, " (" + c._dernier + ")"]
			if bavard and ici != avant[k] and quoi != "arrêt":
				print("%5.0f %s%-6s %s" % [n / 30.0, "            " if k else "", c.qui, ici])
			avant[k] = ici
	for k in salon.duo.chats.size():
		var tri: Array = temps[k].keys()
		tri.sort_custom(func(x: String, y: String) -> bool: return temps[k][x] > temps[k][y])
		var mots := PackedStringArray()
		for q: String in tri:
			mots.append("%s %d %%" % [q, roundi(temps[k][q] / minutes / 0.6)])
		print("== %s : %s\n   gestes : %s" % [salon.duo.chats[k].qui, " · ".join(mots), gestes[k]])
	heurts.dit()
	get_tree().quit()
