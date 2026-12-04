## T-022: the discovered-hosts list widget of the 2P Wireless screen. Rebuilds one button per
## `HostFinder` entry (Nearby + LAN deduped) and emits `join_requested(entry)`; `NetSpike` owns
## the actual join. Kept separate so `net_spike.gd` stays under the 300-line cap (ADR 0008).
class_name NetHostList
extends VBoxContainer

signal join_requested(entry: Dictionary)


func rebuild(hosts: Array[Dictionary]) -> void:
	for child: Node in get_children():
		child.queue_free()
	if hosts.is_empty():
		var empty := Label.new()
		empty.text = tr("NET_NO_HOSTS_YET")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 22)
		add_child(empty)
		return
	for entry: Dictionary in hosts:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 68)
		btn.add_theme_font_size_override("font_size", 28)
		btn.text = "%s  [%s]" % [str(entry["name"]), HostFinder.badge_for(entry)]
		btn.pressed.connect(func() -> void: join_requested.emit(entry))
		add_child(btn)
