class_name Lecture
extends RefCounted
## Pour les essais : les textes dont on ne voit pas tout.


static func coupes(ui: Node, deja: Dictionary) -> void:
	for l: Label in ui.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.is_queued_for_deletion() or l.text == "":
			continue
		var trop := l.get_line_count() > l.get_visible_line_count()
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var police := l.get_theme_font("font")
			var gros := l.get_theme_font_size("font_size")
			var long := 0.0
			for q in l.text.split("\n"):
				long = maxf(long, police.get_string_size(q, 0, -1, gros).x)
			trop = l.clip_text and long > l.size.x + 1.0
		if trop:
			deja[l.text.left(90).replace("\n", " / ")] = l.size
