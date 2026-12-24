extends Node
## Coût de chaque réglage :
## godot --path . --rendering-method mobile --resolution 216x468 res://essais/mesure.tscn
## Rendu logiciel ici : seuls les rapports entre lignes comptent.

const IMAGES := 2
var salon: Node3D


func _ready() -> void:
	Engine.max_fps = 0
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false  # sans la scène des retrouvailles
	salon.chat.place(Vector3.ZERO, 0.35)
	salon.chat.automatique = false  # immobile, pour comparer deux versions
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


func _images(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
