extends Node3D
## La pièce toute seule, à l'heure et sous l'angle qu'on veut.
## -- dossier plan heure [vue ...]    plan : « vide » ou un fichier .json ; vue : x,y,z,x,y,z[,ouverture]
var piece: Piece


func _ready() -> void:
	var q := OS.get_cmdline_user_args()
	Heure.choix = q[2]
	piece = Piece.new()
	add_child(piece)
	var plan := Foyer.piece_vide()
	if q[1] != "vide":
		plan = JSON.parse_string(FileAccess.get_file_as_string(q[1]))
	piece.habite(plan)
	var c := Camera3D.new()
	add_child(c)
	c.make_current()
	var vues := q.slice(3)
	if vues.is_empty():
		vues = ["0.3,1.5,2.5,-0.2,0.7,-1.0,70"]
	await piece.rayons.finie
	for i in vues.size():
		var n := vues[i].split_floats(",")
		c.fov = n[6] if n.size() > 6 else 60.0
		c.look_at_from_position(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), Vector3.UP)
		piece.salle.regarde_de(c.position)
		piece.salle.montre_le_rebord(n[1] > piece.salle.haut)
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/salle_%s_%d.png" % [q[0], q[2], i])
	get_tree().quit()
