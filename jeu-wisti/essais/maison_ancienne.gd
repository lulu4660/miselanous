extends SceneTree
## Écrit une partie : le salon meublé d'avant, à l'heure voulue. Pour ouvrir le vrai jeu dedans :
## godot --headless --path . -s essais/maison_ancienne.gd -- nuit


func _init() -> void:
	var foyer: GDScript = load("res://scripts/maison/foyer.gd")
	foyer.depart = foyer.salon_d_avant()
	var p: RefCounted = load("res://scripts/partie.gd").new()
	p.nouveau_jour()
	p.pieces = 345
	p.sait = {bibou = true, maison = true, jardin = true, nouvelles = true, refuge = true}
	var mots := OS.get_cmdline_user_args()
	p.heure = mots[0] if not mots.is_empty() else ""
	p.sauve()
	quit()
