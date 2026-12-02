## Tactical destructible arena prop (Vigilante 8 style, T-015): `"fuel_barrel"` and `"gas_pump"`.
## Takes damage from hitscan weapons, projectiles, blasts, high-speed rams, and chain explosions
## from nearby props. Detonation damages and launches cars in range, triggers a staggered chain
## reaction on adjacent props, leaves a scorch mark, and can reveal a hidden pickup pad.
class_name DestructibleProp
extends StaticBody3D

const LAYER_WORLD: int = 1
const LAYER_HAZARDS: int = 16
const MASK_VEHICLES: int = 2
const RAM_MIN_SPEED_MPS: float = 8.0
const CHAIN_DELAY_S: float = 0.14
const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"

const SPECS: Dictionary = {
	"fuel_barrel": {"hp": 20, "radius": 8.5, "dmg": 34, "impulse": 13.0, "scale": 1.15},
	"gas_pump": {"hp": 40, "radius": 11.5, "dmg": 48, "impulse": 17.0, "scale": 1.65},
}

var prop_kind: String = "fuel_barrel"
var max_hp: int = 20
var hp: int = 20
var destroyed: bool = false
var hidden_pad: PickupPad = null

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _explosions: ExplosionPool = null
var _auth: Node = null
var _col: CollisionShape3D = null
var _sensor: Area3D = null
var _visual: Node3D = null
var _scorch: MeshInstance3D = null
var _chain_left_s: float = -1.0


func setup(kind: String, pos: Vector3, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		explosions: ExplosionPool, authority: Node = null, reveal_pad: PickupPad = null) -> void:
	prop_kind = kind if SPECS.has(kind) else "fuel_barrel"
	var sp: Dictionary = SPECS[prop_kind] as Dictionary
	max_hp = int(sp["hp"])
	hp = max_hp
	destroyed = false
	_chain_left_s = -1.0
	_cars = cars
	_hulls = hulls
	_explosions = explosions
	_auth = authority if authority != null else Authority
	hidden_pad = reveal_pad
	position = pos
	collision_layer = LAYER_WORLD
	collision_mask = 0
	add_to_group(&"destructible_props")
	if _visual == null:
		_build_nodes()
	if hidden_pad != null:
		_set_hidden_pad(false)


func _set_hidden_pad(revealed: bool) -> void:
	if hidden_pad == null or not is_instance_valid(hidden_pad):
		return
	hidden_pad.visible = revealed
	hidden_pad.set_available(revealed)


func reset_round() -> void:
	hp = max_hp
	destroyed = false
	_chain_left_s = -1.0
	if _visual != null:
		_visual.visible = true
	if _scorch != null:
		_scorch.visible = false
	if _col != null:
		_col.set_deferred(&"disabled", false)
	if _sensor != null:
		_sensor.set_deferred(&"monitoring", true)
	if hidden_pad != null:
		_set_hidden_pad(false)


func apply_prop_damage(amount: int, _source: String = "") -> void:
	if destroyed or amount <= 0:
		return
	if _auth != null and not _auth.is_authority:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		_detonate()


func trigger_chain(delay_s: float = CHAIN_DELAY_S) -> void:
	if destroyed or _chain_left_s >= 0.0:
		return
	_chain_left_s = maxf(0.02, delay_s)


func _physics_process(delta: float) -> void:
	if _chain_left_s < 0.0 or destroyed:
		return
	_chain_left_s -= delta
	if _chain_left_s <= 0.0:
		_chain_left_s = -1.0
		hp = 0
		_detonate()


