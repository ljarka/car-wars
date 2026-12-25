## Vehicle packs in a 2P session (T-027c, ADR 0023 item 6), a child of `MatchSession` (`packs`).
## Owns the local car's `pack_spec`, the opponent's transient car (`PeerPack`) and the background
## download of the opponent's pack from the vehicle library. The match never waits for it: until
## the same pack is installed, `peer_vehicle` answers the transient car, whose physics are equal.
## Never downloads over a pack this phone drives itself or has in a newer version, and never
## installs during a match (`pause` / `resume`): loading a model would stall the link.
## Public: signals `state_changed()`, `progress_changed()`; `State`, `state`, `progress` (0..1),
## `local_spec`, `library`, `packs_root`; `playable(car) -> String` (static), `set_local(car) ->
## bool` (spec changed), `accept_peer(car, raw_spec) -> bool` (false = malformed),
## `peer_vehicle(wire_car) -> String`, `localize(match_start, is_host) -> Dictionary`,
## `percent() -> int`, `hashes(match_start, is_host) -> PackedStringArray` ([Host, Guest]; empty = two roster cars),
## `matches(match_start, is_host) -> bool`, `pause()`, `resume()`, `teardown()`.
class_name LobbyPackSync
extends Node

signal state_changed()
signal progress_changed()

enum State { NONE, DOWNLOADING, READY, FALLBACK }

const PEER_DOWNLOADS: String = "peer"

var state: State = State.NONE
var progress: float = 0.0
var local_spec: Dictionary = {}
var library: VehicleLibrary = null
var packs_root: String = PackLoader.PACKS_DIR

var _peer_spec: Dictionary = {}
## `pack.<id>@peer` while the opponent drives a pack.
var _peer_alias: String = ""
var _paused: bool = false


## `car`, or a roster car when it is a pack that is no longer installed.
static func playable(car: String) -> String:
	if car.begins_with(PackManifest.ID_PREFIX) and PeerPack.spec_of(car).is_empty():
		return VehicleRegistry.CRUSHER
	return car


func set_local(car: String) -> bool:
	var spec: Dictionary = PeerPack.spec_of(car)
	if spec == local_spec:
		return false
	local_spec = spec
	_update_download()
	return true


func accept_peer(car: String, raw_spec: Variant) -> bool:
	if not car.begins_with(PackManifest.ID_PREFIX):
		_clear_peer()
		return true
	if not _peer_alias.is_empty() and raw_spec is Dictionary and raw_spec == _peer_spec:
		return true
	_clear_peer()
	var alias: String = PeerPack.register(raw_spec)
	if alias.is_empty():
		return false
	_peer_alias = alias
	_peer_spec = raw_spec
	if _peer_id() != car:
		_clear_peer()
		return false
	_update_download()
	return true


## The registered car to show and drive for the opponent's `wire_car`.
func peer_vehicle(wire_car: String) -> String:
	if _peer_alias.is_empty() or wire_car != _peer_id():
		return wire_car
	return wire_car if _installed() else _peer_alias


func localize(match_start: Dictionary, is_host: bool) -> Dictionary:
	var out: Dictionary = match_start.duplicate(true)
	var key: String = "guest_car" if is_host else "host_car"
	out[key] = peer_vehicle(str(out[key]))
	return out


func hashes(match_start: Dictionary, is_host: bool) -> PackedStringArray:
	var here: Dictionary = localize(match_start, is_host)
	var host_hash: String = PeerPack.sim_hash(str(here["host_car"]))
	var guest_hash: String = PeerPack.sim_hash(str(here["guest_car"]))
	if host_hash.is_empty() and guest_hash.is_empty():
		return PackedStringArray()
	return PackedStringArray([host_hash, guest_hash])


func matches(match_start: Dictionary, is_host: bool) -> bool:
	var here: Dictionary = localize(match_start, is_host)
	for key: String in ["host_car", "guest_car"]:
		var car: String = str(here[key])
		if car.begins_with(PackManifest.ID_PREFIX) and not VehicleRegistry.is_pack(car):
			return false
	return PackedStringArray(match_start.get("pack_hash", [])) == hashes(match_start, is_host)


func pause() -> void:
	_paused = true
	_cancel()


