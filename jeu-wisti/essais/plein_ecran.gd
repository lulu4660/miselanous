class_name PleinEcran
## Pour les essais : la pièce en plein écran, sans l'interface.


static func montre(s: Node3D) -> void:
	s.ui.visible = false
	s.ui.vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.get_viewport().disable_3d = false
	s.camera.reparent(s)
	s.camera.make_current()
