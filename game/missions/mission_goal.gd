## One mission goal (T-054), pure logic fed by observations — no scene tree, so every kind is unit
## tested without physics. Kinds (from the mission JSON `kind`):
## - `knock_count`: knock exactly `quiz.answer` props of `prop_kind`, then press DONE (more = wrong).
## - `pick_zone`: drive into the zone holding the answer; `gate` = 3 lanes side by side
##   (`pos`, `yaw_deg`), `spots` = 3 separate circles (`spots: [[x,y,z]…]`).
## - `reach_zone`: drive / land in one zone (`pos`, `radius_m`), no math.
## - `pickup`: collect a pickup pad of `pickup_kind` (e.g. the Drone Crate), no math.
## - `fly_rings`: optional `pickup_kind` (e.g. Drone Crate), then fly through `rings` (`[[x,y,z]…]`)
##   in order (3D spherical check, `ring_radius_m`).
## - `paint_shop`: 3-step money mission: (0) drive to `shop_pos` to learn `price` zł, (1) collect
##   coins from `coins` (`[{pos, value}]`) totaling exactly `price` zł (> fails), (2) return to
##   `shop_pos`, (3) pick a new car colour (`pick_color()`).
## Public: `KINDS`, `State`, `kind`, `spec`, `quiz`, `state`, `count`, `stage`, `price`, `collected`,
## `has_pickup`, `picked_value`, `zones`, static `create(spec, quiz)`, `uses_math(spec)`,
## `quiz_range(spec)`, `on_prop_destroyed`, `on_pickup`, `press_done`, `pick_color`, `tick(car_pos)`,
## `needs_done_button()`, `target()`, `is_over()`.
class_name MissionGoal
extends RefCounted

enum State { RUNNING, PASSED, FAILED }

const KINDS: PackedStringArray = ["knock_count", "pick_zone", "reach_zone", "pickup", "fly_rings", "paint_shop"]
## Vertical window of a zone around its `pos.y` (a car on a roof is not "in" the street zone below).
const ZONE_BELOW_M: float = 1.5
const ZONE_ABOVE_M: float = 6.0
const DEFAULT_RING_RADIUS_M: float = 6.5
const DEFAULT_COIN_RADIUS_M: float = 3.2
const STAGE_VISIT_SHOP: int = 0
const STAGE_COLLECT_COINS: int = 1
const STAGE_RETURN_SHOP: int = 2
const STAGE_PICK_COLOR: int = 3

var kind: String = ""
var spec: Dictionary = {}
var quiz: MathQuiz = null
var state: State = State.RUNNING
var count: int = 0
var stage: int = 0
var price: int = 0
var collected: Array[bool] = []
var has_pickup: bool = false
var picked_value: int = -1
## `pick_zone` / `reach_zone`: `{pos: Vector3, radius: float, value: int}` (`value` -1 = no number).
var zones: Array[Dictionary] = []

var _gate_xf: Transform3D = Transform3D.IDENTITY
var _gate_lane_w: float = 0.0
var _gate_depth: float = 0.0


static func uses_math(p_spec: Dictionary) -> bool:
	var k: String = str(p_spec.get("kind", ""))
	return k == "knock_count" or k == "pick_zone"


## Allowed answer range for this goal's question (knock: 1..`max`, the props that exist).
static func quiz_range(p_spec: Dictionary) -> Vector2i:
	if str(p_spec.get("kind", "")) == "knock_count":
		return Vector2i(1, maxi(1, int(p_spec.get("max", 5))))
	return Vector2i(0, 100)


static func create(p_spec: Dictionary, p_quiz: MathQuiz) -> MissionGoal:
	var g := MissionGoal.new()
	g.kind = str(p_spec.get("kind", ""))
	g.spec = p_spec
	g.quiz = p_quiz
	g._build_zones()
	return g


func target() -> int:
	if kind == "fly_rings":
		return zones.size()
	if kind == "paint_shop":
		return price
	return quiz.answer if quiz != null else 0


func is_over() -> bool:
	return state != State.RUNNING


func needs_done_button() -> bool:
	return kind == "knock_count"


func on_prop_destroyed(prop_kind: String) -> void:
	if state != State.RUNNING or kind != "knock_count":
		return
	if prop_kind != str(spec.get("prop_kind", "lamp_post")):
		return
	count += 1
	if count > target():
		state = State.FAILED


func on_pickup(pickup_kind: String) -> void:
	if state != State.RUNNING or pickup_kind != str(spec.get("pickup_kind", "")):
		return
	if kind == "pickup":
		state = State.PASSED
	elif kind == "fly_rings":
		has_pickup = true


func press_done() -> void:
	if state == State.RUNNING and kind == "knock_count":
		state = State.PASSED if count == target() else State.FAILED


func pick_color() -> void:
	if state == State.RUNNING and kind == "paint_shop" and stage == STAGE_PICK_COLOR:
		state = State.PASSED


