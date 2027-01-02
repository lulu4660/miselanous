extends Node3D
## Pour regarder le quartier sans le jeu : -- dossier vue…
## vue : un nom de VUES, ou x,y,z,vers_x,vers_y,vers_z

const VUES := {
	"a": [Vector3(-3, .9, 13.4), Vector3(-3.6, .7, 8)],
	"b": [Vector3(-13.4, 1.0, 10.9), Vector3(-8, .8, 12.2)],
	"c": [Vector3(-9, 1, 8.2), Vector3(-9.4, 1, 2)],
	"d": [Vector3(4.4, 1.1, 2.4), Vector3(10, .9, 1.2)],
	"e": [Vector3(-5, 1, -5), Vector3(-10, .2, -9.6)],
	"f": [Vector3(9.5, 1.1, -7), Vector3(15, 1, -11)],
	"g": [Vector3(-1.8, 1.2, -6.2), Vector3(3, .5, -11)],
	"h": [Vector3(0, 26, 24), Vector3(0, 0, 1.5)],
	"i": [Vector3(6.4, 1.0, 10.6), Vector3(0, .8, 11.6)],
	"j": [Vector3(-2.5, 0.9, 2.8), Vector3(-9.5, .8, 1.5)],
	"k": [Vector3(13.6, 1.0, 5.8), Vector3(14.6, .8, -2)],
	"l": [Vector3(-13.6, .9, 4.2), Vector3(-12.8, .6, -4)],
}


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Heure.choix = OS.get_environment("HEURE")  # matin, jour, or, soir ou nuit
	Meteo.forcee = OS.get_environment("CIEL")  # pluie, neige, brouillard…
	add_child(Ciel.new(self))
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var l := Lumieres.new()
	add_child(l)
	for n in l.get_children():
		if n is Node3D:
			n.visible = false
	var q := Quartier.new()
	add_child(q)
	var c := Camera3D.new()
	c.fov = 52.0
	c.far = 90.0
	add_child(c)
	c.make_current()
	var wisti: Chat
	for nom in a.slice(1):
		if nom.begins_with("wisti="):  # x, z, cap, posture
			var g := nom.trim_prefix("wisti=").split(",")
			if wisti == null:
				wisti = Chat.new()
				add_child(wisti)
				wisti.automatique = false
				wisti.camera = c
				q.reflets(wisti)
				var h := Harnais.new(wisti)
				wisti.squelette.add_child(h)
				h.porte(true)
			wisti.va(g[3])
			wisti.place(Vector3(float(g[0]), 0, float(g[1])), float(g[2]))
			for i in 40:
				wisti._process(1.0 / 60.0)
			continue
		var v: Array = VUES.get(nom, [])
		if v.is_empty():
			var f := nom.split_floats(",")
			v = [Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[5])]
		c.look_at_from_position(v[0], v[1])
		for i in 4:
			if wisti:
				q.eclaire(wisti)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a[0], nom])
	get_tree().quit()
