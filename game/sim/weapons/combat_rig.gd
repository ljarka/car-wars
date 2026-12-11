## Per-arena combat coordinator (ADR 0015, T-010): owns per-slot `DamageHull` and `WeaponLoadout`,
## `ProjectilePool`, `ProjectileView`, and `PickupManager`. Runs identically on Solo, Host, and Guest
## (on Guest only snapshot readers and cosmetic presentation run).
## T-012: one `DamageVfx` per car (smoke / fire / Total Wreck), a shared `ExplosionPool` and a
## one-shot `VfxPrewarm` at setup. T-013: per-car Special from `VehicleRegistry` (`specials`, e.g.
## `CompactorSpecial`; a miss keeps the charge), `set_spawn_points(points)` for fall-off releases.
## Public: `hulls`, `loadouts`, `pool`, `view`, `fx` (`OrdnanceFx`: mortar rings, blasts), `pickups`,
## `damage_vfx`, `explosions`,
## `setup(cars, meters, pad_specs, seed)`,
## `teardown()`, `step_slot(slot, input, prev_input, sim_delta)`, `cycle_weapon(slot)`, `reset_round()`.
class_name CombatRig
extends Node3D

const SANDBOX_PADS: Array[Dictionary] = [
	{"kind": "crate", "pos": Vector3(0.0, 0.0, 14.0)},
	{"kind": "crate", "pos": Vector3(0.0, 0.0, -14.0)},
	{"kind": "repair", "pos": Vector3(18.0, 0.0, 18.0)},
	{"kind": "boost", "pos": Vector3(-24.0, 0.0, 0.0)},
	{"kind": "special", "pos": Vector3(0.0, 0.0, 0.0)},
]
## Tactical destructible props in sandbox: 2 fuel barrel clusters (chain explosions) + 2 gas pumps.
const SANDBOX_PROPS: Array[Dictionary] = [
	{"kind": "fuel_barrel", "pos": Vector3(-30.0, 0.0, -12.0)},
	{"kind": "fuel_barrel", "pos": Vector3(-28.7, 0.0, -12.8)},
	{"kind": "fuel_barrel", "pos": Vector3(-29.5, 0.0, -13.9)},
	{"kind": "fuel_barrel", "pos": Vector3(30.0, 0.0, 12.0)},
	{"kind": "fuel_barrel", "pos": Vector3(28.8, 0.0, 12.9)},
	{"kind": "fuel_barrel", "pos": Vector3(29.6, 0.0, 14.0)},
	{"kind": "gas_pump", "pos": Vector3(-28.0, 0.0, 28.0), "drop": "repair"},
	{"kind": "gas_pump", "pos": Vector3(28.0, 0.0, -28.0), "drop": "crate"},
]

var hulls: Array[DamageHull] = []
var loadouts: Array[WeaponLoadout] = []
var pool: ProjectilePool = null
var view: ProjectileView = null
var fx: OrdnanceFx = null
var pickups: PickupManager = null
var props: Array[Node] = []  # DestructibleProp / BreakableGuardrail, index = prop_id order
var damage_vfx: Array[DamageVfx] = []
## Per slot: the car's Special node (`CompactorSpecial`) or null.
var specials: Array[Node] = []
var spawn_points: Array[Transform3D] = []
var explosions: ExplosionPool = null

var _cars: Array[ChassisPhysics] = []
var _auth: Node = null


