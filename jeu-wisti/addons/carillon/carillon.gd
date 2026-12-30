@tool
extends EditorPlugin
## Ajoute à l'application Android le petit module des notifications (atelier/carillon).

var _module := Module.new()


func _enter_tree() -> void:
	add_export_plugin(_module)


func _exit_tree() -> void:
	remove_export_plugin(_module)


class Module:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "Carillon"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_p: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["res://addons/carillon/carillon.aar"])
