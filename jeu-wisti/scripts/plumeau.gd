class_name Plumeau
## Neuf plumes au bout d'une ficelle.


static func fait(ou: Node3D) -> void:
	var couleurs := [Color(0.90, 0.32, 0.20), Color(0.95, 0.66, 0.18), Color(0.22, 0.52, 0.60)]
	for i in 9:
		var p := QuadMesh.new()
		p.size = Vector2(0.026, 0.13)
		p.center_offset = Vector3(0, -0.065, 0)
		var m := StandardMaterial3D.new()
		m.albedo_color = couleurs[i % 3]
		m.albedo_texture = _plume()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		m.emission_enabled = true
		m.emission = couleurs[i % 3] * 0.45
		var mi := MeshInstance3D.new()
		mi.mesh = p
		mi.material_override = m
		mi.rotation = Vector3(randf_range(-0.6, 0.6), i * TAU / 9.0, randf_range(0.15, 0.6))
		ou.add_child(mi)
	var fil := CylinderMesh.new()
	fil.top_radius = 0.0012
	fil.bottom_radius = 0.0012
	fil.height = 1.4
	var f := MeshInstance3D.new()
	f.mesh = fil
	f.position.y = 0.70
	var ficelle := StandardMaterial3D.new()
	ficelle.albedo_color = Color(0.9, 0.86, 0.78)
	f.material_override = ficelle
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ou.add_child(f)


static func _plume() -> ImageTexture:
	var im := Image.create(32, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 32:
			var v := y / 127.0
			var u := absf(x / 31.0 * 2.0 - 1.0)
			var large := pow(sin(PI * pow(v, 0.75)), 0.7) * 0.95
			var barbe := 0.10 * sin((v * 60.0 + u * 7.0) * 2.0)
			var ok := u < large + barbe or u < 0.07
			var g := 0.7 + 0.3 * sin((v * 70.0 + u * 9.0) * 2.0)
			im.set_pixel(x, y, Color(g, g, g, 1.0 if ok else 0.0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