func setup(cars: Array[ChassisPhysics], meters: Array[BoostMeter],
		pad_specs: Array[Dictionary] = [], match_seed: int = 1337,
		authority: Node = null, prop_specs: Array[Dictionary] = []) -> void:
	teardown()
	_auth = authority if authority != null else Authority
	_cars = cars.duplicate()
	for i: int in cars.size():
		var h := DamageHull.new()
		h.name = "Hull_%d" % i
		add_child(h)
		h.setup(cars[i], i, _auth)
		hulls.append(h)
		var l := WeaponLoadout.new()
		l.name = "Loadout_%d" % i
		add_child(l)
		l.setup(cars[i], i, VehicleRegistry.special_charges(cars[i].vehicle_id), _auth)
		loadouts.append(l)
	pool = ProjectilePool.new()
	pool.name = "ProjectilePool"
	add_child(pool)
	pool.setup(cars, hulls, _auth, match_seed)
	view = ProjectileView.new()
	view.name = "ProjectileView"
	add_child(view)
	view.setup(pool, _auth)
	fx = OrdnanceFx.new()
	fx.name = "OrdnanceFx"
	add_child(fx)
	fx.setup(_auth)
	pickups = PickupManager.new()
	pickups.name = "PickupManager"
	add_child(pickups)
	for spec: Dictionary in pad_specs:
		pickups.add_pad(str(spec["kind"]), spec["pos"] as Vector3)
	var specs: Array[Dictionary] = prop_specs
	if specs.is_empty() and pad_specs == SANDBOX_PADS:
		specs = SANDBOX_PROPS
	var hidden_pads: Array[PickupPad] = []
	for ps: Dictionary in specs:
		var drop_kind: String = str(ps.get("drop", ""))
		hidden_pads.append(pickups.add_pad(drop_kind, ps["pos"] as Vector3) if not drop_kind.is_empty() else null)
	pickups.setup(cars, hulls, loadouts, meters, match_seed, _auth)
	explosions = ExplosionPool.new()
	explosions.name = "ExplosionPool"
	add_child(explosions)
	explosions.setup(ExplosionPool.MAX_SIZE)
	fx.explosions = explosions
	for i: int in specs.size():
		props.append(_make_prop(specs[i], int(specs[i].get("id", i)), hidden_pads[i]))
	for i: int in cars.size():
		var dv := DamageVfx.new()
		cars[i].add_child(dv)
		dv.setup(cars[i], hulls[i], i, explosions, _auth)
		damage_vfx.append(dv)
	for i: int in cars.size():
		specials.append(_make_special(i))
	var warm := VfxPrewarm.new()
	warm.name = "VfxPrewarm"
	add_child(warm)
	warm.run()


func teardown() -> void:
	if not hulls.is_empty():
		SlowMoDirector.cancel(&"arena_freed")  # freeing the arena mid slow-mo restores 1.0
	for sp: Node in specials:
		if sp != null and is_instance_valid(sp):
			sp.call("teardown")
			sp.queue_free()
	specials.clear()
	for p: Node in props:
		if is_instance_valid(p):
			p.queue_free()
	props.clear()
	for dv: DamageVfx in damage_vfx:
		if is_instance_valid(dv):
			dv.teardown()
			dv.queue_free()
	damage_vfx.clear()
	if explosions != null and is_instance_valid(explosions):
		explosions.queue_free()
	explosions = null
	for h: DamageHull in hulls:
		if is_instance_valid(h):
			h.teardown()
			h.queue_free()
	hulls.clear()
	for l: WeaponLoadout in loadouts:
		if is_instance_valid(l):
			l.teardown()
			l.queue_free()
	loadouts.clear()
	if pool != null and is_instance_valid(pool):
		pool.teardown()
		pool.queue_free()
	pool = null
	if view != null and is_instance_valid(view):
		view.teardown()
		view.queue_free()
	view = null
	if fx != null and is_instance_valid(fx):
		fx.teardown()
		fx.queue_free()
	fx = null
	if pickups != null and is_instance_valid(pickups):
		pickups.teardown()
		pickups.queue_free()
	pickups = null
	_cars.clear()


func _exit_tree() -> void:
	teardown()


func step_slot(slot: int, input: PlayerInput, prev_input: PlayerInput, sim_delta: float) -> void:
	if _auth == null or not _auth.is_authority or slot < 0 or slot >= loadouts.size():
		return
	var other_slot: int = 1 - slot if _cars.size() >= 2 else -1
	var ctx: Dictionary = {
		"slot": slot,
		"car": _cars[slot],
		"target_car": _cars[other_slot] if other_slot >= 0 else null,
		"target_hull": hulls[other_slot] if other_slot >= 0 and other_slot < hulls.size() else null,
		"target_slot": other_slot,
		"pool": pool,
		"authority": _auth,
	}
	if prev_input != null:
		var cycle_presses: int = input.weapon_cycle_presses_since(prev_input)
		if cycle_presses > 0:
			loadouts[slot].cycle_inventory(cycle_presses)
		var presses: int = (input.special_counter - prev_input.special_counter) & 0xFF
		if presses > 0 and presses < 128:
			_trigger_special(slot, presses)
	loadouts[slot].step_fire(input.fire_held, sim_delta, ctx)


