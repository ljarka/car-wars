## Playful funfair cannon hazard for `arena:education_town` (T-055): fires giant KayKit cartoon
## cannonballs (`cannon_bullet.gltf`) on a steady rhythm. Hitting a car gives it a comedic side
## bump via `ChassisPhysics.apply_external_impulse` + camera trauma (no instant KO in missions).
## Public: `fire_interval_s`, `phase_offset_s`, `ball_speed_mps`, `ball_life_s`, `push_impulse`.
class_name FunfairCannon
extends Node3D

const CANNON_SCENE: String = "res://assets/kaykit_platformer/cannon_base_red.gltf"
const BULLET_SCENE: String = "res://assets/kaykit_platformer/cannon_bullet.gltf"
const LAYER_WORLD: int = 1
const CANNON_SCALE: float = 1.35
## Exact barrel mouth in local space: turret(0.5) + barrel(2.0) = 2.5 y, muzzle max z = 1.61.
const MUZZLE_POS: Vector3 = Vector3(0.0, 2.5 * CANNON_SCALE, 1.65 * CANNON_SCALE)
const HIT_RADIUS_M: float = 2.4

@export var fire_interval_s: float = 3.4
@export var phase_offset_s: float = 0.0
@export var ball_speed_mps: float = 19.0
@export var ball_life_s: float = 3.0
@export var push_impulse: float = 9500.0

var _timer_s: float = 0.0
var _balls: Array[Dictionary] = []
var _flash: MeshInstance3D = null
var _flash_s: float = 0.0
var _bullet_packed: PackedScene = null


func _ready() -> void:
	_timer_s = fposmod(phase_offset_s, maxf(fire_interval_s, 0.2))
	_bullet_packed = load(BULLET_SCENE) as PackedScene
	var base_packed: PackedScene = load(CANNON_SCENE) as PackedScene
	if base_packed != null:
		var vis: Node3D = base_packed.instantiate() as Node3D
		vis.scale = Vector3.ONE * CANNON_SCALE
		add_child(vis)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.9, 4.6, 2.8)
	col.shape = box
	col.position = Vector3(0.0, 2.3, 0.3)
	body.add_child(col)
	add_child(body)
	_flash = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.15
	sph.height = 2.3
	_flash.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.78, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.12)
	mat.emission_energy_multiplier = 2.8
	_flash.material_override = mat
	_flash.position = MUZZLE_POS
	_flash.visible = false
	add_child(_flash)


func _physics_process(delta: float) -> void:
	_timer_s += delta
	if _timer_s >= fire_interval_s:
		_timer_s -= fire_interval_s
		_fire()
	if _flash_s > 0.0:
		_flash_s = maxf(0.0, _flash_s - delta)
		if _flash != null:
			_flash.visible = _flash_s > 0.0
	_step_balls(delta)


func _fire() -> void:
	if _bullet_packed == null:
		return
	var holder := Area3D.new()
	holder.collision_layer = 0
	holder.collision_mask = 2  # vehicles layer
	holder.position = MUZZLE_POS
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = HIT_RADIUS_M * 0.65
	col.shape = sph
	holder.add_child(col)
	var vis: Node3D = _bullet_packed.instantiate() as Node3D
	vis.scale = Vector3.ONE * 1.15
	holder.add_child(vis)
	add_child(holder)
	var rec: Dictionary = {"node": holder, "vis": vis, "vel": Vector3(0.0, 0.8, ball_speed_mps), "life": ball_life_s, "hit": false}
	holder.body_entered.connect(func(body: Node) -> void: _on_ball_hit(body, rec))
	_balls.append(rec)
	_flash_s = 0.16
	if _flash != null:
		_flash.visible = true


func _step_balls(delta: float) -> void:
	var i: int = _balls.size() - 1
	while i >= 0:
		var b: Dictionary = _balls[i]
		var node: Node3D = b["node"] as Node3D
		var vis: Node3D = b["vis"] as Node3D
		var vel: Vector3 = b["vel"] as Vector3
		var life: float = float(b["life"]) - delta
		vel.y -= 9.8 * delta
		node.position += vel * delta
		if node.position.y < 0.9:
			node.position.y = 0.9
			vel.y = absf(vel.y) * 0.62
		vis.rotation_degrees.x += 240.0 * delta
		b["vel"] = vel
		b["life"] = life
		if life <= 0.0 or bool(b["hit"]):
			node.queue_free()
			_balls.remove_at(i)
		i -= 1


func _on_ball_hit(body: Node, rec: Dictionary) -> void:
	if bool(rec["hit"]):
		return
	var car: ChassisPhysics = body as ChassisPhysics
	if car == null:
		return
	rec["hit"] = true
	var world_dir: Vector3 = (global_basis * (rec["vel"] as Vector3)).normalized()
	car.apply_external_impulse(world_dir * push_impulse + Vector3.UP * (push_impulse * 0.18),
		Vector3(0.0, push_impulse * 0.25, 0.0))
	HapticsDirector.play(&"landing_thud")
