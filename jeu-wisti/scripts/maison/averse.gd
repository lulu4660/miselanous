class_name Averse
extends Node3D
## La pluie et la neige autour de nous, et les ronds que font les gouttes par terre. Tout est
## dessiné par shaders/temps/averse.gdshader ; ici, on choisit seulement ce qu'il faut montrer.

enum { PLUIE, NEIGE, RONDS }

const COMBIEN := {PLUIE: 1500, NEIGE: 1100, RONDS: 120}

var _l := {}


## bornes : le jardin (x0, z0, x1, z1), pour les ronds ; rien : pas de ronds.
func _init(bornes := Vector4.ZERO) -> void:
	name = "Averse"
	for quoi: int in COMBIEN:
		if quoi == RONDS and bornes == Vector4.ZERO:
			continue
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/temps/averse.gdshader")
		m.set_shader_parameter("quoi", quoi)
		m.set_shader_parameter("bornes", bornes)
		m.render_priority = Robe.DERNIER
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = COMBIEN[quoi]
		var g := RandomNumberGenerator.new()
		g.seed = 5 + quoi
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), g.randf()))
		mm.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 12, 80))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_l[quoi] = n


## temps : ciel couvert, pluie, neige qui tombe, neige par terre.
func montre(temps: Vector4) -> void:
	for quoi: int in _l:
		_l[quoi].visible = (temps.z if quoi == NEIGE else temps.y) > 0.02
