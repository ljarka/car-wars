## Multi-weapon loadout (Vigilante 8, ADR 0015): permanent built-in infinite Machine Gun + up to 3
## secondary weapons (stack ammo, cycle, 4th replaces active) + Slot 2 Special charges.
## Public: `slot`, `standard_id`, `standard_ammo`, `special_charges`, `special_max_charges`,
## `inventory`, `active_index`, `setup`, `teardown`, `equip_standard`, `cycle_inventory`,
## `add_charges`, `reset_round`, `is_infinite_active`, `pod_node`, `mg_pod_node`, `step_fire`,
## `consume_special`, signal `loadout_changed(slot, standard_id, standard_ammo, special_charges)`.
class_name WeaponLoadout
extends Node

signal loadout_changed(slot: int, standard_id: int, standard_ammo: int, special_charges: int)

var slot: int = 0
var standard_id: int = WeaponRegistry.DEFAULT_WEAPON
var standard_ammo: int = 0
var special_charges: int = 0
var special_max_charges: int = 1
## Carried secondary weapons: `[{"id": int, "ammo": int}, ...]` (max `weapons.inventory_slots`).
var inventory: Array[Dictionary] = []
## Index into `inventory`, or `-1` when the infinite default Machine Gun is active.
var active_index: int = -1

var _car: ChassisPhysics = null
var _weapon: WeaponBase = null
var _cooldown_s: float = 0.0
var _mg_pod_node: Node3D = null
var _mg_is_builtin: bool = false
var _pod_node: Node3D = null
var _pod_weapon_id: int = WeaponRegistry.NONE
var _active: bool = false
var _auth: Node = null
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()


func setup(car: ChassisPhysics, p_slot: int, p_special_max: int = 1, authority: Node = null) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_car = car
	slot = p_slot
	special_max_charges = maxi(1, p_special_max)
	special_charges = 0
	inventory.clear()
	active_index = -1
	_apply_active(true)
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)
	_active = true
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)


func teardown() -> void:
	if not _active:
		return
	_active = false
	_clear_pod_mesh()
	if _auth != null and is_instance_valid(_auth):
		if _writer_cb.is_valid():
			_auth.unregister_snapshot_writer(_writer_cb)
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
	_car = null
	_weapon = null
	_auth = null


func _exit_tree() -> void:
	teardown()


func is_infinite_active() -> bool:
	return WeaponRegistry.is_infinite(standard_id)


func reset_round() -> void:
	if _auth == null or not _auth.require(&"equip_standard"):
		return
	special_charges = 0
	inventory.clear()
	active_index = -1
	_apply_active(true)
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)


## Picks up or selects a weapon (NONE clears to MG; owned stacks ammo; 4th replaces active slot).
func equip_standard(weapon_id: int) -> void:
	if _auth == null or not _auth.require(&"equip_standard"):
		return
	if weapon_id == WeaponRegistry.NONE:
		inventory.clear()
		active_index = -1
		_apply_active(true)
	elif WeaponRegistry.is_infinite(weapon_id):
		active_index = -1
		_apply_active(true)
	else:
		var wpn: WeaponBase = WeaponRegistry.create(weapon_id)
		if wpn == null:
			return
		var crate_ammo: int = maxi(1, wpn.max_ammo())
		var stack_cap: int = mini(255, crate_ammo * maxi(1, Tuning.get_int("weapons.ammo_stack_mult")))
		var existing: int = _find_in_inventory(weapon_id)
		var max_slots: int = clampi(Tuning.get_int("weapons.inventory_slots"), 1, SnapshotState.INV_SLOTS)
		if existing >= 0:
			var cur_ammo: int = standard_ammo if existing == active_index else int(inventory[existing]["ammo"])
			inventory[existing]["ammo"] = mini(cur_ammo + crate_ammo, stack_cap)
			if active_index < 0:
				active_index = existing
			_apply_active(false)
		elif inventory.size() < max_slots:
			inventory.append({"id": weapon_id, "ammo": mini(crate_ammo, stack_cap)})
			active_index = inventory.size() - 1
			_apply_active(true)
		else:
			var replace_idx: int = active_index if active_index >= 0 and active_index < inventory.size() else 0
			inventory[replace_idx] = {"id": weapon_id, "ammo": mini(crate_ammo, stack_cap)}
			active_index = replace_idx
			_apply_active(true)
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)


