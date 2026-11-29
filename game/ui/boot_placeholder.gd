## Boot placeholder (T-001): the main scene until the Title menu exists (T-019).
## Shows the translated title and the running engine version. No public API.
extends Control

@onready var _title: Label = $Center/Box/Title
@onready var _subtitle: Label = $Center/Box/Subtitle


func _ready() -> void:
	_title.text = tr("BOOT_TITLE")
	var info: Dictionary = Engine.get_version_info()
	_subtitle.text = "%s — Godot %s" % [tr("BOOT_SUBTITLE"), info.get("string", "?")]
