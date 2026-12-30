extends Node
## Coût de chaque réglage :
## godot --path . --rendering-method mobile --resolution 216x468 res://essais/mesure.tscn
## Rendu logiciel ici : seuls les rapports entre lignes comptent.
## Avec « -- dehors » : la même mesure pendant la balade.

const IMAGES := 2
var salon: Node3D


func _ready() -> void:
	Engine.max_fps = 0
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false  # sans la scène des retrouvailles
	salon.chat.place(Vector3.ZERO, 0.35)
	salon.chat.automatique = false  # immobile, pour comparer deux versions
	if "dehors" in OS.get_cmdline_user_args():
		await _dehors()
	await _images(2)
	var essais := {}
	for i in 7:
		essais["étage %d" % i] = func() -> void: salon.regle_qualite(i)
	essais["comme la 0.3.0"] = func() -> void: salon.regle_qualite(5)
	essais["étage 3 sans ombre"] = func() -> void:
		salon.regle_qualite(3)
		salon.chat._maille.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for nom: String in essais:
		essais[nom].call()
		salon.set("_t_images", -1000.0)
		get_viewport().scaling_3d_scale = 1.0
		await _images(1)
		var t := Time.get_ticks_usec()
		await _images(IMAGES)
		printerr("%-22s %6.1f ms" % [nom, (Time.get_ticks_usec() - t) / 1000.0 / IMAGES])
	get_tree().quit()


## Il est mené devant la grande pelouse : c'est la vue la plus chargée.
func _dehors() -> void:
	var t := Trajet.new()
	for k: int in [1, 4, 6]:
		t.vers(PlanQuartier.CROISEMENTS[k])
	salon.part_en_balade(t.complet(), Rencontres.tire())
	while salon.promenade == null or salon.ui.rideau.ferme:
		await get_tree().process_frame
	salon.promenade.rencontres.liste.clear()
	salon.chat.oublie()
	salon.chat.automatique = false
	salon.chat.place(Vector3(-6.2, 0, 8.5), -1.2)
	salon.promenade._filme(0.0)


func _images(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