## Cycles active weapon through carried secondary weapons and the default Machine Gun.
func cycle_inventory(steps: int = 1) -> void:
	if _auth == null or not _auth.require(&"equip_standard"):
		return
	if inventory.is_empty() or steps == 0:
		return
	var total: int = inventory.size() + 1  # secondary slots 0..n-1 + default MG at position n
	var pos: int = active_index if active_index >= 0 else inventory.size()
	pos = posmod(pos + steps, total)
	active_index = pos if pos < inventory.size() else -1
	_apply_active(true)
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)


## Slot 2: Golden Crate refills Special charges up to `special_max_charges`.
func add_charges(amount: int) -> void:
	if _auth == null or not _auth.require(&"add_charges"):
		return
	special_charges = clampi(special_charges + amount, 0, special_max_charges)
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)


## Authority-only tick for Slot 1 fire button. Returns true if a shot fired.
func step_fire(fire_held: bool, sim_delta: float, ctx: Dictionary) -> bool:
	if _auth == null or not _auth.is_authority:
		return false
	if _cooldown_s > 0.0:
		_cooldown_s = maxf(0.0, _cooldown_s - sim_delta)
	var infinite: bool = is_infinite_active()
	if not fire_held or _weapon == null or _cooldown_s > 0.0:
		return false
	if not infinite and standard_ammo <= 0:
		return false
	if not ctx.has("authority"):
		ctx["authority"] = _auth
	if not _weapon.try_fire(ctx):
		return false
	_cooldown_s = _weapon.cooldown_s()
	if not infinite:
		standard_ammo -= 1
		if active_index >= 0 and active_index < inventory.size():
			inventory[active_index]["ammo"] = standard_ammo
		if standard_ammo <= 0:
			if active_index >= 0 and active_index < inventory.size():
				inventory.remove_at(active_index)
			active_index = (active_index % inventory.size()) if not inventory.is_empty() else -1
			_apply_active(true)
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)
	return true


## Authority-only Slot 2 trigger (Special implementations land in T-013/T-014).
func consume_special(presses: int) -> bool:
	if _auth == null or not _auth.is_authority or presses <= 0:
		return false
	if special_charges <= 0:
		_auth.emit(&"special_denied", {"player_slot": slot})
		return false
	special_charges -= 1
	loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)
	return true


func pod_node() -> Node3D:
	return _mg_pod_node if WeaponRegistry.is_infinite(standard_id) else _pod_node


func mg_pod_node() -> Node3D:
	return _mg_pod_node


func _find_in_inventory(weapon_id: int) -> int:
	for i: int in inventory.size():
		if int(inventory[i]["id"]) == weapon_id:
			return i
	return -1


func _apply_active(reset_cd: bool) -> void:
	if active_index >= 0 and active_index < inventory.size():
		var entry: Dictionary = inventory[active_index]
		var target_id: int = int(entry["id"])
		standard_ammo = int(entry["ammo"])
		if target_id != standard_id or _weapon == null:
			standard_id = target_id
			_weapon = WeaponRegistry.create(standard_id)
	else:
		active_index = -1
		standard_ammo = 0
		if standard_id != WeaponRegistry.DEFAULT_WEAPON or _weapon == null:
			standard_id = WeaponRegistry.DEFAULT_WEAPON
			_weapon = WeaponRegistry.create(standard_id)
	if reset_cd:
		_cooldown_s = 0.0
	_sync_pod_mesh()


