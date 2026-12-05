## Deduplicated 1-tap host list combining Nearby Connections and LAN UDP beacons
## (specs/networking.md §1, T-009). One row per `host_instance_id` with transport badges.
## Public: `hosts` (Array[Dictionary]), `add_nearby(ep, name, id)`, `remove_nearby(ep)`,
## `add_lan(ip, name, id, port)`, `remove_lan(id)`, `clear()`, signal `changed(hosts)`.
class_name HostFinder
extends RefCounted

signal changed(hosts: Array[Dictionary])

var _by_id: Dictionary = {}  # instance_id -> {id, name, nearby_ep, lan_ip, lan_port}


func add_nearby(endpoint_id: String, host_name: String, instance_id: String) -> void:
	var id: String = instance_id if instance_id != "" else endpoint_id
	var entry: Dictionary = _by_id.get(id, _blank(id, host_name))
	entry["name"] = host_name
	entry["nearby_ep"] = endpoint_id
	_by_id[id] = entry
	changed.emit(list())


func remove_nearby(endpoint_id: String) -> void:
	var to_remove: Array[String] = []
	for id: String in _by_id.keys():
		var e: Dictionary = _by_id[id]
		if str(e["nearby_ep"]) == endpoint_id:
			e["nearby_ep"] = ""
			if str(e["lan_ip"]) == "":
				to_remove.append(id)
	for id: String in to_remove:
		_by_id.erase(id)
	changed.emit(list())


func add_lan(ip: String, host_name: String, instance_id: String, port: int) -> void:
	var id: String = instance_id if instance_id != "" else ip
	var entry: Dictionary = _by_id.get(id, _blank(id, host_name))
	entry["name"] = host_name
	entry["lan_ip"] = ip
	entry["lan_port"] = port
	_by_id[id] = entry
	changed.emit(list())


func remove_lan(instance_id: String) -> void:
	if not _by_id.has(instance_id):
		return
	var e: Dictionary = _by_id[instance_id]
	e["lan_ip"] = ""
	if str(e["nearby_ep"]) == "":
		_by_id.erase(instance_id)
	changed.emit(list())


func clear() -> void:
	_by_id.clear()
	changed.emit(list())


func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in _by_id.keys():
		out.append((_by_id[id] as Dictionary).duplicate())
	return out


static func badge_for(entry: Dictionary) -> String:
	var has_n: bool = str(entry.get("nearby_ep", "")) != ""
	var has_l: bool = str(entry.get("lan_ip", "")) != ""
	if has_n and has_l:
		return "Nearby · Wi-Fi"
	return "Nearby" if has_n else "Wi-Fi"


## How to join a merged row (specs/networking.md §1): prefer LAN when both transports are
## available (lower latency, no bandwidth gate); Nearby otherwise. `skip_lan` (LAN join to this Host
## already failed) picks Nearby when the row has it. Empty dict = nothing to join.
static func join_target(entry: Dictionary, skip_lan: bool = false) -> Dictionary:
	var ip: String = str(entry.get("lan_ip", ""))
	var has_nearby: bool = str(entry.get("nearby_ep", "")) != ""
	if ip != "" and not (skip_lan and has_nearby):
		return {"kind": "lan", "ip": ip, "port": int(entry.get("lan_port", LanMatchTransport.DEFAULT_PORT))}
	var ep: String = str(entry.get("nearby_ep", ""))
	if ep != "":
		return {"kind": "nearby", "ep": ep}
	return {}


static func _blank(id: String, host_name: String) -> Dictionary:
	return {"id": id, "name": host_name, "nearby_ep": "", "lan_ip": "", "lan_port": 47778}
