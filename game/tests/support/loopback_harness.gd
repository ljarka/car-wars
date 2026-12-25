## Dual-world in-process Host + Guest loopback harness (T-008b, ADR 0015).
## Builds two isolated 3D physics worlds (`SubViewport` with `own_world_3d = true`), two `Authority`
## nodes, paired `LoopbackMatchTransport`s, `HostSession`, and `GuestSession`. Reused by every
## `tests/sim/test_loopback_<feature>.gd`.
## Public: `setup(...)`, `teardown()`, `host_session`, `guest_session`, `host_authority`,
## `guest_authority`, `host_car_h`, `guest_car_h`, `host_car_g`, `guest_car_g`,
## `host_transport`, `guest_transport`, `guest_error_m()`, `set_host_input()`, `set_guest_input()`,
## `vehicle_ids` (set before `setup`: per slot, e.g. `["crusher", "prototype"]`, T-013),
## `guest_vehicle_ids` (the same cars under the Guest's ids; empty = `vehicle_ids`, T-027c).
class_name LoopbackHarness
extends Node

const AUTHORITY_SCRIPT_PATH: String = "res://sim/authority.gd"

var host_viewport: SubViewport
var guest_viewport: SubViewport
var host_world: Node3D
var guest_world: Node3D
var host_authority: Node
var guest_authority: Node
var host_transport: LoopbackMatchTransport
var guest_transport: LoopbackMatchTransport
var host_session: HostSession
var guest_session: GuestSession
var host_car_h: ChassisPhysics
var guest_car_h: ChassisPhysics
var host_car_g: ChassisPhysics
var guest_car_g: ChassisPhysics
var vehicle_ids: Array[String] = ["prototype", "prototype"]
var guest_vehicle_ids: Array[String] = []


func setup(host_spawn: Vector3 = Vector3(-12.0, 1.0, 0.0), host_yaw_deg: float = 0.0,
		guest_spawn: Vector3 = Vector3(12.0, 1.0, 0.0), guest_yaw_deg: float = 0.0,
		one_way_ms: int = 40, jitter_ms: int = 10, drop_rate: float = 0.05,
		rng_seed: int = 17) -> void:
	host_viewport = _make_world_viewport("HostWorldVP")
	guest_viewport = _make_world_viewport("GuestWorldVP")
	add_child(host_viewport)
	add_child(guest_viewport)
	host_world = Node3D.new()
	guest_world = Node3D.new()
	host_viewport.add_child(host_world)
	guest_viewport.add_child(guest_world)
	ChassisFixture.build_ground(host_world, 400.0)
	ChassisFixture.build_ground(guest_world, 400.0)

	var on_guest: Array[String] = guest_vehicle_ids if not guest_vehicle_ids.is_empty() else vehicle_ids
	host_car_h = ChassisFixture.spawn_car(host_world, host_spawn, host_yaw_deg, vehicle_ids[0])
	guest_car_h = ChassisFixture.spawn_car(host_world, guest_spawn, guest_yaw_deg, vehicle_ids[1])
	host_car_g = ChassisFixture.spawn_car(guest_world, host_spawn, host_yaw_deg, on_guest[0])
	guest_car_g = ChassisFixture.spawn_car(guest_world, guest_spawn, guest_yaw_deg, on_guest[1])

	var auth_script: Script = load(AUTHORITY_SCRIPT_PATH) as Script
	host_authority = auth_script.new()
	guest_authority = auth_script.new()
	add_child(host_authority)
	add_child(guest_authority)

	var pair: Array[MatchTransport] = LoopbackMatchTransport.create_pair(rng_seed)
	host_transport = pair[0]
	guest_transport = pair[1]
	host_transport.configure(one_way_ms, jitter_ms, drop_rate)
	guest_transport.configure(one_way_ms, jitter_ms, drop_rate)
	host_transport.connect_pair()

	host_session = HostSession.new()
	guest_session = GuestSession.new()
	guest_session.apply_engine_time_scale = false
	add_child(host_session)
	add_child(guest_session)
	host_session.setup(host_transport, host_car_h, guest_car_h, "1", host_authority)
	guest_session.setup(guest_transport, host_car_g, guest_car_g, "1", guest_authority)


func set_host_input(throttle: float, steer: float = 0.0) -> void:
	var inp: PlayerInput = PlayerInput.new()
	inp.throttle = throttle
	inp.steer = steer
	host_session.set_host_input(inp)


func set_guest_input(throttle: float, steer: float = 0.0, boost_counter: int = 0,
		special_counter: int = 0) -> void:
	var inp: PlayerInput = PlayerInput.new()
	inp.throttle = throttle
	inp.steer = steer
	inp.boost_counter = boost_counter
	inp.special_counter = special_counter
	guest_session.set_local_input(inp)


## Distance between Host's authoritative Guest car and Guest's predicted own car (metres).
func guest_error_m() -> float:
	return guest_car_h.global_position.distance_to(guest_car_g.global_position)


func teardown() -> void:
	if host_session != null:
		host_session.teardown()
	if guest_session != null:
		guest_session.teardown()
	if host_transport != null:
		host_transport.disconnect_pair("teardown")


static func _make_world_viewport(vp_name: String) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.name = vp_name
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(64, 64)
	return vp
