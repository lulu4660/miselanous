extends SceneTree
## Balou, de l'atelier au jeu : godot --headless --path . -s atelier/balou/vers_godot.gd -- dossier
## Sa peau et ses os deviennent prive/balou.scn : un squelette, et sa peau dessus.


func _init() -> void:
	var ici: String = OS.get_cmdline_user_args()[0]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ici + "/balou_os.json"))
	var f := FileAccess.open(ici + "/balou_peau.bin", FileAccess.READ)
	var mailles: Array[Mesh] = []
	for m: Array in d.morceaux:
		var n := int(m[0])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		a[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(m[1]) * 12).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		if mailles.is_empty():
			im.generate_lods(60.0, 25.0, [])
		mailles.append(im.get_mesh())
	var sk := Skeleton3D.new()
	sk.name = "Os"
	var skin := Skin.new()
	for o: Dictionary in d.os:
		var k := sk.add_bone(o.nom)
		var ou := Vector3(o.ou[0], o.ou[1], o.ou[2])
		var p := sk.find_bone(o.parent) if o.parent != "" else -1
		sk.set_bone_parent(k, p)
		sk.set_bone_rest(k, Transform3D(Basis(), ou - (sk.get_bone_global_rest(p).origin if p >= 0 else Vector3.ZERO)))
		sk.reset_bone_pose(k)
		skin.add_named_bind(o.nom, Transform3D(Basis(), -ou))
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.name = ["Peau", "Meches"][i]
		mi.mesh = mailles[i]
		mi.skin = skin
		sk.add_child(mi)
		mi.owner = sk
		mi.skeleton = NodePath("..")
	sk.set_meta("oeil", Vector3(d.oeil[0], d.oeil[1], d.oeil[2]))
	sk.set_meta("rayon", d.rayon)
	sk.set_meta("ouvre", d.ouvre)
	var s := PackedScene.new()
	s.pack(sk)
	print("balou.scn : ", ResourceSaver.save(s, "res://prive/balou.scn", ResourceSaver.FLAG_COMPRESS), " ", d.morceaux)
	quit()
