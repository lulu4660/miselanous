extends SceneTree
## Lit à voix haute ce qu'ils feraient sans toi, et les nouvelles qu'ils enverraient.
## godot --headless --path . -s essais/lit_vie.gd


func _init() -> void:
	Foyer.depart = Foyer.salon_d_avant()
	var p := Partie.new()
	p.affaires.souris = 1
	p.foyer.perce_la_chatiere()
	var t0 := 1.7988e9
	for quand in [t0]:
		for e in Chronique.new(p, true).ecrit(quand, quand + 2.0 * 86400.0):
			print(Chronique.quand_dit(e.quand, quand + 2.0 * 86400.0), " | ", e.note, " ", e.mots)
		print("--")
		for n in Nouvelles.a_venir(p, true, quand):
			print(
				snappedf((n.quand - quand) / 3600.0, 0.1),
				" h (",
				snappedf(Chronique.heure(n.quand), 0.1),
				") ",
				n.titre,
				" : ",
				n.mots
			)
	var temps := {}
	for h in 24 * 365:
		var g: String = Meteo.a(t0 + h * 3600.0).genre
		temps[g] = int(temps.get(g, 0)) + 1
	print(temps)
	quit()
