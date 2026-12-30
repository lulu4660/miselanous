extends Node
## Essai de la lumière en direct : l'ancien salon, avec ses meubles en boîtes, comparé à Blender.
var r: Rayons
var dossier := ""
var t0 := 0


func _ready() -> void:
	dossier = OS.get_cmdline_user_args()[0]
	var quoi: String = OS.get_cmdline_user_args()[1]
	r = Rayons.new()
	add_child(r)
	await get_tree().process_frame
	var b := PackedVector4Array()
	var t := PackedVector3Array()
	var boites := [  # milieu, demi-tailles, tour, couleur
		[Vector3(1.55, 0.22, -0.50), Vector3(0.40, 0.22, 0.40), -0.6, Vector3(0.10, 0.30, 0.32)],
		[Vector3(1.82, 0.55, -0.70), Vector3(0.12, 0.35, 0.42), -0.6, Vector3(0.10, 0.30, 0.32)],
		[Vector3(0.62, 0.28, -1.74), Vector3(0.48, 0.27, 0.22), 0.0, Vector3(0.45, 0.26, 0.12)],
		[Vector3(-0.36, 0.215, -1.70), Vector3(0.23, 0.23, 0.10), 0.0, Vector3(0.8, 0.6, 0.3)],
		[Vector3(-2.06, 0.27, -0.60), Vector3(0.30, 0.27, 0.30), 0.0, Vector3(0.5, 0.35, 0.2)],
	]
	for q: Array in boites:
		b.append(Vector4(q[0].x, q[0].y, q[0].z, cos(q[2])))
		b.append(Vector4(q[1].x, q[1].y, q[1].z, sin(q[2])))
		t.append(q[3])
	b.resize(192)
	t.resize(96)
	var v := PackedVector4Array(
		[
			Vector4(0, -0.88, 0.03, 2.12),
			Vector4(0.72, 0.86, 0, 0),
			Vector4(1, 1.0, 0.78, 2.12),
			Vector4(0.71, 0.82, 0, 0)
		]
	)
	v.resize(16)
	var l := PackedVector4Array(
		[
			Vector4(2.05, 1.40, -0.86, 0.05),
			Vector4(0.6586, 0.395, 0.1976, 1),
			Vector4(2.24, 0.678, -1.72, 0.094),
			Vector4(0.139, 0.095, 0.0557, 0),
			Vector4(-0.52, 0.125, -1.28, 0.013),
			Vector4(0.066, 0.030, 0.009, 0)
		]
	)
	l.resize(32)
	var salles := {
		"ciel":
		{
			ciel_haut = Vector3(2.5, 2.85, 3.3),
			ciel_bas = Vector3(2.5, 2.85, 3.3),
			soleil_vaut = Vector3.ZERO,
			lampes_combien = 0
		},
		"matin":
		{
			ciel_haut = Vector3.ZERO,
			ciel_bas = Vector3.ZERO,
			soleil_vaut = Vector3.ONE * 2.86,
			vers_le_soleil = Vector3(-1.0, 0.62, 0.25).normalized(),
			lampes_combien = 0
		},
		"midi":
		{
			ciel_haut = Vector3.ZERO,
			ciel_bas = Vector3.ZERO,
			soleil_vaut = Vector3.ONE * 2.86,
			vers_le_soleil = Vector3(-0.30, 0.95, -0.95).normalized(),
			lampes_combien = 0
		},
		"lampes":
		{
			ciel_haut = Vector3.ZERO,
			ciel_bas = Vector3.ZERO,
			soleil_vaut = Vector3.ZERO,
			lampes_combien = 3
		},
	}
	var d := {
		combien = boites.size(),
		boites = b,
		teintes = t,
		vitres = v,
		vitres_combien = 2,
		lampes = l,
		teinte_sol = Vector3(0.501, 0.249, 0.101),
		teinte_plafond = Vector3(0.85, 0.80, 0.70),
		teinte_murs =
		PackedVector3Array(
			[
				Vector3(0.80, 0.44, 0.22),
				Vector3(0.79, 0.65, 0.51),
				Vector3(0.79, 0.65, 0.51),
				Vector3(0.79, 0.65, 0.51)
			]
		),
		tapis =
		PackedVector4Array(
			[
				Vector4(0, -0.02, 0.9, 0.76),
				Vector4(),
				Vector4(),
				Vector4(),
				Vector4(),
				Vector4(),
				Vector4(),
				Vector4()
			]
		),
		tapis_combien = 1,
		teinte_tapis =
		PackedVector3Array(
			[
				Vector3(0.64, 0.468, 0.32),
				Vector3(),
				Vector3(),
				Vector3(),
				Vector3(),
				Vector3(),
				Vector3(),
				Vector3()
			]
		),
	}
	d.merge(salles[quoi], true)
	r.decrit(d)
	r.relance(false)
	r.finie.connect(_fini.bind(quoi))
	t0 = Time.get_ticks_msec()


func _fini(quoi: String) -> void:
	print("LUMIERE ", quoi, " ", Rayons.PASSES, " passes en ", Time.get_ticks_msec() - t0, " ms")
	await RenderingServer.frame_post_draw
	var im := r.image().get_image()
	print(im.get_format(), " ", im.get_size())
	FileAccess.open(dossier + "/ray_%s.bin" % quoi, FileAccess.WRITE).store_buffer(im.get_data())
	get_tree().quit()
