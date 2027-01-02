extends Node3D
## La courbe de l'écran, mesurée : ce qu'il montre pour chaque lumière, et la courbe inverse que
## prend la robe des chats (chat_peint.gdshaderinc, avant_ecran). godot … essais/rampe.tscn

const N := 64


func _ready() -> void:
	var l := Lumieres.new()
	var env: Environment = l.get("_env")
	if env == null:
		add_child(l)
		env = l.get("_env")
	env = env.duplicate()
	env.glow_enabled = false
	env.tonemap_exposure = float(OS.get_environment("POSE")) if OS.has_environment("POSE") else 1.06
	env.background_mode = Environment.BG_COLOR
	l.queue_free()
	var v := SubViewport.new()
	v.size = Vector2i(N * 4, 4)
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.position.z = 2.0
	cam.environment = env
	v.add_child(cam)
	var q := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(N, 1)
	q.mesh = m
	var s := ShaderMaterial.new()
	s.shader = Shader.new()
	s.shader.code = (
		"shader_type spatial;render_mode unshaded;void fragment(){"
		+ "ALBEDO=vec3(exp(mix(log(0.0003),log(8.0),(floor(UV.x*%d.0)+0.5)/%d.0)));}" % [N, N]
	)
	q.material_override = s
	v.add_child(q)
	for i in 6:
		await get_tree().process_frame
	var im := v.get_texture().get_image()
	for i in N:
		var c := im.get_pixel(i * 4 + 2, 2).srgb_to_linear()
		var x := exp(lerpf(log(0.0003), log(8.0), (i + 0.5) / N))
		print("R %.6f %.6f %.6f %.6f" % [x, c.r, c.g, c.b])
	get_tree().quit()