func _detonate() -> void:
	if destroyed:
		return
	destroyed = true
	_chain_left_s = -1.0
	if _visual != null:
		_visual.visible = false
	if _scorch != null:
		_scorch.visible = true
	if _col != null:
		_col.set_deferred(&"disabled", true)
	if _sensor != null:
		_sensor.set_deferred(&"monitoring", false)
	var sp: Dictionary = SPECS[prop_kind] as Dictionary
	var radius: float = float(sp["radius"])
	var max_dmg: int = int(sp["dmg"])
	var max_imp: float = float(sp["impulse"])
	if _explosions != null and is_instance_valid(_explosions):
		_explosions.spawn(global_position + Vector3.UP * 0.6, float(sp["scale"]))
	for i: int in _cars.size():
		var c: ChassisPhysics = _cars[i]
		if c == null or not is_instance_valid(c):
			continue
		var diff: Vector3 = c.global_position - global_position
		var dist: float = diff.length()
		if dist > radius:
			continue
		var falloff: float = clampf(1.0 - (dist / radius) * 0.65, 0.35, 1.0)
		var dmg: int = int(round(float(max_dmg) * falloff))
		if i < _hulls.size() and _hulls[i] != null and _hulls[i].is_alive():
			_hulls[i].apply_damage(dmg, "prop:" + prop_kind, global_position)
		var push_dir: Vector3 = (Vector3(diff.x, 0.0, diff.z).normalized() if diff.length() > 0.1 else Vector3.FORWARD)
		var dv: Vector3 = (push_dir * 0.85 + Vector3.UP * 0.55) * (max_imp * falloff)
		c.apply_external_impulse(dv * c.mass)
	for node: Node in get_tree().get_nodes_in_group(&"destructible_props"):
		var other: DestructibleProp = node as DestructibleProp
		if other != null and other != self and not other.destroyed:
			if other.global_position.distance_to(global_position) <= radius:
				other.trigger_chain(CHAIN_DELAY_S)
	if hidden_pad != null:
		_set_hidden_pad(true)


func _on_body_entered(body: Node) -> void:
	if destroyed or not (body is ChassisPhysics):
		return
	var car: ChassisPhysics = body as ChassisPhysics
	if car.linear_velocity.length() >= RAM_MIN_SPEED_MPS:
		apply_prop_damage(max_hp, "ram")


func _build_nodes() -> void:
	var is_pump: bool = prop_kind == "gas_pump"
	_col = CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.68 if is_pump else 0.48
	shape.height = 1.9 if is_pump else 1.25
	_col.shape = shape
	_col.position = Vector3(0.0, shape.height * 0.5, 0.0)
	add_child(_col)

	_sensor = Area3D.new()
	_sensor.collision_layer = LAYER_HAZARDS
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitoring = true
	_sensor.monitorable = false
	var s_col := CollisionShape3D.new()
	var s_cyl := CylinderShape3D.new()
	s_cyl.radius = shape.radius + 0.45
	s_cyl.height = shape.height + 0.2
	s_col.shape = s_cyl
	s_col.position = _col.position
	_sensor.add_child(s_col)
	_sensor.body_entered.connect(_on_body_entered)
	add_child(_sensor)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var noise: Texture2D = load(NOISE_TEX) as Texture2D
	if is_pump:
		_build_pump_mesh(noise)
	else:
		_build_barrel_mesh(noise)

	_scorch = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.6, 3.6) if is_pump else Vector2(2.4, 2.4)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.05, 0.04, 0.035, 0.85)
	smat.albedo_texture = load(SCORCH_TEX) as Texture2D
	smat.roughness = 1.0
	plane.material = smat
	_scorch.mesh = plane
	_scorch.position = Vector3(0.0, 0.04, 0.0)
	_scorch.visible = false
	add_child(_scorch)


func _build_barrel_mesh(noise: Texture2D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.76, 0.14, 0.08)
	red.albedo_texture = noise
	red.uv1_triplanar = true
	red.roughness = 0.65
	red.metallic = 0.35
	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 1.2
	cyl.radial_segments = 14
	cyl.material = red
	drum.mesh = cyl
	drum.position = Vector3(0.0, 0.6, 0.0)
	_visual.add_child(drum)

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.92, 0.72, 0.10)
	stripe_mat.roughness = 0.7
	var band := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.435
	bcyl.bottom_radius = 0.435
	bcyl.height = 0.24
	bcyl.radial_segments = 14
	bcyl.material = stripe_mat
	band.mesh = bcyl
	band.position = Vector3(0.0, 0.62, 0.0)
	_visual.add_child(band)


func _build_pump_mesh(noise: Texture2D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.74, 0.12, 0.08)
	red.albedo_texture = noise
	red.uv1_triplanar = true
	red.roughness = 0.58
	red.metallic = 0.30
	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.92, 1.75, 0.66)
	bmesh.material = red
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.875, 0.0)
	_visual.add_child(body)

	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color(0.92, 0.90, 0.82)
	dial_mat.emission_enabled = true
	dial_mat.emission = Color(1.0, 0.92, 0.75)
	dial_mat.emission_energy_multiplier = 0.5
	var dial := MeshInstance3D.new()
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(0.64, 0.38, 0.70)
	dmesh.material = dial_mat
	dial.mesh = dmesh
	dial.position = Vector3(0.0, 1.32, 0.0)
	_visual.add_child(dial)
