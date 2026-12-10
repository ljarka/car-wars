## Industrial car elevator / moving platform: carries vehicles smoothly between street level
## (`y = 0`) and a building roof (`y = travel_height_m`). Uses `AnimatableBody3D` with
## `sync_to_physics = true` on `world` layer so 4-raycast suspension rides cleanly up and down.
## Solo: local cycle from `_physics_process(delta)`. 2P (T-037): the phase comes from the shared
## world clock (`Authority.world_tick()`: Host `sim_tick`, Guest its estimate of it), so both
## phones see the platform at the same height. Public: `clock_authority`, `current_height_m()`,
## `cycle_s()`, `clock_s()`.
class_name CarLift
extends Node3D

const LAYER_WORLD: int = 1
const TICKS_PER_SECOND: float = 60.0

@export var travel_height_m: float = 32.3
@export var dwell_bottom_s: float = 3.5
@export var travel_s: float = 6.5
@export var dwell_top_s: float = 3.5

## `Authority` node whose world clock drives the lift (null = the `Authority` autoload; tests
## pass the per-world authorities of `LoopbackHarness`).
var clock_authority: Node = null

var _elapsed_s: float = 0.0
var _platform: AnimatableBody3D = null


func _ready() -> void:
	_platform = get_node_or_null("Platform") as AnimatableBody3D
	if _platform != null:
		_platform.collision_layer = LAYER_WORLD
		_platform.collision_mask = 0
		_platform.sync_to_physics = true
		_platform.position.y = 0.0
		_platform.set_meta(&"surface_velocity", Vector3.ZERO)


func _physics_process(delta: float) -> void:
	if _platform == null:
		return
	var prev_y: float = _platform.position.y
	_elapsed_s += delta
	var next_y: float = _height_at(clock_s())
	_platform.position.y = next_y
	var vy: float = (next_y - prev_y) / maxf(delta, 0.0001)
	_platform.set_meta(&"surface_velocity", Vector3(0.0, vy, 0.0))


## Seconds into the lift cycle: the shared 2P world clock when a session runs, else local time.
func clock_s() -> float:
	var auth: Node = clock_authority if clock_authority != null else get_node_or_null(^"/root/Authority")
	if auth != null and bool(auth.call("has_world_clock")):
		return float(auth.call("world_tick")) / TICKS_PER_SECOND
	return _elapsed_s


func current_height_m() -> float:
	return _platform.position.y if _platform != null else 0.0


func cycle_s() -> float:
	return dwell_bottom_s + travel_s + dwell_top_s + travel_s


func _height_at(t_s: float) -> float:
	var period: float = maxf(cycle_s(), 0.01)
	var t: float = fposmod(t_s, period)
	if t < dwell_bottom_s:
		return 0.0
	t -= dwell_bottom_s
	if t < travel_s:
		return travel_height_m * _smoothstep(t / maxf(travel_s, 0.01))
	t -= travel_s
	if t < dwell_top_s:
		return travel_height_m
	t -= dwell_top_s
	return travel_height_m * (1.0 - _smoothstep(t / maxf(travel_s, 0.01)))


static func _smoothstep(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
