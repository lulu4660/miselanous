extends Node
## Où est son museau, dans chaque posture, la tête plus ou moins penchée ? (repère du chat, m)


func _ready() -> void:
	Partie.efface()
	Foyer.depart = Foyer.salon_d_avant()
	var s: Node3D = load("res://salon.tscn").instantiate()
	add_child(s)
	s.set_process(false)
	s.duo.process_mode = PROCESS_MODE_DISABLED
	s.duo.autre().process_mode = PROCESS_MODE_DISABLED
	var c: Chat = s.chat
	c.automatique = false
	for nom in ["joue", "tapi", "renifle"]:
		c.position = Vector3(-0.6, 0, 0.6)
		c.allure.pose_net(nom, c.position, 0.0)
		c.etat = nom
		for p in [0.0, 0.5, 1.0]:
			c.allure.prise.penche = p
			c._regard_libre = c.position + Vector3(0, 0.25, 3)
			c._t_regard = 9.0
			for i in 60:
				await get_tree().process_frame
			var m := c.to_local(c._pres("tete", Vector3(0, -0.03, 0.10)))
			var t := c.to_local(c._os("tete"))
			var po := (
				c.to_local(c._os("dos4")) if c.squelette.find_bone("dos4") >= 0 else Vector3.ZERO
			)
			print(
				(
					"%-8s %.1f museau %s crâne %s dos %s"
					% [nom, p, m.snappedf(0.01), t.snappedf(0.01), po.snappedf(0.01)]
				)
			)
	get_tree().quit()