## Sandbox `CYCLE WEAPON` action (TUNE drawer): equips the next Standard Weapon on `slot`.
func cycle_weapon(slot: int) -> void:
	if _auth == null or not _auth.is_authority or slot < 0 or slot >= loadouts.size():
		return
	loadouts[slot].equip_standard(WeaponRegistry.next_standard_id(loadouts[slot].standard_id))


func reset_round() -> void:
	if _auth == null or not _auth.is_authority:
		return
	for sp: Node in specials:
		if sp != null:
			sp.call("cancel", "round_reset")
	for h: DamageHull in hulls:
		h.reset_round()
	for l: WeaponLoadout in loadouts:
		l.reset_round()
	if pool != null:
		pool.reset_round()
	if pickups != null:
		pickups.reset_round()
	for p: Node in props:
		if is_instance_valid(p):
			p.call("reset_round")


func set_spawn_points(points: Array[Transform3D]) -> void:
	spawn_points = points


## A layout prop spec (`ArenaBuilder.prop_specs`): guardrail segment or barrel / gas pump.
func _make_prop(spec: Dictionary, id: int, hidden_pad: PickupPad) -> Node:
	var kind: String = str(spec["kind"])
	if kind == "guardrail":
		var g := BreakableGuardrail.new()
		add_child(g)
		g.setup(id, spec["pos"] as Vector3, float(spec.get("yaw_deg", 0.0)), float(spec.get("length_m", 4.0)), _cars, _auth)
		return g
	if kind == "lamp_post":
		var lamp := KnockableLamp.new()
		add_child(lamp)
		lamp.setup(id, spec["pos"] as Vector3, float(spec.get("yaw_deg", 0.0)), _auth)
		return lamp
	if kind == "hay_bale":
		var h := SmashableHayBale.new()
		add_child(h)
		h.setup(id, spec["pos"] as Vector3, float(spec.get("yaw_deg", 0.0)), _auth)
		return h
	var p := DestructibleProp.new()
	add_child(p)
	p.setup(kind, id, spec["pos"] as Vector3, _cars, hulls, explosions, _auth, hidden_pad)
	return p


## Slot 2: no charge -> `special_denied`; a Special that misses (Compactor whiff) keeps the charge.
func _trigger_special(slot: int, presses: int) -> void:
	var sp: Node = specials[slot] if slot < specials.size() else null
	if sp == null or loadouts[slot].special_charges <= 0:
		loadouts[slot].consume_special(presses)
	elif bool(sp.call("try_activate")):
		loadouts[slot].consume_special(1)


func _make_special(slot: int) -> Node:
	var spec_id: String = VehicleRegistry.special_id(_cars[slot].vehicle_id)
	match spec_id:
		CompactorSpecial.REF_ID:
			var sp := CompactorSpecial.new()
			sp.name = "Compactor_%d" % slot
			add_child(sp)
			sp.setup(_cars[slot], slot, _cars, hulls, _auth, loadouts[slot])
			sp.grab.spawn_provider = _nearest_spawn
			return sp
		BassQuakeSpecial.REF_ID:
			var bq := BassQuakeSpecial.new()
			bq.name = "BassQuake_%d" % slot
			add_child(bq)
			bq.setup(_cars[slot], slot, _cars, hulls, loadouts[slot], _auth)
			return bq
		SwarmStormSpecial.REF_ID:
			var ss := SwarmStormSpecial.new()
			ss.name = "SwarmStorm_%d" % slot
			add_child(ss)
			ss.setup(_cars[slot], slot, _cars, pool, loadouts[slot], _auth)
			return ss
		TwinPlasmaSpecial.REF_ID:
			var tp := TwinPlasmaSpecial.new()
			tp.name = "TwinPlasma_%d" % slot
			add_child(tp)
			tp.setup(_cars[slot], slot, _cars, hulls, loadouts[slot], _auth)
			return tp
		StarCannonSpecial.REF_ID:
			var sc := StarCannonSpecial.new()
			sc.name = "StarCannon_%d" % slot
			add_child(sc)
			sc.setup(_cars[slot], slot, _cars, hulls, explosions, loadouts[slot], _auth)
			return sc
	return null


func _nearest_spawn(slot: int, near: Vector3) -> Transform3D:
	var best: Transform3D = _cars[slot].global_transform
	var best_d: float = INF
	for xf: Transform3D in spawn_points:
		var d: float = xf.origin.distance_to(near)
		if d < best_d:
			best_d = d
			best = xf
	return best
