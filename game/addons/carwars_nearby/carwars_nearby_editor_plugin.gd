## Editor plugin entry (ADR 0014 item 1): registers the Android export plugin that injects the
## `CarWarsNearby` AAR. Editor-only; the game reaches the plugin through `AndroidBridge`.
@tool
extends EditorPlugin

var _export_plugin: EditorExportPlugin = null


func _enter_tree() -> void:
	_export_plugin = (load("res://addons/carwars_nearby/carwars_nearby_export_plugin.gd")
			as GDScript).new() as EditorExportPlugin
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