func resume() -> void:
	_paused = false
	_update_download()


func teardown() -> void:
	_paused = true
	if library != null:
		library.cancel()
	# Cars of a battle freed in this frame may still read their physics until it ends.
	if not _peer_alias.is_empty():
		PackLoader.unload.call_deferred(_peer_alias)
	_peer_alias = ""
	_peer_spec = {}
	state = State.NONE


func _peer_id() -> String:
	return _peer_alias.trim_suffix(PackManifest.PEER_SUFFIX)


func _clear_peer() -> void:
	_cancel()
	if not _peer_alias.is_empty():
		PackLoader.unload(_peer_alias)
	_peer_alias = ""
	_peer_spec = {}
	_set_state(State.NONE)


## Is the opponent's exact pack installed here (same zip, or same version when one side has no
## stored checksum) with the same physics?
func _installed() -> bool:
	var vid: String = _peer_id()
	var dir: String = packs_root.path_join(str(_peer_spec["id"]))
	if not VehicleRegistry.is_pack(vid) or not DirAccess.dir_exists_absolute(dir):
		return false
	if PeerPack.sim_hash(vid) != PeerPack.sim_hash(_peer_alias):
		return false
	var have: String = PackInstaller.installed_sha256(dir)
	var want: String = str(_peer_spec["sha256"]).to_lower()
	if have.is_empty() or want.is_empty():
		return VehicleRegistry.pack_manifest(vid).version == int(_peer_spec["version"])
	return have == want


func _may_download() -> bool:
	var id: String = str(_peer_spec["id"])
	return str(local_spec.get("id", "")) != id \
		and PackInstaller.installed_version(id, packs_root) <= int(_peer_spec["version"])


func _update_download() -> void:
	if _peer_alias.is_empty():
		return
	if _installed():
		_cancel()
		_set_state(State.READY)
	elif _paused or not _may_download():
		_cancel()
		_set_state(State.FALLBACK)
	elif state != State.DOWNLOADING:
		_ensure_library()
		progress = 0.0
		_set_state(State.DOWNLOADING)
		library.fetch_catalog()


func _cancel() -> void:
	if state != State.DOWNLOADING:
		return
	_set_state(State.FALLBACK)
	library.cancel()


func _ensure_library() -> void:
	if library == null:
		library = VehicleLibrary.new()
		library.packs_root = packs_root
		library.download_dir = VehicleLibrary.DOWNLOAD_DIR.path_join(PEER_DOWNLOADS)
	if library.get_parent() == null:
		add_child(library)
	if not library.catalog_loaded.is_connected(_on_catalog_loaded):
		library.catalog_loaded.connect(_on_catalog_loaded)
		library.install_progress.connect(_on_install_progress)
		library.install_finished.connect(_on_install_finished)


func _on_catalog_loaded(error: String) -> void:
	if state != State.DOWNLOADING:
		return
	var e: Dictionary = library.entry(str(_peer_spec["id"])) if error.is_empty() else {}
	var want: String = str(_peer_spec["sha256"]).to_lower()
	var same: bool = not e.is_empty() and int(e["version"]) == int(_peer_spec["version"]) \
		and (want.is_empty() or str(e["sha256"]) == want)
	if not same:
		_fail(error if not error.is_empty() else "not in the library")
	elif not library.install(e) and state == State.DOWNLOADING:
		_fail("cannot start")


func _on_install_progress(id: String, fraction: float) -> void:
	if state != State.DOWNLOADING or id != str(_peer_spec["id"]):
		return
	var before: int = percent()
	progress = fraction
	if percent() != before:
		progress_changed.emit()


func percent() -> int:
	return roundi(progress * 100.0)


func _on_install_finished(id: String, problems: PackedStringArray) -> void:
	if state != State.DOWNLOADING or id != str(_peer_spec["id"]):
		return
	if _installed():
		_set_state(State.READY)
	else:
		_fail("; ".join(problems))


func _fail(reason: String) -> void:
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "peer_pack_fallback id=%s %s" % [_peer_id(), reason])
	_set_state(State.FALLBACK)


func _set_state(next: State) -> void:
	if state == next:
		return
	state = next
	state_changed.emit()