func tick(car_pos: Vector3) -> void:
	if state != State.RUNNING:
		return
	match kind:
		"reach_zone":
			if _in_circle(zones[0], car_pos):
				state = State.PASSED
		"pick_zone":
			var hit: int = _gate_lane(car_pos) if _gate_lane_w > 0.0 else _spot(car_pos)
			if hit >= 0:
				picked_value = int(zones[hit]["value"])
				state = State.PASSED if picked_value == target() else State.FAILED
		"fly_rings":
			if count < zones.size():
				var z: Dictionary = zones[count]
				if car_pos.distance_to(z["pos"] as Vector3) <= float(z["radius"]):
					has_pickup = true
					count += 1
					if count >= zones.size():
						state = State.PASSED
		"paint_shop":
			_tick_paint_shop(car_pos)


func _build_zones() -> void:
	match kind:
		"reach_zone":
			zones.append({"pos": _vec3(spec.get("pos", [])), "value": -1,
				"radius": float(spec.get("radius_m", Tuning.get_float("match.mission_zone_radius_m")))})
		"pick_zone":
			if spec.has("spots"):
				var spots: Array = spec["spots"]
				var rad: float = float(spec.get("radius_m", Tuning.get_float("match.mission_zone_radius_m")))
				for i: int in mini(spots.size(), quiz.choices.size()):
					zones.append({"pos": _vec3(spots[i]), "value": quiz.choices[i], "radius": rad})
			else:
				_gate_lane_w = Tuning.get_float("match.mission_gate_lane_width_m")
				_gate_depth = Tuning.get_float("match.mission_gate_depth_m")
				_gate_xf = Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec.get("yaw_deg", 0.0)))),
						_vec3(spec.get("pos", [])))
				for i: int in quiz.choices.size():
					var local := Vector3((i - 1) * _gate_lane_w, 0.0, 0.0)
					zones.append({"pos": _gate_xf * local, "value": quiz.choices[i],
						"radius": _gate_lane_w * 0.5})
		"fly_rings":
			has_pickup = str(spec.get("pickup_kind", "")).is_empty()
			var r_m: float = float(spec.get("ring_radius_m", DEFAULT_RING_RADIUS_M))
			var rings: Array = spec.get("rings", []) as Array
			for i: int in rings.size():
				zones.append({"pos": _vec3(rings[i]), "value": i + 1, "radius": r_m})
		"paint_shop":
			price = maxi(1, int(spec.get("price", 8)))
			stage = STAGE_VISIT_SHOP
			var coin_r: float = float(spec.get("coin_radius_m", DEFAULT_COIN_RADIUS_M))
			var coins: Array = spec.get("coins", []) as Array
			collected.clear()
			for c: Variant in coins:
				var d: Dictionary = c as Dictionary
				zones.append({"pos": _vec3(d.get("pos", [])), "value": int(d.get("value", 1)),
					"radius": coin_r})
				collected.append(false)


func _tick_paint_shop(car_pos: Vector3) -> void:
	var shop_z: Dictionary = {
		"pos": _vec3(spec.get("shop_pos", [0, 0, 92])),
		"radius": float(spec.get("shop_radius_m", 7.5)),
	}
	match stage:
		STAGE_VISIT_SHOP:
			if _in_circle(shop_z, car_pos):
				stage = STAGE_COLLECT_COINS
		STAGE_COLLECT_COINS:
			for i: int in zones.size():
				if not collected[i] and _in_circle(zones[i], car_pos):
					collected[i] = true
					count += int(zones[i]["value"])
					if count == price:
						stage = STAGE_RETURN_SHOP
					elif count > price:
						picked_value = count
						state = State.FAILED
					return
		STAGE_RETURN_SHOP:
			if _in_circle(shop_z, car_pos):
				stage = STAGE_PICK_COLOR


## Gate lane under the car (local x picks the lane, |local z| within half the depth), else -1.
func _gate_lane(p: Vector3) -> int:
	var local: Vector3 = _gate_xf.affine_inverse() * p
	if absf(local.z) > _gate_depth * 0.5 or local.y < -ZONE_BELOW_M or local.y > ZONE_ABOVE_M:
		return -1
	var lane: int = roundi(local.x / _gate_lane_w) + 1
	return lane if lane >= 0 and lane < zones.size() else -1


func _spot(p: Vector3) -> int:
	for i: int in zones.size():
		if _in_circle(zones[i], p):
			return i
	return -1


func _in_circle(z: Dictionary, p: Vector3) -> bool:
	var c: Vector3 = z["pos"]
	var dy: float = p.y - c.y
	return Vector2(p.x - c.x, p.z - c.z).length() <= float(z["radius"]) \
			and dy >= -ZONE_BELOW_M and dy <= ZONE_ABOVE_M


static func _vec3(v: Variant) -> Vector3:
	var arr: Array = v if v is Array else []
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2])) if arr.size() == 3 else Vector3.ZERO