func _sync_pod_mesh() -> void:
	if (_mg_pod_node == null or not is_instance_valid(_mg_pod_node)) and _car != null and is_instance_valid(_car):
		_mg_pod_node = _car.find_child("builtin_mg", true, false) as Node3D
		_mg_is_builtin = _mg_pod_node != null
		if not _mg_is_builtin:
			var mg_m: Node3D = _car.get_node_or_null(WeaponRegistry.mount_name(WeaponRegistry.DEFAULT_WEAPON)) as Node3D
			var mg_w: WeaponBase = WeaponRegistry.create(WeaponRegistry.DEFAULT_WEAPON) if mg_m != null else null
			if mg_w != null:
				_mg_pod_node = mg_w.build_pod_mesh()
				mg_m.add_child(_mg_pod_node)
	var sec_id: int = WeaponRegistry.NONE if WeaponRegistry.is_infinite(standard_id) else standard_id
	if sec_id == _pod_weapon_id:
		return
	if _pod_node != null and is_instance_valid(_pod_node):
		_pod_node.queue_free()
	_pod_node = null
	_pod_weapon_id = sec_id
	if _car == null or not is_instance_valid(_car) or sec_id == WeaponRegistry.NONE:
		return
	var mount: Node3D = _car.get_node_or_null(WeaponRegistry.mount_name(sec_id)) as Node3D
	var wpn: WeaponBase = (_weapon if (_weapon != null and _weapon.weapon_id == sec_id)
		else WeaponRegistry.create(sec_id)) if mount != null else null
	if wpn == null:
		return
	_pod_node = wpn.build_pod_mesh()
	mount.add_child(_pod_node)
	var spinner: PodSpinner = _pod_node.get_node_or_null("Spinner") as PodSpinner
	if spinner != null:
		spinner.setup(_auth, slot, sec_id)


func _clear_pod_mesh() -> void:
	if _pod_node != null and is_instance_valid(_pod_node):
		_pod_node.queue_free()
	if not _mg_is_builtin and _mg_pod_node != null and is_instance_valid(_mg_pod_node):
		_mg_pod_node.queue_free()
	_pod_node = null
	_mg_pod_node = null
	_mg_is_builtin = false
	_pod_weapon_id = WeaponRegistry.NONE


func _write_snapshot(state: SnapshotState) -> void:
	if slot < 0 or slot >= state.cars.size():
		return
	var c: SnapshotState.Car = state.cars[slot]
	c.standard_weapon_id = clampi(standard_id, 0, 255)
	c.standard_ammo = clampi(standard_ammo, 0, 255)
	c.special_ammo = clampi(special_charges, 0, 255)
	for i: int in SnapshotState.INV_SLOTS:
		if i < inventory.size():
			c.inv_weapon_ids[i] = clampi(int(inventory[i]["id"]), 0, 255)
			c.inv_ammos[i] = clampi(int(inventory[i]["ammo"]), 0, 255)
		else:
			c.inv_weapon_ids[i] = 0
			c.inv_ammos[i] = 0


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest == null or slot < 0 or slot >= newest.cars.size():
		return
	var c: SnapshotState.Car = newest.cars[slot]
	var new_inv: Array[Dictionary] = []
	for i: int in SnapshotState.INV_SLOTS:
		var wid: int = c.inv_weapon_ids[i] if i < c.inv_weapon_ids.size() else 0
		var wam: int = c.inv_ammos[i] if i < c.inv_ammos.size() else 0
		if wid != WeaponRegistry.NONE:
			new_inv.append({"id": wid, "ammo": wam})
	var changed: bool = c.standard_weapon_id != standard_id \
		or c.standard_ammo != standard_ammo or c.special_ammo != special_charges \
		or new_inv != inventory
	inventory = new_inv
	standard_id = c.standard_weapon_id
	standard_ammo = c.standard_ammo
	special_charges = c.special_ammo
	active_index = _find_in_inventory(standard_id)
	_sync_pod_mesh()
	if changed:
		loadout_changed.emit(slot, standard_id, standard_ammo, special_charges)
